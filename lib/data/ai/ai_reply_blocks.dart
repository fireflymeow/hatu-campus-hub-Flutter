import 'dart:async';

import 'ai_assistant_models.dart';

sealed class AiReplyBlock {
  const AiReplyBlock(this.id);

  final String id;
}

final class AiMarkdownBlock extends AiReplyBlock {
  const AiMarkdownBlock(super.id, this.text);

  final String text;
}

final class AiThinkingBlock extends AiReplyBlock {
  const AiThinkingBlock(super.id, this.text);

  final String text;
}

final class AiPresetCardBlock extends AiReplyBlock {
  AiPresetCardBlock(this.card) : super(card.cardId);

  final AiServiceCard card;
}

final class AiSurfaceBlock extends AiReplyBlock {
  const AiSurfaceBlock._(super.id, this.components, this.fallback);

  final Map<String, Map<String, Object?>> components;
  final String fallback;

  String? messageForButton(String componentId) {
    final component = components[componentId];
    if (component case {
      'component': 'Button',
      'action': {
        'event': {
          'name': 'sendMessage',
          'context': {'text': final String text},
        },
      },
    }) {
      return text;
    }
    return null;
  }
}

/// 同 ID 文本增量追加，卡片整体替换，界面组件按 ID 整体替换。
class AiReplyBlocks {
  final _blocks = <String, AiReplyBlock>{};

  final _text = <String, StringBuffer>{};

  List<AiReplyBlock> get blocks =>
      List.unmodifiable(_blocks.keys.map((id) => this[id]!));

  AiReplyBlock? operator [](String id) {
    final block = _blocks[id];
    final buffer = _text[id];
    if (buffer == null) return block;
    return switch (block) {
      AiMarkdownBlock() => AiMarkdownBlock(id, buffer.toString()),
      AiThinkingBlock() => AiThinkingBlock(id, buffer.toString()),
      _ => block,
    };
  }

  void add(AiReplyBlock delta) {
    final id = delta.id;
    final previous = _blocks[id];
    switch ((previous, delta)) {
      case (AiMarkdownBlock(:final text), AiMarkdownBlock(text: final next)) ||
          (AiThinkingBlock(:final text), AiThinkingBlock(text: final next)):
        _text.putIfAbsent(id, () => StringBuffer(text)).write(next);
      default:
        _replace(id, delta);
    }
  }

  void _replace(String id, AiReplyBlock block) {
    _text.remove(id);
    _blocks[id] = block;
  }

  void addSurface(
    String id,
    Object? message, {
    required String fallback,
    bool supported = true,
  }) {
    final previous = _blocks[id];
    final surface = supported
        ? _parseSurface(id, message, fallback, previous)
        : null;
    if (surface == null && previous is AiSurfaceBlock) return;
    _replace(id, surface ?? AiMarkdownBlock(id, fallback));
  }

  void addCard(String id, Object? json, {required String fallback}) {
    final card = AiServiceCard.tryFromJson(json);
    _replace(
      id,
      card != null && card.cardId == id
          ? AiPresetCardBlock(card)
          : AiMarkdownBlock(id, fallback),
    );
  }

  static AiSurfaceBlock? _parseSurface(
    String id,
    Object? message,
    String fallback,
    AiReplyBlock? previous,
  ) {
    if (message is! Map<String, dynamic> ||
        message.length != 2 ||
        message['version'] != '1.0') {
      return null;
    }
    final update = message.containsKey('updateComponents');
    final body = message[update ? 'updateComponents' : 'createSurface'];
    if (body is! Map<String, dynamic> ||
        body.length != (body.containsKey('catalogId') && !update ? 3 : 2) ||
        (body.containsKey('catalogId') &&
            (update ||
                !const {
                  'hatu:butler',
                  'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json',
                }.contains(body['catalogId']))) ||
        body['surfaceId'] != id ||
        (update ? previous is! AiSurfaceBlock : previous is AiSurfaceBlock) ||
        body['components'] is! List) {
      return null;
    }
    final entries = body['components'] as List;
    if (entries.isEmpty || entries.length > 64) return null;
    final components = <String, Map<String, Object?>>{
      if (update && previous is AiSurfaceBlock) ...previous.components,
    };
    final seen = <String>{};
    for (final raw in entries) {
      if (raw is! Map<String, dynamic>) return null;
      final componentId = raw['id'];
      if (componentId is! String ||
          !_identifier.hasMatch(componentId) ||
          !seen.add(componentId)) {
        return null;
      }
      final component = _validateComponent(raw);
      if (component == null) return null;
      components[componentId] = component;
    }
    final visited = <String>{};
    bool visit(String node, int depth) {
      final component = components[node];
      if (component == null || depth > 16 || !visited.add(node)) return false;
      return switch (component) {
        {'child': final String child} => visit(child, depth + 1),
        {'children': final List<String> children} => children.every(
          (child) => visit(child, depth + 1),
        ),
        _ => true,
      };
    }

    if (!visit('root', 0) ||
        visited.length > 64 ||
        !visited.containsAll(seen)) {
      return null;
    }
    components.removeWhere((id, _) => !visited.contains(id));
    return AiSurfaceBlock._(id, Map.unmodifiable(components), fallback);
  }
}

final _identifier = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_-]{0,63}$');

bool _text(Object? value) =>
    value is String && value.trim().isNotEmpty && value.length <= 2000;

const aiSurfaceReadOnlyTools = {
  'get_timetable',
  'list_homeworks',
  'get_grades',
};

Map<String, Object?>? _validateComponent(Map<String, dynamic> raw) {
  final props = Map<String, Object?>.from(raw)
    ..remove('id')
    ..remove('component');
  final valid = switch ((raw['component'], props)) {
    ('Text' || 'Label', {'text': final text}) =>
      props.length == 1 && _text(text),
    ('Row' || 'Column' || 'List', {'children': final List children}) =>
      props.length == 1 &&
          children.isNotEmpty &&
          children.length <= 64 &&
          children.every((child) => child is String),
    ('Button', {'child': String(), 'action': final action}) =>
      props.length == 2 && _validAction(action),
    (
      'ChoicePicker',
      {'options': final List options, 'value': final List value},
    ) =>
      props.length == 2 &&
          options.isNotEmpty &&
          options.length <= 32 &&
          options.every(
            (option) =>
                option is Map &&
                option.length == 2 &&
                _text(option['label']) &&
                _text(option['value']),
          ) &&
          value.length <= 1 &&
          value.every(
            (selected) =>
                selected is String &&
                options.any((option) => (option as Map)['value'] == selected),
          ),
    (
      'Slider',
      {'min': final num min, 'max': final num max, 'value': final num value},
    ) =>
      props.length == 3 &&
          min.isFinite &&
          max.isFinite &&
          value.isFinite &&
          min < max &&
          value >= min &&
          value <= max,
    ('Chart', {'values': final List values}) =>
      props.length == 1 &&
          values.isNotEmpty &&
          values.length <= 64 &&
          values.every((value) => value is num && value.isFinite),
    _ => false,
  };
  if (!valid) return null;
  return _freezeMap(raw);
}

bool _validAction(Object? action) {
  if (action is! Map || action.length != 1) return false;
  final event = action['event'];
  if (event is! Map || event.length != 2) return false;
  final context = event['context'];
  if (context is! Map || context.length != 1) return false;
  return switch (event['name']) {
    'sendMessage' => _text(context['text']),
    'readTool' => aiSurfaceReadOnlyTools.contains(context['tool']),
    'openPage' => AiDeepLinkTarget.values.any(
      (target) => target.name == context['target'],
    ),
    _ => false,
  };
}

Map<String, Object?> _freezeMap(Map raw) => Map.unmodifiable({
  for (final entry in raw.entries) entry.key as String: _freeze(entry.value),
});

Object? _freeze(Object? value) => switch (value) {
  Map() => _freezeMap(value),
  List() when value.every((item) => item is String) =>
    List<String>.unmodifiable(value.cast<String>()),
  List() => List<Object?>.unmodifiable(value.map(_freeze)),
  _ => value,
};

/// 调用方提交最新快照，渲染器可回报上一帧的实际渲染耗时。
class AiMarkdownThrottle {
  AiMarkdownThrottle({required this.publish});

  final void Function() publish;
  final _clock = Stopwatch();
  Timer? _timer;
  Duration _interval = const Duration(milliseconds: 45);

  void recordRenderTime(Duration elapsed) {
    final micros = (elapsed.inMicroseconds * 2).clamp(0, 2000000);
    _interval = Duration(microseconds: micros);
  }

  void request() {
    final remaining = _interval - _clock.elapsed;
    if (!_clock.isRunning || remaining <= Duration.zero) {
      flush();
    } else {
      _timer ??= Timer(remaining, flush);
    }
  }

  void flush() {
    dispose();
    _clock
      ..reset()
      ..start();
    publish();
  }

  void flushPending() {
    if (_timer != null) flush();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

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

/// 同 ID 文本增量追加，卡片按 ID 整体替换。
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
}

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

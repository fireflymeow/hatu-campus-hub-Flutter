import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// 动效守卫：防止 app 层新增绕过系统「减少动画」约定的硬编码动效。
//
// 只盯真实会自行跑时的动效模式，避免把等待类逻辑误判为动效：
// - 隐式动效组件（`Animated*`、`TweenAnimationBuilder`）与路由过渡的明码时长；
// - `AnimatedSize` 收到「可能为零」的时长（`RenderAnimatedSize` 会在布局途中标脏断言）；
// - `AnimationController.repeat()` 这类持续动画的 `TickerMode` / 减少动画门控；
// - 明码时长的一次性 `AnimationController` 所在文件必须引用减少动画处理。
//
// 明确不扫：`Timer`、网络与业务等待、Toast 驻留时长（口径另定）、
// 以变量/常量传入的时长（由定义处或调用方判断），以及 `third_party/`。

const _generatedL10nPrefix = 'lib/l10n/generated/';

/// 时长由组件内部持有的隐式动效；调用侧只能通过实参响应减少动画。
const _implicitAnimationTypes = <String>{
  'AnimatedAlign',
  'AnimatedContainer',
  'AnimatedCrossFade',
  'AnimatedDefaultTextStyle',
  'AnimatedOpacity',
  'AnimatedPadding',
  'AnimatedPhysicalModel',
  'AnimatedPositioned',
  'AnimatedRotation',
  'AnimatedScale',
  'AnimatedSlide',
  'AnimatedSize',
  'AnimatedSwitcher',
  'AnimatedTheme',
  'PageRouteBuilder',
  'TweenAnimationBuilder',
};

const _implicitDurationArgs = <String>{
  'duration',
  'transitionDuration',
  'reverseTransitionDuration',
};

/// 时长实参中出现即视为已响应减少动画：路由零时长、原地跳变或条件跳过过渡。
const _reduceMotionHandledTokens = <String>[
  'motionDuration(',
  'Duration.zero',
  'disableAnimations',
];

/// 文件级「已处理减少动画」判据（用于一次性 `AnimationController`）。
const _fileReduceMotionTokens = <String>[
  'motionDuration(',
  'disableAnimations',
];

/// 隐式动效明码时长基线（文件 → 尚未响应减少动画的调用点上限）。
///
/// 只允许随收敛下调：迁移到 `context.motionDuration(...)` 或条件分支后，
/// 请同步调低或删除对应条目。已合并 `animation/audit` 的首批兜底（5dc0b3c）
/// 与动效参数统一（cf3a5fd），`library_image_viewer.dart`、
/// `schedule_calendar_view.dart`、`ai_settings_view.dart`、
/// `color_palette.dart` 的条目已全部删除。
const _implicitMotionDurationBaseline = <String, int>{
  // 合法实现：该段落渐显仅在调用侧 `_block` 同时通过 reduce-motion 与 TickerMode 门控后构建。
  'lib/views/ai/ai_markdown_view.dart': 1,
};

/// `AnimatedSize` 零时长隐患基线（文件 → 仍直接接收「可能为零」时长的调用点上限）。
///
/// `RenderAnimatedSize` 在零时长下会在自身布局途中再次标脏并触发框架断言，
/// 因此减少动画时不得把零时长交给 `AnimatedSize`，应改为直接返回子节点。
/// 首批兜底（5dc0b3c）与隐患修复（9d26ad7）已把存量调用点全部收敛到
/// `ReducibleAnimatedSize`，基线为空；新增零时长调用点直接失败。
const _animatedSizeZeroDurationBaseline = <String, int>{};

/// 一次性 `AnimationController` 明码时长基线（文件 → 调用点上限）。
///
/// Toast 入退场时长已在 5dc0b3c 改为 `context.motionDuration(...)`，基线为空。
const _controllerDurationBaseline = <String, int>{};

/// 持续动画门控豁免（`<文件>#<所在方法>`），用于门控写在其他方法内的合法实现。
const _continuousMotionGateExemptions = <String>{};

/// 注释与字符串体替换为空格（保留换行与偏移），使行号和 `args` 截取与原文件一致。
String _stripCommentsAndStrings(String source) {
  final out = StringBuffer();
  var index = 0;

  void blank(int count) {
    for (var i = 0; i < count && index < source.length; i++) {
      final code = source.codeUnitAt(index);
      out.writeCharCode(code == 0x0A ? 0x0A : 0x20);
      index++;
    }
  }

  void skipString(int quote) {
    final isTriple =
        index + 2 < source.length &&
        source.codeUnitAt(index + 1) == quote &&
        source.codeUnitAt(index + 2) == quote;
    final quoteLength = isTriple ? 3 : 1;
    blank(quoteLength);
    while (index < source.length) {
      final code = source.codeUnitAt(index);
      if (code == 0x5C) {
        blank(2);
        continue;
      }
      if (code == 0x24 && index + 1 < source.length) {
        final next = source.codeUnitAt(index + 1);
        if (next == 0x7B) {
          // `${...}` 插值内是真实代码，按花括号配对跳过，避免提前结束字符串。
          var depth = 0;
          blank(1);
          while (index < source.length) {
            final inner = source.codeUnitAt(index);
            if (inner == 0x27 || inner == 0x22) {
              skipString(inner);
              continue;
            }
            blank(1);
            if (inner == 0x7B) {
              depth++;
            } else if (inner == 0x7D) {
              depth--;
              if (depth == 0) {
                break;
              }
            }
          }
          continue;
        }
      }
      final closes = isTriple
          ? index + 2 < source.length &&
                source.codeUnitAt(index + 1) == quote &&
                source.codeUnitAt(index + 2) == quote
          : code == quote;
      if (closes) {
        blank(quoteLength);
        return;
      }
      blank(1);
    }
  }

  while (index < source.length) {
    final code = source.codeUnitAt(index);
    if (code == 0x2F && index + 1 < source.length) {
      final next = source.codeUnitAt(index + 1);
      if (next == 0x2F) {
        while (index < source.length && source.codeUnitAt(index) != 0x0A) {
          blank(1);
        }
        continue;
      }
      if (next == 0x2A) {
        var depth = 0;
        while (index < source.length) {
          if (source.codeUnitAt(index) == 0x2F &&
              index + 1 < source.length &&
              source.codeUnitAt(index + 1) == 0x2A) {
            blank(2);
            depth++;
            continue;
          }
          if (source.codeUnitAt(index) == 0x2A &&
              index + 1 < source.length &&
              source.codeUnitAt(index + 1) == 0x2F) {
            blank(2);
            depth--;
            if (depth <= 0) {
              break;
            }
            continue;
          }
          blank(1);
        }
        continue;
      }
    }
    if (code == 0x72 &&
        index + 1 < source.length &&
        (source.codeUnitAt(index + 1) == 0x27 ||
            source.codeUnitAt(index + 1) == 0x22) &&
        (index == 0 || !_isIdentifierChar(source.codeUnitAt(index - 1)))) {
      blank(1);
      skipString(source.codeUnitAt(index));
      continue;
    }
    if (code == 0x27 || code == 0x22) {
      skipString(code);
      continue;
    }
    out.writeCharCode(code);
    index++;
  }
  return out.toString();
}

bool _isIdentifierChar(int code) =>
    (code >= 0x30 && code <= 0x39) ||
    (code >= 0x41 && code <= 0x5A) ||
    (code >= 0x61 && code <= 0x7A) ||
    code == 0x5F ||
    code == 0x24;

class _Violation {
  const _Violation(this.path, this.line, this.detail);

  final String path;
  final int line;
  final String detail;

  @override
  String toString() => '$path:$line  $detail';
}

class _CallSite {
  const _CallSite({required this.line, required this.type, required this.args});

  final int line;
  final String type;
  final String args;
}

int _lineAt(String code, int offset) {
  var line = 1;
  final limit = offset < code.length ? offset : code.length;
  for (var i = 0; i < limit; i++) {
    if (code.codeUnitAt(i) == 0x0A) {
      line++;
    }
  }
  return line;
}

String _lineTextAt(String code, int offset) {
  var start = offset;
  while (start > 0 && code.codeUnitAt(start - 1) != 0x0A) {
    start--;
  }
  var end = offset;
  while (end < code.length && code.codeUnitAt(end) != 0x0A) {
    end++;
  }
  return code.substring(start, end);
}

int _lineIndentAt(String code, int offset) {
  var start = offset;
  while (start > 0 && code.codeUnitAt(start - 1) != 0x0A) {
    start--;
  }
  var indent = 0;
  while (start + indent < code.length &&
      (code.codeUnitAt(start + indent) == 0x20 ||
          code.codeUnitAt(start + indent) == 0x09)) {
    indent++;
  }
  return indent;
}

/// 按平衡括号截取 `type(` 的实参文本；跳过前置的 `.`（方法调用）与声明关键字。
List<_CallSite> _callSites(String code, Set<String> types) {
  final pattern = RegExp('\\b(${types.join('|')})\\s*(?:<[^<>]*>)?\\s*\\(');
  final sites = <_CallSite>[];
  for (final match in pattern.allMatches(code)) {
    final before = match.start == 0
        ? ''
        : code.substring(0, match.start).trimRight();
    if (before.endsWith('.') || before.endsWith('class')) {
      continue;
    }
    var depth = 0;
    var index = match.end - 1;
    while (index < code.length) {
      final char = code.codeUnitAt(index);
      if (char == 0x28) {
        depth++;
      } else if (char == 0x29) {
        depth--;
        if (depth == 0) {
          break;
        }
      }
      index++;
    }
    if (depth != 0) {
      continue;
    }
    sites.add(
      _CallSite(
        line: _lineAt(code, match.start),
        type: match.group(1)!,
        args: code.substring(match.end, index),
      ),
    );
  }
  return sites;
}

/// 取顶层具名实参 `name:` 的值表达式；同名嵌套实参（形参列表、子组件）不参与。
List<String> _namedArgValues(String args, Set<String> names) {
  final depth = List<int>.filled(args.length + 1, 0);
  var current = 0;
  for (var i = 0; i < args.length; i++) {
    depth[i] = current;
    final char = args.codeUnitAt(i);
    if (char == 0x28 || char == 0x5B || char == 0x7B) {
      current++;
    } else if (char == 0x29 || char == 0x5D || char == 0x7D) {
      current--;
    }
  }
  depth[args.length] = current;

  final pattern = RegExp(r'([A-Za-z_$][A-Za-z0-9_$]*)\s*:');
  final values = <String>[];
  for (final match in pattern.allMatches(args)) {
    if (depth[match.start] != 0 || !names.contains(match.group(1))) {
      continue;
    }
    var end = match.end;
    while (end < args.length &&
        !(depth[end] == 0 && args.codeUnitAt(end) == 0x2C)) {
      end++;
    }
    values.add(args.substring(match.end, end).trim());
  }
  return values;
}

bool _containsAny(String text, List<String> tokens) =>
    tokens.any(text.contains);

/// 时长实参是否可能为零：零字面量、`motionDuration(...)` 或减少动画条件分支。
bool _mayBeZero(String value) =>
    value.contains('Duration.zero') ||
    RegExp(r'Duration\s*\(\s*(?:milliseconds|seconds|microseconds)\s*:\s*0\b')
        .hasMatch(value) ||
    value.contains('motionDuration(') ||
    value.contains('disableAnimations');

/// 解析明码非零时长；变量/常量引用返回 null。
int? _literalDurationMs(String value) {
  final match = RegExp(
    r'Duration\s*\(\s*(milliseconds|seconds|microseconds)\s*:\s*(\d+)\s*\)',
  ).firstMatch(value);
  if (match == null) {
    return null;
  }
  final amount = int.parse(match.group(2)!);
  return switch (match.group(1)) {
    'milliseconds' => amount,
    'seconds' => amount * 1000,
    _ => amount ~/ 1000,
  };
}

List<_Violation> _implicitMotionDurationViolations(String path, String source) {
  if (path.startsWith(_generatedL10nPrefix)) {
    return const [];
  }
  final code = _stripCommentsAndStrings(source);
  final violations = <_Violation>[];
  for (final site in _callSites(code, _implicitAnimationTypes)) {
    for (final value in _namedArgValues(site.args, _implicitDurationArgs)) {
      if (_containsAny(value, _reduceMotionHandledTokens)) {
        continue;
      }
      final literal = _literalDurationMs(value);
      if (literal == null || literal == 0) {
        continue;
      }
      violations.add(
        _Violation(path, site.line, '${site.type} 的明码时长 `$value` 未响应减少动画'),
      );
    }
  }
  return violations;
}

List<_Violation> _animatedSizeZeroDurationViolations(
  String path,
  String source,
) {
  if (path.startsWith(_generatedL10nPrefix)) {
    return const [];
  }
  final code = _stripCommentsAndStrings(source);
  final violations = <_Violation>[];
  for (final site in _callSites(code, const {'AnimatedSize'})) {
    for (final value in _namedArgValues(site.args, const {'duration'})) {
      if (!_mayBeZero(value)) {
        continue;
      }
      violations.add(
        _Violation(
          path,
          site.line,
          'AnimatedSize 收到可能为零的时长 `$value`；'
          '减少动画时应直接返回子节点，零时长会在布局途中标脏断言',
        ),
      );
    }
  }
  return violations;
}

class _Block {
  const _Block({
    required this.start,
    required this.end,
    required this.indent,
    required this.declarationLine,
  });

  final int start;
  final int end;
  final int indent;
  final String declarationLine;
}

List<_Block> _bracedBlocks(String code) {
  final blocks = <_Block>[];
  final stack = <int>[];
  for (var i = 0; i < code.length; i++) {
    final char = code.codeUnitAt(i);
    if (char == 0x7B) {
      stack.add(i);
    } else if (char == 0x7D && stack.isNotEmpty) {
      final start = stack.removeLast();
      blocks.add(
        _Block(
          start: start,
          end: i,
          indent: _lineIndentAt(code, start),
          declarationLine: _lineTextAt(code, start),
        ),
      );
    }
  }
  return blocks;
}

/// 取包含 [offset] 的方法体块：最内层但缩进最小的块（类成员体内为方法体，
/// 顶层函数则取自身函数体），同时给出声明行上的方法名。
({String? name, String text}) _enclosingMethod(String code, int offset) {
  final enclosing =
      _bracedBlocks(code)
          .where((block) => block.start < offset && offset < block.end)
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  if (enclosing.isEmpty) {
    return (name: null, text: code);
  }
  final memberBlocks = enclosing.where((block) => block.indent > 0).toList();
  final target = memberBlocks.isNotEmpty
      ? (memberBlocks..sort((a, b) => a.indent.compareTo(b.indent))).first
      : enclosing.first;
  final names = RegExp(r'([A-Za-z_$][A-Za-z0-9_$]*)\s*\(')
      .allMatches(target.declarationLine)
      .toList();
  return (
    name: names.isEmpty ? null : names.last.group(1),
    text: code.substring(target.start, target.end + 1),
  );
}

List<_Violation> _continuousMotionGateViolations(String path, String source) {
  if (path.startsWith(_generatedL10nPrefix)) {
    return const [];
  }
  final code = _stripCommentsAndStrings(source);
  final violations = <_Violation>[];
  for (final match in RegExp(r'\.repeat\s*\(').allMatches(code)) {
    final method = _enclosingMethod(code, match.start);
    if (method.name != null &&
        _continuousMotionGateExemptions.contains('$path#${method.name}')) {
      continue;
    }
    final scope = method.text;
    final missing = <String>[
      if (!scope.contains('TickerMode.valuesOf('))
        'TickerMode.valuesOf(context).enabled',
      if (!scope.contains('disableAnimations')) 'context.disableAnimations',
    ];
    if (missing.isEmpty) {
      continue;
    }
    violations.add(
      _Violation(
        path,
        _lineAt(code, match.start),
        '持续动画 `.repeat()` 缺少 ${missing.join(' 与 ')} 门控'
        '（所在方法：${method.name ?? '未知'}）',
      ),
    );
  }
  return violations;
}

List<_Violation> _controllerDurationViolations(String path, String source) {
  if (path.startsWith(_generatedL10nPrefix)) {
    return const [];
  }
  final code = _stripCommentsAndStrings(source);
  if (_containsAny(code, _fileReduceMotionTokens)) {
    return const [];
  }
  final violations = <_Violation>[];
  for (final site in _callSites(code, const {'AnimationController'})) {
    for (final value in _namedArgValues(site.args, const {'duration'})) {
      final literal = _literalDurationMs(value);
      if (literal == null || literal == 0) {
        continue;
      }
      violations.add(
        _Violation(
          path,
          site.line,
          'AnimationController 的明码时长 `$value` 所在文件未引用任何减少动画处理',
        ),
      );
    }
  }
  return violations;
}

Iterable<String> _libDartFiles() sync* {
  final dir = Directory('lib');
  if (!dir.existsSync()) {
    return;
  }
  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .map((file) => file.path.replaceAll(r'\', '/'))
          .toList()
        ..sort();
  for (final path in files) {
    yield path;
  }
}

void _expectWithinBaseline(
  String ruleName,
  List<_Violation> violations,
  Map<String, int> baseline,
) {
  final counts = <String, int>{};
  for (final violation in violations) {
    counts[violation.path] = (counts[violation.path] ?? 0) + 1;
  }
  final exceeded = <String>[];
  counts.forEach((path, count) {
    final allowed = baseline[path] ?? 0;
    if (count > allowed) {
      exceeded.add('$path  命中 $count 处，基线上限 $allowed 处');
    }
  });
  for (final path in baseline.keys) {
    if (!File(path).existsSync()) {
      exceeded.add('$path  基线登记的文件已不存在，请删除该条目');
    }
  }
  expect(
    exceeded,
    isEmpty,
    reason:
        '$ruleName 出现超出基线的调用点（新增动效必须响应减少动画，'
        '或先把基线收敛后再登记）：\n'
        '${exceeded.join('\n')}\n\n明细：\n${violations.join('\n')}',
  );
}

List<_Violation> _scanAll(
  List<_Violation> Function(String path, String source) rule,
) {
  final violations = <_Violation>[];
  for (final path in _libDartFiles()) {
    violations.addAll(rule(path, File(path).readAsStringSync()));
  }
  return violations;
}

void main() {
  group('动效守卫扫描器', () {
    test('跳过注释与字符串，保留行号与实参截取', () {
      const source = '''
// AnimatedSize(duration: Duration.zero)
/* AnimatedSize(duration: Duration.zero) */
const note = 'AnimatedSize(duration: Duration.zero)';
const raw = r"AnimatedSize(duration: Duration.zero)";
final text = "\${''}AnimatedSize(duration: Duration.zero)";
AnimatedSize(
  duration: const Duration(milliseconds: 200),
  child: const SizedBox.shrink(),
);
''';
      final sites = _callSites(_stripCommentsAndStrings(source), const {
        'AnimatedSize',
      });
      expect(sites, hasLength(1));
      expect(sites.single.line, 6);
      expect(sites.single.args, contains('milliseconds: 200'));
    });

    test('顶层具名实参只取本层 duration，不误取子组件的同名实参', () {
      final code = _stripCommentsAndStrings('''
        AnimatedSwitcher(
          child: AnimatedOpacity(duration: const Duration(milliseconds: 90)),
          duration: context.motionDuration(const Duration(milliseconds: 200)),
        );
''');
      final site = _callSites(code, const {'AnimatedSwitcher'}).single;
      expect(_namedArgValues(site.args, const {'duration'}), [
        'context.motionDuration(const Duration(milliseconds: 200))',
      ]);
    });
  });

  group('规则 M1：隐式动效明码时长必须响应减少动画', () {
    test('反例：明码时长未包 motionDuration 即失败', () {
      final violations = _implicitMotionDurationViolations(
        'lib/views/sample.dart',
        'AnimatedOpacity(duration: const Duration(milliseconds: 200), opacity: 1);',
      );
      expect(violations, hasLength(1));
      expect(violations.single.line, 1);
    });

    test('反例：路由过渡的正反双向时长均拦截', () {
      final violations = _implicitMotionDurationViolations(
        'lib/views/sample.dart',
        'PageRouteBuilder<void>('
            'transitionDuration: const Duration(milliseconds: 200), '
            'reverseTransitionDuration: const Duration(milliseconds: 180), '
            'pageBuilder: _build);',
      );
      expect(violations, hasLength(2));
    });

    test('正例：非动效的等待类时长不在扫描范围', () {
      final violations = _implicitMotionDurationViolations(
        'lib/views/sample.dart',
        '''
        final timer = Timer(const Duration(milliseconds: 2200), callback);
        final delayed = Future<void>.delayed(const Duration(milliseconds: 800));
        final future = request.get('/x', options: Options(connectTimeout: const Duration(milliseconds: 3000)));
        showAppToast(context, text, duration: const Duration(milliseconds: 2200));
        final poll = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
''',
      );
      expect(violations, isEmpty);
    });

    test('正例：motionDuration、零时长与条件分支均放行', () {
      final violations = _implicitMotionDurationViolations(
        'lib/views/sample.dart',
        '''
        final a = AnimatedOpacity(
          duration: context.motionDuration(const Duration(milliseconds: 200)),
          opacity: 1,
        );
        final b = AnimatedPositioned(
          duration: dragging ? Duration.zero : const Duration(milliseconds: 220),
        );
        final c = AnimatedSwitcher(duration: Duration.zero);
        final d = AnimatedSize(duration: _duration);
        final e = AnimatedSwitcher(key: const Key('no-duration'));
''',
      );
      expect(violations, isEmpty);
    });

    test('仓库现状：lib/ 明码动效时长不超过基线', () {
      _expectWithinBaseline(
        '规则 M1',
        _scanAll(_implicitMotionDurationViolations),
        _implicitMotionDurationBaseline,
      );
    });

    test('基线只减不增：同名文件新增一处即失败', () {
      final violations = _implicitMotionDurationViolations(
        'lib/views/sample.dart',
        '''
        final a = AnimatedOpacity(duration: const Duration(milliseconds: 200));
        final b = AnimatedScale(duration: const Duration(milliseconds: 250));
''',
      );
      expect(
        () => _expectWithinBaseline('规则 M1', violations, const {
          'lib/views/sample.dart': 1,
        }),
        throwsA(isA<TestFailure>()),
      );
    });

    test('基线登记的文件必须真实存在', () {
      expect(
        () => _expectWithinBaseline('规则 M1', const [], const {
          'lib/views/removed_file.dart': 1,
        }),
        throwsA(isA<TestFailure>()),
      );
    });
  });

  group('规则 M2：AnimatedSize 禁止零时长', () {
    test('反例：motionDuration 会把零时长交给 AnimatedSize', () {
      final violations = _animatedSizeZeroDurationViolations(
        'lib/views/sample.dart',
        'AnimatedSize(duration: context.motionDuration(const Duration(milliseconds: 220)));',
      );
      expect(violations, hasLength(1));
    });

    test('反例：零字面量与零时长条件分支同样失败', () {
      final violations = _animatedSizeZeroDurationViolations(
        'lib/views/sample.dart',
        'AnimatedSize(duration: Duration.zero);'
            'AnimatedSize(duration: instant ? Duration.zero : const Duration(milliseconds: 200));',
      );
      expect(violations, hasLength(2));
    });

    test('正例：非零明码时长、变量时长与已收敛组件放行', () {
      final violations = _animatedSizeZeroDurationViolations(
        'lib/views/sample.dart',
        '''
        AnimatedSize(duration: const Duration(milliseconds: 220));
        AnimatedSize(duration: duration);
        ReducibleAnimatedSize(duration: context.motionDuration(const Duration(milliseconds: 220)));
''',
      );
      expect(violations, isEmpty);
    });

    test('仓库现状：lib/ 无新增 AnimatedSize 零时长调用点', () {
      _expectWithinBaseline(
        '规则 M2',
        _scanAll(_animatedSizeZeroDurationViolations),
        _animatedSizeZeroDurationBaseline,
      );
    });
  });

  group('规则 M3：持续动画必须受 TickerMode 与减少动画门控', () {
    test('反例：裸 repeat 与只挡 TickerMode 均失败', () {
      final bare = _continuousMotionGateViolations(
        'lib/views/sample.dart',
        'class A { void _tick() { _controller.repeat(); } }',
      );
      expect(bare, hasLength(1));

      final tickerOnly = _continuousMotionGateViolations(
        'lib/views/sample.dart',
        '''
class A {
  void _tick() {
    if (TickerMode.valuesOf(context).enabled) {
      _controller.repeat();
    }
  }
}
''',
      );
      expect(tickerOnly, hasLength(1));
      expect(tickerOnly.single.detail, contains('context.disableAnimations'));
    });

    test('正例：同方法内同时门控 TickerMode 与减少动画即放行', () {
      final violations = _continuousMotionGateViolations(
        'lib/views/sample.dart',
        '''
class A {
  void _tick() {
    final enabled = TickerMode.valuesOf(context).enabled && !context.disableAnimations;
    if (enabled) {
      _controller.repeat();
    }
  }
}
''',
      );
      expect(violations, isEmpty);
    });

    test('仓库现状：全部 repeat 调用均已门控', () {
      _expectWithinBaseline(
        '规则 M3',
        _scanAll(_continuousMotionGateViolations),
        const {},
      );
    });
  });

  group('规则 M4：一次性 AnimationController 明码时长需文件级减少动画处理', () {
    test('反例：新文件直接使用明码时长控制器', () {
      final violations = _controllerDurationViolations(
        'lib/views/sample.dart',
        'class A { A() { AnimationController(vsync: this, duration: const Duration(milliseconds: 200)); } }',
      );
      expect(violations, hasLength(1));
    });

    test('正例：文件内已引用减少动画处理或时长来自变量即放行', () {
      final handled = _controllerDurationViolations('lib/views/sample.dart', '''
class A {
  A() { AnimationController(vsync: this, duration: context.motionDuration(const Duration(milliseconds: 200))); }
}
''');
      expect(handled, isEmpty);

      final variable = _controllerDurationViolations(
        'lib/views/sample.dart',
        'class A { A() { AnimationController(vsync: this, duration: _duration); } }',
      );
      expect(variable, isEmpty);
    });

    test('仓库现状：明码时长控制器所在文件不超过基线', () {
      _expectWithinBaseline(
        '规则 M4',
        _scanAll(_controllerDurationViolations),
        _controllerDurationBaseline,
      );
    });
  });
}

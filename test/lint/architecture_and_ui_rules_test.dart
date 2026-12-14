import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/plugin_repo_client.dart';

const _generatedL10nPrefix = 'lib/l10n/generated/';
const _selfTestPath = 'test/lint/architecture_and_ui_rules_test.dart';

const _bannedShapeWidgets = <String>['ClipRRect', 'RoundedRectangleBorder'];

final _bannedShapePattern = RegExp(
  '\\b(?:${_bannedShapeWidgets.join('|')})\\b',
);

final _boxDecorationStartPattern = RegExp(r'\bBoxDecoration\s*\(');
final _borderRadiusFieldPattern = RegExp(r'\bborderRadius\s*:');
final _typographyPropertyPattern = RegExp(r'\b(?:fontSize|fontWeight)\s*:');
final _inAppWebViewPattern = RegExp(r'\bInAppWebView\b');
final _floatingBarFalsePattern = RegExp(r'\bfloatingBar\s*:\s*false\b');
final _initializeTimeZonesPattern = RegExp(r'\binitializeTimeZones\s*\(');
final _cookieManagerFlushPattern = RegExp(
  r'\bCookieManager\b[^;]*\.flush\s*\(',
);
final _printCallPattern = RegExp(r'(?<![.\w])print\s*\(');

final _hostPathPattern = RegExp(
  r'[A-Za-z]:[/\\]+Users[/\\]+|(?<![A-Za-z0-9._-])/Users/[A-Za-z0-9._-]+/',
);

const _bannedPluginPlaceholders = <String>['规划中', '多校扩展引擎'];

final _hanPattern = RegExp(r'[\u4e00-\u9fff]');

/// `lib/views/` 与 `lib/ui/` 中历史存量硬编码中文字符串字面量基线（只允许减少收敛，严禁新增）。
///
/// 规则：
/// - 任何未列入本表的新文件，在 `lib/views/` 或 `lib/ui/` 中出现含汉字的字符串字面量均直接失败；
/// - 列入本表的既有文件，其含汉字字符串字面量数量严格不得高于基线值；
/// - 迁移既有硬编码文案到 `lib/l10n/app_zh.arb` 后，请同步调低或移除对应基线项以收紧上限。
const _legacyChineseStringBaseline = <String, int>{
  'lib/views/features/borrow_records_view.dart': 13,
  'lib/views/features/classroom_query_view.dart': 1,
};

const _requiredFoundationFiles = <String>[
  'docs/foundation/project-map.md',
  'docs/foundation/ui-ux-guidelines.md',
  'docs/foundation/architecture-and-native.md',
  'docs/foundation/plugin-and-extension-rules.md',
  'docs/plugin_package_spec.md',
  'docs/plugin_suite_complete_design.md',
  'plugins/index.json',
  'third_party/prism_ui/VENDORED.md',
];

const _rootGovernanceFiles = <String>['README.md', 'THIRD_PARTY_NOTICES.md'];

const _textExtensions = <String>{
  '.dart',
  '.md',
  '.txt',
  '.yaml',
  '.yml',
  '.json',
  '.arb',
  '.py',
};

const _maxAgentsMdBytes = 20000;
const _maxPointerStubBytes = 200;

String _normalizePath(String rawPath) {
  final normalized = rawPath.replaceAll(r'\', '/');
  return normalized.startsWith('./') ? normalized.substring(2) : normalized;
}

Iterable<File> _dartFilesIn(
  List<String> roots, {
  bool skipGeneratedL10n = true,
  bool skipSelf = false,
}) sync* {
  for (final root in roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) {
      continue;
    }
    final files =
        dir
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort(
            (a, b) => _normalizePath(a.path).compareTo(_normalizePath(b.path)),
          );
    for (final file in files) {
      final path = _normalizePath(file.path);
      if (skipGeneratedL10n && path.startsWith(_generatedL10nPrefix)) {
        continue;
      }
      if (skipSelf && path == _selfTestPath) {
        continue;
      }
      yield file;
    }
  }
}

Iterable<File> _textFilesIn(
  List<String> roots, {
  List<String> extraFiles = const [],
  bool skipSelf = false,
}) sync* {
  for (final extra in extraFiles) {
    final file = File(extra);
    if (file.existsSync()) {
      yield file;
    }
  }
  for (final root in roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) {
      continue;
    }
    final files =
        dir.listSync(recursive: true).whereType<File>().where((file) {
          final path = _normalizePath(file.path);
          final dot = path.lastIndexOf('.');
          if (dot < 0) return false;
          return _textExtensions.contains(path.substring(dot).toLowerCase());
        }).toList()..sort(
          (a, b) => _normalizePath(a.path).compareTo(_normalizePath(b.path)),
        );
    for (final file in files) {
      final path = _normalizePath(file.path);
      if (skipSelf && path == _selfTestPath) {
        continue;
      }
      yield file;
    }
  }
}

String? _resolveLibUri(String importerPath, String uri) {
  if (uri.startsWith('package:hatucampushub/')) {
    return 'lib/${uri.substring('package:hatucampushub/'.length)}';
  }
  if (uri.contains(':')) {
    return null;
  }
  final segments = _normalizePath(importerPath).split('/')..removeLast();
  for (final part in uri.replaceAll(r'\', '/').split('/')) {
    if (part.isEmpty || part == '.') {
      continue;
    }
    if (part == '..') {
      if (segments.isNotEmpty) {
        segments.removeLast();
      }
    } else {
      segments.add(part);
    }
  }
  return segments.join('/');
}

int _lineAtOffset(String source, int offset) {
  var line = 1;
  for (var i = 0; i < offset && i < source.length; i++) {
    if (source.codeUnitAt(i) == 0x0A) {
      line++;
    }
  }
  return line;
}

List<int> _boxDecorationBorderRadiusLines(String code) {
  final lines = <int>[];
  for (final match in _boxDecorationStartPattern.allMatches(code)) {
    var depth = 1;
    var pos = match.end;
    while (pos < code.length && depth > 0) {
      final ch = code.codeUnitAt(pos);
      if (ch == 0x28) {
        depth++;
      } else if (ch == 0x29) {
        depth--;
        if (depth == 0) {
          break;
        }
      }
      pos++;
    }
    final args = code.substring(match.end, pos);
    if (_borderRadiusFieldPattern.hasMatch(args)) {
      lines.add(_lineAtOffset(code, match.start));
    }
  }
  return lines;
}

class _StringLiteral {
  const _StringLiteral({required this.line, required this.text});

  final int line;
  final String text;
}

class _DirectiveMatch {
  const _DirectiveMatch({
    required this.line,
    required this.keyword,
    required this.uri,
  });

  final int line;
  final String keyword;
  final String uri;
}

/// 轻量 Dart 源码扫描器：
/// - 正确跳过 `//` 单行注释与可嵌套的 `/* ... */` 块注释；
/// - 正确识别 `'...'` / `"..."` / `'''...'''` / `"""..."""` 及 `r` 原始字符串与 `${...}` 插值；
/// - 同步产出：去除注释后的源码、去除注释与字符串体后的源码（均保留行号）、所有字符串字面量、顶层 `import`/`export` 指令。
class _DartSourceScanResult {
  const _DartSourceScanResult({
    required this.codeWithoutComments,
    required this.codeWithoutCommentsOrStrings,
    required this.stringLiterals,
    required this.directives,
  });

  final String codeWithoutComments;
  final String codeWithoutCommentsOrStrings;
  final List<_StringLiteral> stringLiterals;
  final List<_DirectiveMatch> directives;
}

class _DartSourceScanner {
  _DartSourceScanner(this.source);

  final String source;
  final StringBuffer _stripped = StringBuffer();
  final StringBuffer _strippedCodeOnly = StringBuffer();
  final List<_StringLiteral> _literals = [];
  final List<_DirectiveMatch> _directives = [];

  int _index = 0;
  int _line = 1;
  int _braceDepth = 0;
  String? _activeDirectiveKeyword;

  _DartSourceScanResult scan() {
    _scanCode(stopAtClosingBrace: false);
    return _DartSourceScanResult(
      codeWithoutComments: _stripped.toString(),
      codeWithoutCommentsOrStrings: _strippedCodeOnly.toString(),
      stringLiterals: _literals,
      directives: _directives,
    );
  }

  void _scanCode({required bool stopAtClosingBrace}) {
    var localBraceDepth = stopAtClosingBrace ? 1 : 0;
    while (_index < source.length) {
      final ch = source.codeUnitAt(_index);

      // 单行注释 //
      if (ch == 0x2F && _peek(1) == 0x2F) {
        _skipLineComment();
        continue;
      }

      // 块注释 /* ... */（Dart 支持嵌套块注释）
      if (ch == 0x2F && _peek(1) == 0x2A) {
        _skipBlockComment();
        continue;
      }

      // 原始字符串 r'...' / r"..." / r'''...''' / r"""..."""
      if (ch == 0x72 &&
          !_isIdentChar(_peek(-1)) &&
          (_peek(1) == 0x27 || _peek(1) == 0x22)) {
        _emitChar(ch);
        _advance();
        _scanStringLiteral(isRaw: true);
        continue;
      }

      // 普通字符串 '...' / "..." / '''...''' / """..."""
      if (ch == 0x27 || ch == 0x22) {
        _scanStringLiteral(isRaw: false);
        continue;
      }

      // 顶层 import / export 指令追踪
      if (!stopAtClosingBrace &&
          _braceDepth == 0 &&
          _activeDirectiveKeyword == null &&
          _isIdentStart(ch) &&
          !_isIdentChar(_peek(-1)) &&
          _peek(-1) != 0x2E) {
        final word = _readIdentifier();
        if ((word == 'import' || word == 'export') &&
            _nextCodeTokenStartsString()) {
          _activeDirectiveKeyword = word;
        }
        continue;
      }

      if (ch == 0x7B) {
        _braceDepth++;
        if (stopAtClosingBrace) {
          localBraceDepth++;
        }
      } else if (ch == 0x7D) {
        if (_braceDepth > 0) {
          _braceDepth--;
        }
        if (stopAtClosingBrace) {
          localBraceDepth--;
          _emitChar(ch);
          _advance();
          if (localBraceDepth == 0) {
            return;
          }
          continue;
        }
      } else if (ch == 0x3B && !stopAtClosingBrace && _braceDepth == 0) {
        _activeDirectiveKeyword = null;
      }

      _emitChar(ch);
      _advance();
    }
  }

  String _readIdentifier() {
    final start = _index;
    while (_index < source.length && _isIdentChar(source.codeUnitAt(_index))) {
      _emitChar(source.codeUnitAt(_index));
      _advance();
    }
    return source.substring(start, _index);
  }

  bool _nextCodeTokenStartsString() {
    var pos = _index;
    while (pos < source.length) {
      final ch = source.codeUnitAt(pos);
      if (ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D) {
        pos++;
        continue;
      }
      if (ch == 0x2F && pos + 1 < source.length) {
        final next = source.codeUnitAt(pos + 1);
        if (next == 0x2F) {
          pos += 2;
          while (pos < source.length && source.codeUnitAt(pos) != 0x0A) {
            pos++;
          }
          continue;
        }
        if (next == 0x2A) {
          pos += 2;
          var depth = 1;
          while (pos < source.length && depth > 0) {
            if (source.codeUnitAt(pos) == 0x2F &&
                pos + 1 < source.length &&
                source.codeUnitAt(pos + 1) == 0x2A) {
              depth++;
              pos += 2;
            } else if (source.codeUnitAt(pos) == 0x2A &&
                pos + 1 < source.length &&
                source.codeUnitAt(pos + 1) == 0x2F) {
              depth--;
              pos += 2;
            } else {
              pos++;
            }
          }
          continue;
        }
      }
      if (ch == 0x27 || ch == 0x22) {
        return true;
      }
      if (ch == 0x72 &&
          pos + 1 < source.length &&
          (source.codeUnitAt(pos + 1) == 0x27 ||
              source.codeUnitAt(pos + 1) == 0x22)) {
        return true;
      }
      return false;
    }
    return false;
  }

  void _scanStringLiteral({required bool isRaw}) {
    final startLine = _line;
    final quote = source.codeUnitAt(_index);
    final isTriple = _peek(1) == quote && _peek(2) == quote;
    final delimLen = isTriple ? 3 : 1;

    for (var i = 0; i < delimLen; i++) {
      _emitChar(source.codeUnitAt(_index));
      _advance();
    }

    final textBuffer = StringBuffer();

    while (_index < source.length) {
      if (isTriple) {
        if (source.codeUnitAt(_index) == quote &&
            _peek(1) == quote &&
            _peek(2) == quote) {
          for (var i = 0; i < 3; i++) {
            _emitChar(source.codeUnitAt(_index));
            _advance();
          }
          break;
        }
      } else {
        if (source.codeUnitAt(_index) == quote) {
          _emitChar(source.codeUnitAt(_index));
          _advance();
          break;
        }
      }

      final ch = source.codeUnitAt(_index);

      if (!isRaw && ch == 0x5C) {
        textBuffer.writeCharCode(ch);
        _emitStringChar(ch);
        _advance();
        if (_index < source.length) {
          final escaped = source.codeUnitAt(_index);
          textBuffer.writeCharCode(escaped);
          _emitStringChar(escaped);
          _advance();
        }
        continue;
      }

      if (!isRaw && ch == 0x24 && _peek(1) == 0x7B) {
        _emitChar(ch);
        _advance();
        _emitChar(source.codeUnitAt(_index));
        _advance();
        _scanCode(stopAtClosingBrace: true);
        continue;
      }

      textBuffer.writeCharCode(ch);
      _emitStringChar(ch);
      _advance();
    }

    final text = textBuffer.toString();
    _literals.add(_StringLiteral(line: startLine, text: text));
    if (_activeDirectiveKeyword != null && _braceDepth == 0) {
      _directives.add(
        _DirectiveMatch(
          line: startLine,
          keyword: _activeDirectiveKeyword!,
          uri: text,
        ),
      );
    }
  }

  void _skipLineComment() {
    _index += 2;
    while (_index < source.length && source.codeUnitAt(_index) != 0x0A) {
      _index++;
    }
  }

  void _skipBlockComment() {
    _index += 2;
    _stripped.write(' ');
    _strippedCodeOnly.write(' ');
    var depth = 1;
    while (_index < source.length && depth > 0) {
      if (source.codeUnitAt(_index) == 0x2F && _peek(1) == 0x2A) {
        depth++;
        _index += 2;
      } else if (source.codeUnitAt(_index) == 0x2A && _peek(1) == 0x2F) {
        depth--;
        _index += 2;
      } else {
        if (source.codeUnitAt(_index) == 0x0A) {
          _stripped.writeCharCode(0x0A);
          _strippedCodeOnly.writeCharCode(0x0A);
        }
        _advance();
      }
    }
  }

  void _emitChar(int codeUnit) {
    _stripped.writeCharCode(codeUnit);
    _strippedCodeOnly.writeCharCode(codeUnit);
  }

  void _emitStringChar(int codeUnit) {
    _stripped.writeCharCode(codeUnit);
    _strippedCodeOnly.writeCharCode(codeUnit == 0x0A ? 0x0A : 0x20);
  }

  int _peek(int offset) {
    final pos = _index + offset;
    if (pos < 0 || pos >= source.length) {
      return -1;
    }
    return source.codeUnitAt(pos);
  }

  void _advance() {
    if (source.codeUnitAt(_index) == 0x0A) {
      _line++;
    }
    _index++;
  }

  static bool _isIdentStart(int codeUnit) {
    return (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
        (codeUnit >= 0x61 && codeUnit <= 0x7A) ||
        codeUnit == 0x5F ||
        codeUnit == 0x24;
  }

  static bool _isIdentChar(int codeUnit) {
    return _isIdentStart(codeUnit) || (codeUnit >= 0x30 && codeUnit <= 0x39);
  }
}

void main() {
  test('Dart 源码扫描器正确跳过注释并提取字符串与指令', () {
    const sample = '''
// 中文单行注释，ClipRRect，import '../views/a.dart';
/* 外层中文块注释 /* 嵌套块注释 RoundedRectangleBorder */ 结束 */
import 'package:hatucampushub/data/x.dart';
export
  /* 注释 */
  '../views/leaked.dart';
final a = '普通中文 \\'转义\\' \${/* 插值注释 */ flag ? "嵌套中文" : "ok"}';
final b = r'原始中文 \\';
final c = """多行
中文""";
final d = 'https://example.com/path';
final e = 'fontSize: 12, print("hi")';
''';
    final result = _DartSourceScanner(sample).scan();
    final hanLiterals = result.stringLiterals
        .where((literal) => _hanPattern.hasMatch(literal.text))
        .toList();

    expect(hanLiterals, hasLength(4));
    expect(result.directives.map((d) => '${d.keyword}:${d.uri}').toList(), [
      'import:package:hatucampushub/data/x.dart',
      'export:../views/leaked.dart',
    ]);
    expect(_bannedShapePattern.hasMatch(result.codeWithoutComments), isFalse);
    expect(result.codeWithoutComments, contains('https://example.com/path'));
    expect(
      result.codeWithoutCommentsOrStrings,
      isNot(contains('https://example.com/path')),
    );
    expect(result.codeWithoutCommentsOrStrings, isNot(contains('fontSize:')));
    expect(result.codeWithoutCommentsOrStrings, contains('flag ?'));
  });

  test('规则 1：分层单向依赖守卫（lib/data 禁止 import/export lib/views）', () {
    final violations = <String>[];
    for (final file in _dartFilesIn(const ['lib/data'])) {
      final path = _normalizePath(file.path);
      final scan = _DartSourceScanner(file.readAsStringSync()).scan();
      for (final directive in scan.directives) {
        final resolved = _resolveLibUri(path, directive.uri);
        if (resolved != null && resolved.startsWith('lib/views/')) {
          violations.add(
            '$path:${directive.line}  ${directive.keyword} \'${directive.uri}\' '
            '-> 解析为 $resolved（违规：lib/data 层严禁依赖 lib/views 层）',
          );
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          '分层架构红线被破坏：lib/data/** 禁止 import/export lib/views/**。\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 2：UI 形状硬红线（lib 禁止 ClipRRect、RoundedRectangleBorder 与 BoxDecoration(borderRadius:)）', () {
    final violations = <String>[];
    for (final file in _dartFilesIn(const ['lib'])) {
      final path = _normalizePath(file.path);
      final code = _DartSourceScanner(file.readAsStringSync())
          .scan()
          .codeWithoutCommentsOrStrings;
      final lines = code.split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final match in _bannedShapePattern.allMatches(lines[i])) {
          violations.add(
            '$path:${i + 1}  命中禁止形状 API `${match.group(0)}` -> '
            '请改用 AppCorner / AppRadius / AppShape（superellipse）或 ClipPath.shape(shape: AppShape.xxx)',
          );
        }
      }
      for (final line in _boxDecorationBorderRadiusLines(code)) {
        violations.add(
          '$path:$line  命中 BoxDecoration(borderRadius:) -> '
          '请改用 ShapeDecoration(shape: AppShape.xxx / RoundedSuperellipseBorder)',
        );
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'UI 形状红线违规：禁止使用 ClipRRect、RoundedRectangleBorder 或 BoxDecoration(borderRadius:)，'
          '请统一使用 prism_ui 的 superellipse。\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 3：禁止泄漏本机绝对路径与个人路径（含源码、脚本、套组包与全部文档）', () {
    final violations = <String>[];
    for (final file in _textFilesIn(
      const ['lib', 'test', 'tool', 'docs', 'plugins'],
      extraFiles: _rootGovernanceFiles,
      skipSelf: true,
    )) {
      final path = _normalizePath(file.path);
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final match = _hostPathPattern.firstMatch(lines[i]);
        if (match != null) {
          violations.add('$path:${i + 1}  命中本机绝对路径模式 `${match.group(0)}`');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          '安全与可移植性红线违规：仓库代码与文档中禁止写入宿主本机个人路径。\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 4：插件系统边界与官方套组仓库完整性守卫', () {
    final violations = <String>[];

    final pluginsViewFile = File('lib/views/settings/plugins_view.dart');
    expect(
      pluginsViewFile.existsSync(),
      isTrue,
      reason: '缺少关键文件：lib/views/settings/plugins_view.dart',
    );
    final pluginSuiteSheetsFile = File(
      'lib/views/settings/plugin_suite_sheets.dart',
    );
    final featuresViewFile = File('lib/views/features/features_view.dart');
    expect(
      featuresViewFile.existsSync(),
      isTrue,
      reason: '缺少关键文件：lib/views/features/features_view.dart',
    );
    final featureTemplatesFile = File(
      'lib/views/features/templates/plugin_feature_templates.dart',
    );

    final pluginTargetFiles = <File>[
      pluginsViewFile,
      if (pluginSuiteSheetsFile.existsSync()) pluginSuiteSheetsFile,
      featuresViewFile,
      if (featureTemplatesFile.existsSync()) featureTemplatesFile,
      ..._dartFilesIn(const ['lib/data/plugins']),
    ];

    for (final file in pluginTargetFiles) {
      final path = _normalizePath(file.path);
      final scan = _DartSourceScanner(file.readAsStringSync()).scan();
      for (final literal in scan.stringLiterals) {
        for (final banned in _bannedPluginPlaceholders) {
          if (literal.text.contains(banned)) {
            violations.add('$path:${literal.line}  包含禁止的插件占位文案 `$banned`');
          }
        }
      }
    }

    // 校验功能页通过 plugin_manager.dart 的纯插件切片驱动，而非硬编码校内功能清单。
    final featuresPath = _normalizePath(featuresViewFile.path);
    final featuresScan = _DartSourceScanner(featuresViewFile.readAsStringSync())
        .scan();
    final importsPluginManager = featuresScan.directives.any((directive) {
      final resolved = _resolveLibUri(featuresPath, directive.uri);
      return resolved == 'lib/data/plugins/plugin_manager.dart';
    });
    if (!importsPluginManager) {
      violations.add(
        '$featuresPath  必须通过 lib/data/plugins/plugin_manager.dart 读取插件功能切片（空白容器宿主）',
      );
    }

    // 校验 plugins/ 与 docs/examples/ 下所有 .hatuplugin.json 套组包均符合 Schema v2。
    final suiteJsonFiles = <File>[
      for (final dirPath in const ['plugins', 'docs/examples'])
        if (Directory(dirPath).existsSync())
          ...Directory(dirPath)
              .listSync(recursive: false)
              .whereType<File>()
              .where((f) => f.path.endsWith('.hatuplugin.json')),
    ]..sort((a, b) => _normalizePath(a.path).compareTo(_normalizePath(b.path)));
    if (suiteJsonFiles.isEmpty) {
      violations.add('未找到任何 .hatuplugin.json 插件套组文件');
    }
    for (final file in suiteJsonFiles) {
      final path = _normalizePath(file.path);
      final parsed = HatuPluginSuite.parseJson(file.readAsStringSync());
      if (parsed.error != null || parsed.suite == null) {
        violations.add('$path  Schema 解析失败：${parsed.error}');
      } else if (parsed.suite!.schemaVersion != hatuPluginSchemaVersion) {
        violations.add(
          '$path  schemaVersion=${parsed.suite!.schemaVersion}（须为 v$hatuPluginSchemaVersion）',
        );
      }
    }

    // 校验 plugins/index.json 索引合法且与本地套组文件字节数、SHA-256 完全一致。
    final indexFile = File('plugins/index.json');
    if (!indexFile.existsSync()) {
      violations.add('缺少官方插件仓库索引文件：plugins/index.json');
    } else {
      try {
        final decoded = jsonDecode(indexFile.readAsStringSync());
        final parsedIndex = PluginRepoIndex.tryParse(
          decoded,
          indexUrl: 'https://example.com/plugins/index.json',
        );
        if (parsedIndex.error != null || parsedIndex.index == null) {
          violations.add('plugins/index.json 解析失败：${parsedIndex.error}');
        } else {
          for (final entry in parsedIndex.index!.plugins) {
            final fileName = Uri.parse(entry.downloadUrl).pathSegments.last;
            final bundleFile = File('plugins/$fileName');
            if (!bundleFile.existsSync()) {
              violations.add('plugins/index.json 引用的套组文件不存在：plugins/$fileName');
              continue;
            }
            final bytes = bundleFile.readAsBytesSync();
            final actualSha = sha256Hex(bytes);
            if (entry.sha256 != actualSha) {
              violations.add(
                'plugins/index.json 中 ${entry.id} 的 sha256(${entry.sha256}) '
                '与 plugins/$fileName 实际值($actualSha)不一致',
              );
            }
            if (entry.sizeBytes != null && entry.sizeBytes != bytes.length) {
              violations.add(
                'plugins/index.json 中 ${entry.id} 的 sizeBytes(${entry.sizeBytes}) '
                '与 plugins/$fileName 实际大小(${bytes.length})不一致',
              );
            }
          }
        }
      } on Object catch (e) {
        violations.add('plugins/index.json 语法或读取异常：$e');
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          '插件系统边界与仓库完整性红线违规：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 5：严格全量入 app_zh.arb 增量硬守卫（lib/views 与 lib/ui 零新增硬编码中文）', () {
    final violations = <String>[];

    for (final baselinePath in _legacyChineseStringBaseline.keys) {
      if (!File(baselinePath).existsSync()) {
        violations.add('存量中文基线登记了不存在的文件：$baselinePath，请及时从基线移除');
      }
    }

    for (final file in _dartFilesIn(const ['lib/views', 'lib/ui'])) {
      final path = _normalizePath(file.path);
      final scan = _DartSourceScanner(file.readAsStringSync()).scan();
      final hanLiterals = scan.stringLiterals
          .where((literal) => _hanPattern.hasMatch(literal.text))
          .toList();
      final count = hanLiterals.length;
      final baseline = _legacyChineseStringBaseline[path];

      if (baseline == null) {
        if (count > 0) {
          final sampleLines = hanLiterals
              .take(5)
              .map((literal) => 'L${literal.line}')
              .join(', ');
          violations.add(
            '$path  出现 $count 处硬编码中文字符串（行：$sampleLines）。'
            '新增 UI 文案必须写入 lib/l10n/app_zh.arb 并运行 flutter gen-l10n，改用 context.l10n.xxx。',
          );
        }
      } else if (count > baseline) {
        violations.add(
          '$path  硬编码中文字符串数量从基线 $baseline 增加至 $count（超出 ${count - baseline} 处）。'
          '既有文件严禁新增硬编码中文，新增 UI 文案必须写入 lib/l10n/app_zh.arb 并运行 flutter gen-l10n。',
        );
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'L10n 硬守卫拦截到新增硬编码中文：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 6：地基文档、规则单入口与 GPL-3.0 衍生溯源完整性守卫', () {
    final violations = <String>[];

    for (final path in _requiredFoundationFiles) {
      final file = File(path);
      if (!file.existsSync()) {
        violations.add('缺少关键地基文档：$path');
        continue;
      }
      if (file.readAsStringSync().trim().isEmpty) {
        violations.add('地基文档为空：$path');
      }
    }

    final agentsFile = File('AGENTS.md');
    if (agentsFile.existsSync()) {
      final byteLength = agentsFile.lengthSync();
      if (byteLength > _maxAgentsMdBytes) {
        violations.add(
          'AGENTS.md 体积为 $byteLength 字节，超过上限 $_maxAgentsMdBytes 字节（需预留余量避免触碰 24KB 截断上限）',
        );
      }
    }

    final claudeFile = File('CLAUDE.md');
    if (claudeFile.existsSync()) {
      final content = claudeFile.readAsStringSync();
      if (!content.contains('AGENTS.md')) {
        violations.add('CLAUDE.md 必须指向 AGENTS.md，避免规范入口漂移');
      }
      if (claudeFile.lengthSync() > _maxPointerStubBytes) {
        violations.add('CLAUDE.md 体积超过 $_maxPointerStubBytes 字节，禁止双份规范全文重复');
      }
    }

    final agentFile = File('AGENT.md');
    if (agentFile.existsSync() &&
        !agentFile.readAsStringSync().contains('AGENTS.md')) {
      violations.add('AGENT.md 必须指向 AGENTS.md');
    }

    final noticesFile = File('THIRD_PARTY_NOTICES.md');
    if (!noticesFile.existsSync()) {
      violations.add('缺少 THIRD_PARTY_NOTICES.md');
    } else {
      final noticesContent = noticesFile.readAsStringSync();
      for (final file in _dartFilesIn(const ['lib'])) {
        final path = _normalizePath(file.path);
        final source = file.readAsStringSync();
        if (source.contains('Derived from chen08209/FlClash') &&
            !noticesContent.contains(path)) {
          violations.add(
            '$path 标注衍生自 FlClash，但未在 THIRD_PARTY_NOTICES.md 中逐项登记',
          );
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          '地基文档与规则入口完整性检查失败：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 7：排版字阶硬红线（lib 禁止硬编码 fontSize 与 fontWeight）', () {
    final violations = <String>[];
    for (final file in _dartFilesIn(const ['lib'])) {
      final path = _normalizePath(file.path);
      final code = _DartSourceScanner(file.readAsStringSync())
          .scan()
          .codeWithoutCommentsOrStrings;
      final lines = code.split('\n');
      for (var i = 0; i < lines.length; i++) {
        for (final match in _typographyPropertyPattern.allMatches(lines[i])) {
          violations.add(
            '$path:${i + 1}  命中硬编码排版属性 `${match.group(0)}` -> '
            '请改用 AppTextStyle.xxx.of(context) / AppTextStyle.emphasis / AppTextStyle.custom',
          );
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          '排版红线违规：禁止在 lib/ 硬编码 fontSize 或 fontWeight。\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 8：图标唯一入口守卫（仅 lib/ui/icons/ 允许直接引入底层图标子文件）', () {
    final violations = <String>[];
    for (final file in _dartFilesIn(const ['lib'])) {
      final path = _normalizePath(file.path);
      if (path.startsWith('lib/ui/icons/')) {
        continue;
      }
      final scan = _DartSourceScanner(file.readAsStringSync()).scan();
      for (final directive in scan.directives) {
        final uri = directive.uri;
        final isDirectIconImport =
            uri.startsWith('package:prism_ui/icons/') ||
            uri.endsWith('app_glyphs.dart') ||
            uri.endsWith('hatu_glyphs.dart') ||
            uri.endsWith('glyph_motion.dart');
        if (isDirectIconImport) {
          violations.add(
            '$path:${directive.line}  ${directive.keyword} \'$uri\' -> '
            '请统一通过 package:hatucampushub/ui/icons/icons.dart 引入图标',
          );
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          '图标入口红线违规：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 9：WebView 与平台性能安全守卫', () {
    final violations = <String>[];
    for (final file in _dartFilesIn(const ['lib'])) {
      final path = _normalizePath(file.path);
      final code = _DartSourceScanner(file.readAsStringSync())
          .scan()
          .codeWithoutCommentsOrStrings;

      if (_inAppWebViewPattern.hasMatch(code) &&
          !_floatingBarFalsePattern.hasMatch(code)) {
        violations.add(
          '$path  使用 InAppWebView 时必须显式设置 PageScaffold(floatingBar: false)',
        );
      }

      for (final match in _initializeTimeZonesPattern.allMatches(code)) {
        violations.add(
          '$path:${_lineAtOffset(code, match.start)}  严禁调用 initializeTimeZones()，请统一使用 school_clock.dart',
        );
      }
      for (final match in _cookieManagerFlushPattern.allMatches(code)) {
        violations.add(
          '$path:${_lineAtOffset(code, match.start)}  严禁在 Android 端独立调用 CookieManager.flush()',
        );
      }
      for (final match in _printCallPattern.allMatches(code)) {
        violations.add(
          '$path:${_lineAtOffset(code, match.start)}  严禁在正式代码中使用 print()',
        );
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'WebView 与平台性能安全守卫违规：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 10：零旧版兼容回潮守卫（禁止历史迁移、旧清理钩子与 v1/兼容别名回流）', () {
    final violations = <String>[];

    const removedPaths = <String>[
      'android/app/src/main/kotlin/com/fireflyneko/hatucampushub/LegacyCleanup.kt',
      'tool/android_strings_to_arb.py',
      'docs/migration',
    ];
    for (final removed in removedPaths) {
      if (File(removed).existsSync() || Directory(removed).existsSync()) {
        violations.add('已废止的旧版兼容遗留路径仍存在：$removed');
      }
    }

    final androidDir = Directory('android/app');
    if (androidDir.existsSync()) {
      final androidBanned = RegExp(
        r'\b(?:LegacyCleanup|hatu_legacy_cleanup)\b|versionCode\s*38',
      );
      for (final entity in androidDir.listSync(recursive: true)) {
        if (entity is! File) continue;
        final path = _normalizePath(entity.path);
        if (!path.endsWith('.kt') && !path.endsWith('.kts')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final match = androidBanned.firstMatch(lines[i]);
          if (match != null) {
            violations.add('$path:${i + 1}  命中已废止的旧版兼容标识 `${match.group(0)}`');
          }
        }
      }
    }

    final arbFile = File('lib/l10n/app_zh.arb');
    if (arbFile.existsSync()) {
      final arbLines = arbFile.readAsLinesSync();
      for (var i = 0; i < arbLines.length; i++) {
        if (arbLines[i].contains('x-android-source')) {
          violations.add(
            'lib/l10n/app_zh.arb:${i + 1}  命中已废止的历史元数据 `x-android-source`',
          );
        }
      }
    }

    final legacyBundleKey = RegExp(
      r'"schemaVersion"\s*:\s*1\b|"buttonLabel"|"glyphName"|"quickJumpTarget"|"targetUrl"|"declarative_json"|"js_sandbox"',
    );
    for (final dirPath in const ['plugins', 'docs/examples']) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) continue;
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.hatuplugin.json')) {
          continue;
        }
        final path = _normalizePath(entity.path);
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final match = legacyBundleKey.firstMatch(lines[i]);
          if (match != null) {
            violations.add(
              '$path:${i + 1}  套组清单命中已废止的 v1 字段 ${match.group(0)}',
            );
          }
        }
      }
    }

    const removedSymbols = <String>[
      'LegacyCleanup',
      'hatu_legacy_cleanup',
      'showAppMessage',
      'calendarPen',
      'ScheduleImportSettingsView',
      'ScheduleImportSettings',
      'ScheduleConfig',
      'scheduleImportConfigProvider',
      'scheduleImportSettingsStoreProvider',
      'scheduleImportKeyEndpointProvider',
      'scheduleImportHasKeyProvider',
      'HomeworkSource',
      'homeworkSourceProvider',
      'migrateLegacyIfNeeded',
      'chaoxingCookie',
      'chaoxingPassword',
      'ityxbCookie',
      'ityxbPassword',
      'scheduleApiKey',
      'hatuLegacyPluginSchemaVersion',
      '_parseLegacyV1Suite',
      'AcademicProviderPluginSpec',
      'academicSpec',
      'homeworkSpec',
      'extensionSpec',
      'toCompatibilityPackage',
      'HatuPluginPackage',
      'buttonLabel',
      'glyphName',
      'quickJumpTarget',
      'targetUrl',
      'legacyEngineId',
      'legacyType',
      'builtInAcademicPluginId',
      'selectAcademicPlugin',
      'floatingBallExtensionProvider',
      'userPlugins',
      'activeAcademicId',
      'executeItem',
      'declarative_json',
      'js_sandbox',
      'hatu-installed-plugins-v1',
    ];
    final bannedSymbolPattern = RegExp('\\b(?:${removedSymbols.join('|')})\\b');

    for (final file in _dartFilesIn(const ['lib', 'test'], skipSelf: true)) {
      final path = _normalizePath(file.path);
      final source = file.readAsStringSync();
      for (final match in bannedSymbolPattern.allMatches(source)) {
        violations.add(
          '$path:${_lineAtOffset(source, match.start)}  '
          '命中已清零的旧版兼容符号 `${match.group(0)}`',
        );
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          '零旧版兼容回潮守卫拦截到遗留引用：\n'
          '${violations.join('\n')}',
    );
  });

  test('规则 11：随包官方套组资产与 plugins/ 原件逐字节一致且清单固定', () {
    final violations = <String>[];

    // 首启播种固定清单：仅这 3 个官方套组允许随包默认安装。
    const seeds = <({String asset, String source, String id})>[
      (
        asset: 'assets/plugins/edu.hatu.campus.suite.hatuplugin.json',
        source: 'plugins/湖应教务.hatuplugin.json',
        id: 'edu.hatu.campus.suite',
      ),
      (
        asset: 'assets/plugins/com.hatu.homework.chaoxing.hatuplugin.json',
        source: 'plugins/chaoxing_homework_suite.hatuplugin.json',
        id: 'com.hatu.homework.chaoxing',
      ),
      (
        asset: 'assets/plugins/com.hatu.homework.ityxb.hatuplugin.json',
        source: 'plugins/ityxb_homework_suite.hatuplugin.json',
        id: 'com.hatu.homework.ityxb',
      ),
    ];

    // 目录与 pubspec 均须严格等于上述清单：任何第 4 个资产都会直接变红。
    final assetDir = Directory('assets/plugins');
    if (!assetDir.existsSync()) {
      violations.add('缺少随包官方套组资产目录：assets/plugins');
    } else {
      final onDisk = [
        for (final entity in assetDir.listSync())
          if (entity is File) entity.path.replaceAll('\\', '/'),
      ]..sort();
      final expected = [for (final seed in seeds) seed.asset]..sort();
      if (onDisk.join('|') != expected.join('|')) {
        violations.add(
          'assets/plugins 目录内容为 ${onDisk.join('、')}，'
          '须严格等于 ${expected.join('、')}（严禁出现第 4 个随包资产）',
        );
      }
    }

    const seederPath = 'lib/data/plugins/bundled_plugin_suites.dart';
    final seederFile = File(seederPath);
    if (!seederFile.existsSync()) {
      violations.add('缺少首启播种实现文件：$seederPath');
    }
    final seederSource = seederFile.existsSync()
        ? seederFile.readAsStringSync()
        : '';
    final declaredAssets = RegExp(r"'assets/plugins/[^']+'")
        .allMatches(seederSource)
        .length;
    if (declaredAssets != seeds.length) {
      violations.add(
        '$seederPath  随包资产条目数为 $declaredAssets（须固定为 ${seeds.length}），'
        '严禁扩充首启默认安装范围',
      );
    }
    final declaredIds = RegExp(
      r"^\s*'(com\.[^']+|edu\.[^']+)',\s*$",
      multiLine: true,
    ).allMatches(seederSource).length;
    if (declaredIds != seeds.length) {
      violations.add(
        '$seederPath  官方套组 id 条目数为 $declaredIds（须固定为 ${seeds.length}），'
        '严禁扩充首启默认安装范围',
      );
    }

    final pubspecFile = File('pubspec.yaml');
    final pubspecSource = pubspecFile.existsSync()
        ? pubspecFile.readAsStringSync()
        : '';
    final registeredAssets =
        RegExp(r'^\s*-\s+assets/plugins/[^\s]+$', multiLine: true)
            .allMatches(pubspecSource)
            .map((match) => match.group(0)!.trim().substring(2).trim())
            .toList();
    if (registeredAssets.length != seeds.length ||
        registeredAssets.toSet().length != seeds.length) {
      violations.add(
        'pubspec.yaml 注册的 assets/plugins 条目数为 '
        '${registeredAssets.length}（须严格为 ${seeds.length}），严禁出现第 4 个随包资产',
      );
    }

    for (final seed in seeds) {
      if (!seederSource.contains(seed.asset)) {
        violations.add('$seederPath  未登记随包资产：${seed.asset}');
      }
      if (!seederSource.contains("'${seed.id}'")) {
        violations.add('$seederPath  未登记官方套组 id：${seed.id}');
      }
      if (!pubspecSource.contains(seed.asset)) {
        violations.add('pubspec.yaml 未注册随包资产：${seed.asset}');
      }
      final assetFile = File(seed.asset);
      if (!assetFile.existsSync()) {
        violations.add('缺少随包官方套组资产：${seed.asset}');
        continue;
      }
      final sourceFile = File(seed.source);
      if (!sourceFile.existsSync()) {
        violations.add('缺少官方套组原件：${seed.source}');
        continue;
      }
      final assetBytes = assetFile.readAsBytesSync();
      final sourceBytes = sourceFile.readAsBytesSync();
      if (String.fromCharCodes(assetBytes) !=
          String.fromCharCodes(sourceBytes)) {
        violations.add('${seed.asset}  与 ${seed.source} 内容不一致（需重新复制随包资产）');
      }
      final parsed = HatuPluginSuite.parseJson(assetFile.readAsStringSync());
      if (parsed.error != null || parsed.suite == null) {
        violations.add('${seed.asset}  Schema 解析失败：${parsed.error}');
      } else if (parsed.suite!.id != seed.id) {
        violations.add(
          '${seed.asset}  套组 id 为 ${parsed.suite!.id}，与清单 ${seed.id} 不符',
        );
      }
    }

    expect(violations, isEmpty, reason: '随包官方套组资产守卫违规：${violations.join('；')}');
  });
}

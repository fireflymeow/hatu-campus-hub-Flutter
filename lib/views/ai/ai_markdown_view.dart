import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_math_fork/flutter_math.dart' as math;
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:prism_ui/prism_ui.dart';

import 'ai_mermaid_view.dart';

/// 将 CommonMark/GFM 语法树转换成 Flutter 组件，供流式对话和本地文档共用。
class AiMarkdownView extends StatefulWidget {
  const AiMarkdownView({
    super.key,
    required this.text,
    this.compact = false,
    this.streaming = false,
    this.onRendered,
  });

  final String text;
  final bool compact;
  final bool streaming;

  /// 流式更新从解析到该帧绘制完成的耗时，用于数据层自适应节流。
  final ValueChanged<Duration>? onRendered;

  @override
  State<AiMarkdownView> createState() => _AiMarkdownViewState();
}

class _AiMarkdownViewState extends State<AiMarkdownView> {
  final _links = <TapGestureRecognizer>[];
  final _anchors = <String, GlobalKey>{};
  List<md.Node> _nodes = const [];
  int? _tailRevealOffset;
  Stopwatch? _renderClock;
  Timer? _revealTimer;
  String _visibleText = '';
  bool _canAnimate = false;
  int _catchUpSteps = 0;
  static final _fence = RegExp(r'^[ \t]*(`{3,}|~{3,}|\$\$)');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _canAnimate =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    _syncReveal();
  }

  void _syncReveal() {
    if (!_canAnimate || _visibleText == widget.text) {
      _revealTimer?.cancel();
      _revealTimer = null;
      if (!widget.streaming || MediaQuery.disableAnimationsOf(context)) {
        _show(widget.text);
      }
      return;
    }
    if (!widget.text.startsWith(_visibleText)) {
      _show(widget.text);
      return;
    }
    _revealTimer ??= Timer.periodic(const Duration(milliseconds: 36), (_) {
      final remaining = widget.text.substring(_visibleText.length);
      if (remaining.isEmpty) {
        _syncReveal();
        return;
      }
      final count = widget.streaming
          ? (remaining.length ~/ 18).clamp(1, 12)
          : (remaining.length / _catchUpSteps.clamp(1, 4)).ceil();
      if (_catchUpSteps > 0) _catchUpSteps--;
      final next = widget.streaming
          ? _nextStreamingText(remaining, count)
          : remaining.characters.take(count).toString();
      if (next.isEmpty) {
        _revealTimer?.cancel();
        _revealTimer = null;
        return;
      }
      setState(() => _show(_visibleText + next));
      _syncReveal();
    });
  }

  String _nextStreamingText(String remaining, int count) {
    final lineEnd = remaining.indexOf('\n');
    if (_visibleText.isEmpty || _visibleText.endsWith('\n')) {
      // 结构标记按完整边界提交，避免在正文和块级组件之间闪切。
      if (_fence.firstMatch(remaining) case final match?) {
        final marker = RegExp.escape(match.group(1)!);
        final close = RegExp(
          '^\\s*$marker[ \\t]*\$',
          multiLine: true,
        ).firstMatch(lineEnd < 0 ? '' : remaining.substring(lineEnd + 1));
        if (close == null) return '';
        return remaining.substring(0, lineEnd + 1 + close.end);
      }
      if (remaining.startsWith('|')) {
        if (lineEnd < 0) return '';
        if (!_visibleText.trimRight().split('\n').last.startsWith('|')) {
          final delimiterEnd = remaining.indexOf('\n', lineEnd + 1);
          if (delimiterEnd < 0) return '';
          return remaining.substring(0, delimiterEnd + 1);
        }
        return remaining.substring(0, lineEnd + 1);
      }
    }
    final line = lineEnd < 0 ? remaining : remaining.substring(0, lineEnd + 1);
    return line.characters.take(count).toString();
  }

  void _show(String text) {
    if (_visibleText == text) return;
    _visibleText = text;
    if (widget.onRendered != null) _renderClock = Stopwatch()..start();
    _parse();
  }

  @override
  void initState() {
    super.initState();
    if (!widget.streaming) _show(widget.text);
  }

  @override
  void didUpdateWidget(covariant AiMarkdownView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streaming && !widget.streaming) _catchUpSteps = 4;
    if (!oldWidget.streaming && !widget.streaming && _catchUpSteps == 0) {
      _show(widget.text);
    }
    _syncReveal();
  }

  void _parse() {
    _anchors.clear();
    final previous = _nodes;
    _tailRevealOffset = null;
    _nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: [_MathSyntax()],
      blockSyntaxes: const [_DisplayMathSyntax()],
      encodeHtml: false,
    ).parse(_visibleText.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));
    if (!widget.streaming || _nodes.isEmpty) return;
    final index = _nodes.length - 1;
    final text = _plainParagraph(_nodes.last);
    final oldText = index < previous.length
        ? _plainParagraph(previous[index])
        : '';
    if (text != null &&
        oldText != null &&
        text.length > oldText.length &&
        text.length - oldText.length <= 96 &&
        text.startsWith(oldText)) {
      _tailRevealOffset = oldText.length;
    }
  }

  String? _plainParagraph(md.Node node) {
    if (node is! md.Element || node.tag != 'p') return null;
    final children = node.children ?? const [];
    return children.every((child) => child is md.Text)
        ? node.textContent
        : null;
  }

  void _clearLinks() {
    for (final link in _links) {
      link.dispose();
    }
    _links.clear();
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _clearLinks();
    super.dispose();
  }

  TextStyle get _body =>
      (widget.compact ? AppTextStyle.subheadline : AppTextStyle.body)
          .of(context)
          .copyWith(color: context.colorScheme.onSurface, height: 1.5);

  @override
  Widget build(BuildContext context) {
    _clearLinks();
    if (_renderClock case final clock?) {
      _renderClock = null;
      final report = widget.onRendered;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        clock.stop();
        report?.call(clock.elapsed);
      });
    }
    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_nodes.isNotEmpty) SelectionArea(child: _blocks(_nodes)),
          if (widget.streaming)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SizedBox.square(
                key: const ValueKey('ai_stream_cursor'),
                dimension: 5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colorScheme.onSurfaceVariant,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _blocks(List<md.Node> nodes) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: widget.compact ? 8 : 12,
    children: nodes.map(_block).toList(),
  );

  Widget _block(md.Node node) {
    if (node is! md.Element) return Text(node.textContent, style: _body);
    final children = node.children ?? const [];
    switch (node.tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final size = switch (node.tag) {
          'h1' => widget.compact ? AppTextStyle.title3 : AppTextStyle.title2,
          'h2' => AppTextStyle.title3,
          'h3' => AppTextStyle.headline,
          _ => AppTextStyle.subheadline,
        };
        return Semantics(
          header: true,
          child: Padding(
            padding: EdgeInsets.only(top: widget.compact ? 3 : 6),
            child: _rich(children, size.of(context, emphasized: true)),
          ),
        );
      case 'blockquote':
        return DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(width: 3, color: context.colorScheme.primary),
            ),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: _blocks(children),
          ),
        );
      case 'pre':
        final code = children.whereType<md.Element>().firstOrNull;
        final language = (code?.attributes['class'] ?? '').replaceFirst(
          'language-',
          '',
        );
        final source = node.textContent.replaceFirst(RegExp(r'\n$'), '');
        if (language.toLowerCase() == 'mermaid' &&
            !widget.streaming &&
            source.trim().isNotEmpty) {
          return AiMermaidView(source: source);
        }
        return _MarkdownCodeCard(
          language: language,
          code: source,
          compact: widget.compact,
        );
      case 'ul' || 'ol':
        return _list(node, children);
      case 'table':
        return _table(children);
      case 'hr':
        return const Divider(height: 14, thickness: 0);
      case 'math-block':
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _formula(node.textContent, _body, display: true),
        );
      case 'p':
        final offset = identical(node, _nodes.lastOrNull)
            ? _tailRevealOffset
            : null;
        if (widget.streaming &&
            offset != null &&
            !MediaQuery.disableAnimationsOf(context) &&
            TickerMode.valuesOf(context).enabled) {
          return _revealParagraph(node, offset);
        }
        return _rich(children, _body);
      default:
        return children.isEmpty
            ? Text(node.textContent, style: _body)
            : _blocks(children);
    }
  }

  Widget _revealParagraph(md.Element node, int offset) {
    final text = node.textContent;
    final prefix = text.substring(0, offset);
    final revealed = text.substring(offset);
    final body = _body;
    final color = context.colorScheme.onSurface;
    return TweenAnimationBuilder<double>(
      key: ObjectKey(node),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 1, end: 0),
      builder: (context, remaining, _) {
        if (remaining == 0) return Text(text, style: body);
        return Text.rich(
          TextSpan(
            style: body,
            children: [
              TextSpan(text: prefix),
              TextSpan(
                text: revealed,
                style: TextStyle(
                  color: color.withValues(alpha: 1 - remaining * 0.24),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _list(md.Element list, List<md.Node> nodes) {
    final ordered = list.tag == 'ol';
    final start = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (final (index, item) in nodes.whereType<md.Element>().indexed)
          Row(
            spacing: 6,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_startsWithTask(item))
                Text(ordered ? '${start + index}.' : '•', style: _body),
              Expanded(
                key: _anchorKey(item.attributes['id']),
                child: _listItem(item),
              ),
            ],
          ),
      ],
    );
  }

  bool _startsWithTask(md.Element item) {
    var first = item.children?.firstOrNull;
    if (first is md.Element && first.tag == 'p') {
      first = first.children?.firstOrNull;
    }
    return first is md.Element && first.tag == 'input';
  }

  Widget _listItem(md.Element item) {
    final blocks = <Widget>[];
    final pending = <md.Node>[];
    for (final child in item.children ?? const <md.Node>[]) {
      if (child is md.Element &&
          const {
            'p',
            'ul',
            'ol',
            'pre',
            'blockquote',
            'table',
            'math-block',
          }.contains(child.tag)) {
        if (pending.isNotEmpty) {
          blocks.add(_rich(pending, _body));
          pending.clear();
        }
        blocks.add(_block(child));
      } else {
        pending.add(child);
      }
    }
    if (pending.isNotEmpty) blocks.add(_rich(pending, _body));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: blocks,
    );
  }

  Widget _table(List<md.Node> groups) {
    final rows = [
      for (final group in groups.whereType<md.Element>())
        ...(group.children ?? const []).whereType<md.Element>(),
    ];
    final twoColumns = rows.firstOrNull?.children?.length == 2;
    final colors = context.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final fitToWidth = twoColumns && constraints.hasBoundedWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            columnWidths: fitToWidth
                ? {
                    0: FixedColumnWidth(width * 0.58),
                    1: FixedColumnWidth(width * 0.42),
                  }
                : null,
            border: TableBorder(
              horizontalInside: BorderSide(
                color: colors.onSurface.withValues(alpha: 0.12),
              ),
            ),
            children: [
              for (final row in rows)
                TableRow(
                  children: [
                    for (final cell
                        in (row.children ?? const []).whereType<md.Element>())
                      Container(
                        constraints: BoxConstraints(
                          maxWidth: widget.compact ? 160 : 220,
                        ),
                        padding: const EdgeInsetsDirectional.only(
                          end: 8,
                          top: 6,
                          bottom: 6,
                        ),
                        child: Semantics(
                          header: cell.tag == 'th',
                          child: _rich(
                            cell.children ?? const [],
                            AppTextStyle.footnote
                                .of(context, emphasized: cell.tag == 'th')
                                .copyWith(
                                  color: colors.onSurface,
                                  height: 1.35,
                                ),
                            alignment: switch (cell.attributes['align']) {
                              'right' => TextAlign.right,
                              'center' => TextAlign.center,
                              _ => TextAlign.start,
                            },
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _rich(List<md.Node> nodes, TextStyle style, {TextAlign? alignment}) =>
      Text.rich(
        TextSpan(
          style: style,
          children: nodes.map((node) => _inline(node, style)).toList(),
        ),
        textAlign: alignment,
      );

  InlineSpan _inline(
    md.Node node,
    TextStyle style, {
    TapGestureRecognizer? link,
  }) {
    if (node is! md.Element) {
      return TextSpan(text: node.textContent, recognizer: link);
    }
    final children = node.children ?? const [];
    switch (node.tag) {
      case 'br':
        return const TextSpan(text: '\n');
      case 'input':
        final checked = node.attributes.containsKey('checked');
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Semantics(
            checked: checked,
            child: Text(checked ? '☑' : '☐', style: style),
          ),
        );
      case 'math-inline':
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: _formula(node.textContent, style),
        );
      case 'img':
        final alt = node.attributes['alt'] ?? '';
        final uri = _webUri(node.attributes['src']);
        return uri == null
            ? TextSpan(text: alt)
            : WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: _MarkdownImage(key: ValueKey(uri), uri: uri, label: alt),
              );
      case 'code':
        return TextSpan(
          text: node.textContent,
          recognizer: link,
          style: TextStyle(
            fontFamily: 'monospace',
            backgroundColor: context.colorScheme.onSurface.withValues(
              alpha: 0.08,
            ),
          ),
        );
      case 'a':
        final uri = _webUri(node.attributes['href']);
        final href = node.attributes['href'];
        final anchor = href != null && href.startsWith('#')
            ? _anchorKey(href.substring(1))
            : null;
        if (uri != null || anchor != null) {
          link = TapGestureRecognizer()
            ..onTap = () {
              if (uri != null) {
                unawaited(openExternalLibraryUrl(uri.toString()));
              } else if (anchor?.currentContext case final target?) {
                unawaited(Scrollable.ensureVisible(target));
              }
            };
          _links.add(link);
        }
        final key = _anchorKey(node.attributes['id']);
        if (key != null) {
          return WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Text.rich(
              key: key,
              TextSpan(
                style: style.copyWith(color: context.colorScheme.primary),
                children: children
                    .map((child) => _inline(child, style, link: link))
                    .toList(),
              ),
            ),
          );
        }
    }
    return TextSpan(
      style: switch (node.tag) {
        'strong' => AppTextStyle.emphasis,
        'em' => const TextStyle(fontStyle: FontStyle.italic),
        'del' => const TextStyle(decoration: TextDecoration.lineThrough),
        'sup' => AppTextStyle.caption2.of(context),
        'a' when link != null => TextStyle(
          color: context.colorScheme.primary,
          decoration: TextDecoration.underline,
        ),
        _ => null,
      },
      children: children
          .map((child) => _inline(child, style, link: link))
          .toList(),
    );
  }

  GlobalKey? _anchorKey(String? id) => id != null && id.startsWith('fn')
      ? _anchors.putIfAbsent(id, GlobalKey.new)
      : null;

  Widget _formula(String source, TextStyle style, {bool display = false}) =>
      math.Math.tex(
        source,
        mathStyle: display ? math.MathStyle.display : math.MathStyle.text,
        textStyle: style,
        onErrorFallback: (_) => Text(source, style: style),
      );
}

Uri? _webUri(String? value) {
  final uri = Uri.tryParse(value ?? '');
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

class _MarkdownImage extends StatefulWidget {
  const _MarkdownImage({super.key, required this.uri, required this.label});

  final Uri uri;
  final String label;

  @override
  State<_MarkdownImage> createState() => _MarkdownImageState();
}

class _MarkdownImageState extends State<_MarkdownImage> {
  bool _load = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label.isEmpty
        ? context.l10n.aiRichTextLoadImage
        : widget.label;
    if (!_load) {
      return TextButton(
        onPressed: () => setState(() => _load = true),
        child: Text(label),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 280),
      child: Image.network(
        widget.uri.toString(),
        semanticLabel: label,
        cacheWidth: 1000,
        errorBuilder: (_, _, _) => Text(label),
      ),
    );
  }
}

class _MathSyntax extends md.InlineSyntax {
  _MathSyntax() : super(r'\\\((.+?)\\\)|\$(?![\s$])([^$\n]+?)\$(?![\d$])');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(
      md.Element.text('math-inline', (match[1] ?? match[2]!).trim()),
    );
    return true;
  }
}

class _DisplayMathSyntax extends md.BlockSyntax {
  const _DisplayMathSyntax();

  @override
  RegExp get pattern => _displayMath;

  static final _displayMath = RegExp(r'^ {0,3}([$][$]|\\\[)(.*)$');

  @override
  md.Node parse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content)!;
    final close = match[1] == r'$$' ? r'$$' : r'\]';
    final lines = <String>[];
    var line = match[2]!.trim();
    while (true) {
      parser.advance();
      if (line.endsWith(close)) {
        lines.add(line.substring(0, line.length - close.length));
        return md.Element.text('math-block', lines.join('\n').trim());
      }
      lines.add(line);
      if (parser.isDone) break;
      line = parser.current.content.trimRight();
    }
    return md.Element.text('p', '${match[1]} ${lines.join('\n')}');
  }
}

class _MarkdownCodeCard extends StatelessWidget {
  const _MarkdownCodeCard({
    required this.language,
    required this.code,
    required this.compact,
  });

  final String language;
  final String code;
  final bool compact;

  Future<void> _copyCode(BuildContext context) async {
    final l10n = context.l10n;
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;
    showAppToast(context, l10n.aiHubCopied, level: BannerLevel.success);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final surfaceLevel = context.raisedSurfaceLevel;
    final codeStyle = AppTextStyle.footnote
        .of(context)
        .copyWith(
          fontFamily: 'monospace',
          fontFamilyFallback: const ['Consolas', 'Menlo', 'Courier New'],
          color: colorScheme.onSurface,
        );

    return Surface(
      color: surfaceLevel.colorOf(colorScheme),
      shape: AppShape.md,
      clipBehavior: Clip.antiAlias,
      child: SurfaceScope(
        level: surfaceLevel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: 6,
              ),
              child: Row(
                spacing: 6,
                children: [
                  GlyphIcon(
                    AppGlyphs.code,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  Expanded(
                    child: Text(
                      language,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ),
                  PressRegion(
                    onTap: () => unawaited(_copyCode(context)),
                    shape: AppShape.sm,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          GlyphIcon(
                            AppGlyphs.copy,
                            size: 14,
                            color: colorScheme.primary,
                          ),
                          Text(
                            l10n.aiHubCopyCode,
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 0),
            Padding(
              padding: EdgeInsets.all(compact ? 10 : 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text.rich(
                  highlightCode(code, language, codeStyle, colorScheme),
                  softWrap: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _codeToken = RegExp(
  r'(//[^\n]*|#[^\n]*|/\*[\s\S]*?\*/)'
  r'|("(?:\\.|[^"\\\n])*"|'
  "'"
  r"(?:\\.|[^'\\\n])*"
  "'"
  r'|`[^`]*`)'
  r'|(\b\d+(?:\.\d+)?\b)'
  r'|\b(abstract|as|async|await|break|case|catch|class|const|continue|def|'
  r'default|do|elif|else|enum|export|extends|false|final|fn|for|from|func|'
  r'function|if|impl|import|in|interface|is|lambda|let|match|mut|new|null|'
  r'package|private|protected|public|pub|return|select|static|struct|super|'
  r'switch|this|throw|true|try|type|val|var|void|where|while|with|yield|'
  r'None|True|False|SELECT|FROM|WHERE|AND|OR|INSERT|UPDATE|DELETE)\b',
);

/// 轻量代码着色：注释、字符串、数字与常见关键字，不依赖语言专用解析器。
@visibleForTesting
TextSpan highlightCode(
  String code,
  String language,
  TextStyle base,
  ColorScheme colors,
) {
  final hashComments = const {
    'python',
    'py',
    'bash',
    'sh',
    'shell',
    'yaml',
    'yml',
    'toml',
    'ruby',
    'r',
  }.contains(language.toLowerCase());
  final spans = <TextSpan>[];
  var cursor = 0;
  for (final match in _codeToken.allMatches(code)) {
    final comment = match[1];
    if (comment != null && comment.startsWith('#') && !hashComments) continue;
    if (match.start > cursor) {
      spans.add(TextSpan(text: code.substring(cursor, match.start)));
    }
    spans.add(
      TextSpan(
        text: match[0],
        style: switch (match) {
          _ when comment != null => TextStyle(
            color: colors.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
          _ when match[2] != null => TextStyle(color: colors.tertiary),
          _ when match[3] != null => TextStyle(color: colors.secondary),
          _ => AppTextStyle.emphasis.copyWith(color: colors.primary),
        },
      ),
    );
    cursor = match.end;
  }
  if (cursor < code.length) spans.add(TextSpan(text: code.substring(cursor)));
  return TextSpan(style: base, children: spans);
}

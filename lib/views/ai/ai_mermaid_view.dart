// 湖应通 AI 图示查看器：在受限的离线 WebView 内用仓内 Mermaid bundle 渲染。
//
// 边界：不联网、不注入用户脚本、不建立 JS→Dart 桥；图示源码只以 UTF-8 文本
// Base64 单向传入页面，页面不做任何 HTML/JS 拼接。宿主页面与限流规则见
// assets/ai_mermaid/README.md，改动时两处必须同步。

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:share_plus/share_plus.dart';

/// 宿主页面的资产键，需在 `pubspec.yaml` 声明 `assets/ai_mermaid/`。
const _hostAssetKey = 'assets/ai_mermaid/mermaid_host.html';

/// Android WebView 读取 Flutter 资产的固定前缀，与 [_hostAssetKey] 一一对应。
const _assetOrigin = 'file:///android_asset/flutter_assets/';

const _hostUrl = '$_assetOrigin$_hostAssetKey';

/// 单次传入页面的源码上限，只为守住平台通道体积。
///
/// 业务层面的长度、行数与复杂度限制全部在 `mermaid_host.js` 内执行并就地报错。
const _maxTransferChars = 120000;

/// 页面加载看门狗：超时仍无 `onLoadStop` 时转为可见的可重试失败态。
const _loadWatchdog = Duration(seconds: 12);

/// 聊天中的离线 Mermaid 画布。
class AiMermaidView extends StatefulWidget {
  const AiMermaidView({
    super.key,
    required this.source,
    this.fullScreen = false,
  });

  final String source;
  final bool fullScreen;

  @override
  State<AiMermaidView> createState() => _AiMermaidViewState();
}

class _AiMermaidViewState extends State<AiMermaidView> {
  InAppWebViewController? _controller;
  Widget? _browser;
  Timer? _watchdog;
  var _prepared = false;
  var _exporting = false;
  var _browserAvailable = false;
  var _loading = true;
  var _attempt = 0;
  String? _failure;

  /// 超出平台通道上限时不再传给页面，直接展示失败态。
  bool get _transferable => widget.source.length <= _maxTransferChars;

  @override
  void initState() {
    super.initState();
    if (!_transferable) {
      _loading = false;
      _failure = '${widget.source.length} > $_maxTransferChars';
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) {
      return;
    }
    _prepared = true;
    unawaited(_prepareBrowser());
  }

  Future<void> _prepareBrowser() async {
    try {
      await prepareWebView(context);
      if (!mounted) {
        return;
      }
      setState(() => _browserAvailable = true);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _failure = _describe(error);
      });
    }
  }

  @override
  void didUpdateWidget(covariant AiMermaidView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fullScreen != widget.fullScreen || !_transferable) {
      _browser = null;
    }
    final controller = _controller;
    if (oldWidget.source != widget.source && controller != null && !_loading) {
      unawaited(_deliverSource(controller));
    }
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(_stopQuietly(controller));
    }
    super.dispose();
  }

  Future<void> _stopQuietly(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Object {
      // 平台视图可能已随弹窗销毁。
    }
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(_loadWatchdog, () {
      if (!mounted || !_loading) {
        return;
      }
      setState(() {
        _loading = false;
        _failure = 'load timeout';
      });
    });
  }

  Future<void> _handleLoadStop(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    _watchdog?.cancel();
    if (!mounted) {
      return;
    }
    setState(() => _loading = false);
    await _deliverSource(controller);
  }

  /// 把源码作为 Base64 文本单向交给宿主页面；页面自身负责校验与错误展示。
  Future<void> _deliverSource(InAppWebViewController controller) async {
    if (!mounted || !_transferable) {
      return;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = _hexColor(context.colorScheme.surface);
    final payload = base64.encode(utf8.encode(widget.source));
    try {
      await controller.evaluateJavascript(
        source: "window.hatuMermaid.start('$payload', $dark, '$background');",
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _failure = _describe(error));
    }
  }

  void _retry() {
    if (!_transferable) {
      return;
    }
    _watchdog?.cancel();
    setState(() {
      _attempt += 1;
      _browser = null;
      _loading = true;
      _failure = null;
    });
  }

  /// 只允许宿主页面自身加载；SVG 里的外链与任何跳转一律拦截。
  Future<NavigationActionPolicy> _handleNavigation(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final target = action.request.url?.toString() ?? '';
    if (target == _hostUrl || target == 'about:blank') {
      return NavigationActionPolicy.ALLOW;
    }
    return NavigationActionPolicy.CANCEL;
  }

  void _handleReceivedError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    if (request.isForMainFrame != true || !mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _failure = _describe(error);
    });
  }

  Future<void> _exportImage({required bool share}) async {
    final controller = _controller;
    if (_exporting || controller == null) return;
    setState(() => _exporting = true);
    final l10n = context.l10n;
    try {
      final ready = await controller.evaluateJavascript(
        source: "document.querySelector('#diagram svg') !== null",
      );
      if (ready != true) throw StateError('Diagram is not ready');
      final bytes = await controller.takeScreenshot();
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) throw StateError('Empty capture');

      const fileName = 'mermaid-diagram.png';
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png')],
            fileNameOverrides: [fileName],
          ),
        );
      } else {
        final saved = await NativeBridge.savePngFile(
          fileName: fileName,
          bytes: bytes,
        );
        if (saved && mounted) {
          showAppToast(
            context,
            l10n.aiRichTextImageSaved,
            level: BannerLevel.success,
          );
        }
      }
    } on Object {
      if (mounted) {
        showAppToast(
          context,
          l10n.aiRichTextImageExportFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (widget.fullScreen) {
      final canExport = !_loading && _failure == null && !_exporting;
      return PageScaffold(
        title: l10n.aiRichTextDiagram,
        floatingBar: false,
        resizeToAvoidBottomInset: false,
        iconActions: [
          IconButtonData(
            tooltip: l10n.aiRichTextSaveImage,
            glyph: HatuGlyphs.download,
            onPressed: canExport
                ? () => unawaited(_exportImage(share: false))
                : null,
          ),
          IconButtonData(
            tooltip: l10n.aiRichTextShareImage,
            glyph: HatuGlyphs.share,
            onPressed: canExport
                ? () => unawaited(_exportImage(share: true))
                : null,
          ),
        ],
        body: SafeArea(
          child: SizedBox.expand(child: Builder(builder: _buildBody)),
        ),
      );
    }
    return Surface(
      shape: AppShape.md,
      color: context.raisedSurfaceLevel.colorOf(context.colorScheme),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 280,
        child: Semantics(
          label: l10n.aiRichTextDiagram,
          child: PageScaffold(
            floatingBar: false,
            showBar: false,
            resizeToAvoidBottomInset: false,
            body: Stack(
              fit: StackFit.expand,
              children: [
                Builder(builder: _buildBody),
                PositionedDirectional(
                  top: 6,
                  end: 6,
                  child: IconButton.filled(
                    tooltip: l10n.aiRichTextDiagramFullScreen,
                    icon: const GlyphIcon(HatuGlyphs.maximize2, size: 18),
                    onPressed: () => unawaited(
                      BaseNavigator.push<void>(
                        context,
                        AiMermaidView(source: widget.source, fullScreen: true),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = context.l10n;
    final failure = _failure;
    if (failure != null || !_transferable) {
      return Center(
        child: IntrinsicHeight(
          child: NullStatus(
            label: l10n.commonErrorRetry,
            description: failure,
            illustration: const _MermaidErrorIllustration(),
            action: _browserAvailable && _transferable
                ? FilledButton(onPressed: _retry, child: Text(l10n.aiHubRetry))
                : null,
          ),
        ),
      );
    }
    if (!_browserAvailable) {
      return const Center(child: ActivityIndicator());
    }
    return _browser ??= InAppWebView(
      gestureRecognizers: const {
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
      key: ValueKey(('ai-mermaid', _attempt)),
      initialUrlRequest: URLRequest(url: WebUri(_hostUrl)),
      initialSettings: _settings,
      onWebViewCreated: (controller) {
        _controller = controller;
        _startWatchdog();
      },
      onLoadStop: _handleLoadStop,
      onReceivedError: _handleReceivedError,
      shouldOverrideUrlLoading: _handleNavigation,
      onCreateWindow: (_, _) async => false,
    );
  }

  /// 受限 WebView：只读本机资产，彻底断开网络、窗口、跨源文件与调试桥。
  static final _settings = InAppWebViewSettings(
    javaScriptEnabled: true,
    javaScriptBridgeEnabled: false,
    domStorageEnabled: false,
    thirdPartyCookiesEnabled: false,
    cacheEnabled: false,
    javaScriptCanOpenWindowsAutomatically: false,
    supportMultipleWindows: false,
    allowContentAccess: false,
    // 仅放行宿主页面与 bundle 的本机资产读取；跨文件与 file→web 全部禁止。
    allowFileAccess: true,
    allowFileAccessFromFileURLs: false,
    allowUniversalAccessFromFileURLs: false,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    blockNetworkLoads: true,
    blockNetworkImage: true,
    useShouldOverrideUrlLoading: true,
    useShouldInterceptRequest: false,
    // 保留长按选择：图示报错文本需要能被选中复制后回传给 AI。
    disableContextMenu: false,
    supportZoom: false,
    builtInZoomControls: false,
    displayZoomControls: false,
    useWideViewPort: true,
    loadWithOverviewMode: false,
    geolocationEnabled: false,
    mediaPlaybackRequiresUserGesture: true,
    transparentBackground: true,
    regexToCancelSubFramesLoading: r'(?i)^(https?|data|blob|content|ws|wss):',
  );

  static String _describe(Object error) {
    if (error is WebResourceError) {
      return '${error.type}: ${error.description}';
    }
    return error.toString();
  }

  static String _hexColor(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// 失败态的插画：沿用错误色 glyph，不引入新的视觉资源。
class _MermaidErrorIllustration implements Illustration {
  const _MermaidErrorIllustration();

  @override
  Glyph get glyph => AppGlyphs.error;

  @override
  bool get isError => true;
}

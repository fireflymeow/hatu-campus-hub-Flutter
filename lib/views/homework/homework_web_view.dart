import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_web_session.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

export 'package:hatucampushub/data/chaoxing/chaoxing_web_session.dart'
    show chaoxingTrustedHttpHostSuffixes;
export 'package:hatucampushub/data/ityxb/ityxb_web_session.dart'
    show ityxbTrustedHttpHostSuffixes;

final _schemeMatcher = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):');
final _httpControlChars = RegExp(r'[\x00-\x20\x7f]');

const _silentExternalSchemes = <String>{
  'chaoxing',
  'weixin',
  'wechat',
  'alipays',
  'alipay',
  'intent',
  'tel',
  'mailto',
  'sms',
  'mqq',
  'mqqapi',
  'wtloginmqq',
  'tim',
  'dingtalk',
  'baiduboxapp',
  'tbopen',
  'market',
  'itms-apps',
};

/// 仅放行安全内置占位地址，严禁放行 `javascript:` 等脚本伪协议顶层导航。
bool isSilentAllowedHomeworkUrl(String? raw) {
  final lower = (raw?.trim() ?? '').toLowerCase();
  return lower == 'about:blank';
}

bool matchesHomeworkHostSuffix(String host, Iterable<String> allowedSuffixes) {
  final normalizedHost = host.trim().toLowerCase();
  if (normalizedHost.isEmpty) return false;
  for (final rawAllowed in allowedSuffixes) {
    var allowed = rawAllowed.trim().toLowerCase();
    if (allowed.startsWith('*.')) {
      allowed = allowed.substring(2);
    } else if (allowed.startsWith('.')) {
      allowed = allowed.substring(1);
    }
    if (allowed.isEmpty) continue;
    if (normalizedHost == allowed || normalizedHost.endsWith('.$allowed')) {
      return true;
    }
  }
  return false;
}

/// 解析当前页面生效的 HTTPS 域名白名单：
/// - 若调用方显式传入 `explicitAllowedHttpsHosts`，则严格按其限制；
/// - 登录流（含 `prepare` / `waitForLogin` / `capture`）默认放行跨站高校 SSO；
/// - 内置平台任务详情页在未显式传参时自动锁定到对应平台受信任域名后缀。
Set<String>? resolveEffectiveHomeworkHttpsHosts({
  required Uri initialUri,
  required Set<String>? explicitAllowedHttpsHosts,
  required bool isLoginFlow,
}) {
  if (explicitAllowedHttpsHosts != null) {
    return explicitAllowedHttpsHosts;
  }
  if (isLoginFlow) return null;
  final host = initialUri.host.toLowerCase();
  if (matchesHomeworkHostSuffix(host, chaoxingTrustedHttpHostSuffixes)) {
    return chaoxingTrustedHttpHostSuffixes;
  }
  if (matchesHomeworkHostSuffix(host, ityxbTrustedHttpHostSuffixes)) {
    return ityxbTrustedHttpHostSuffixes;
  }
  return null;
}

/// 按 HTTPS 与可选域名后缀白名单校验 HomeworkWebView 导航地址。
Uri? allowedHomeworkHttpsUrl(String? raw, {Set<String>? allowedHttpsHosts}) {
  final uri = httpsWebLoginUrl(raw);
  if (uri == null) return null;
  if (allowedHttpsHosts == null) return uri;
  return matchesHomeworkHostSuffix(uri.host, allowedHttpsHosts) ? uri : null;
}

enum _WebFeedback { blocked, certificate, loadFailed, loginMissing }

class HomeworkWebView extends StatefulWidget {
  const HomeworkWebView({
    super.key,
    required this.title,
    required this.uri,
    required this.userAgent,
    this.loginHint,
    this.prepare,
    this.waitForLogin,
    this.onPageReady,
    this.capture,
    this.allowAttachments = false,
    this.allowedHttpHostSuffixes = const {},
    this.allowedHttpsHosts,
  });

  final String title;
  final Uri uri;
  final String userAgent;
  final String? loginHint;
  final Future<void> Function()? prepare;
  final Future<String> Function(Uri? Function())? waitForLogin;
  final VoidCallback? onPageReady;
  final Future<String?> Function()? capture;
  final bool allowAttachments;
  final Set<String> allowedHttpHostSuffixes;
  final Set<String>? allowedHttpsHosts;

  @override
  State<HomeworkWebView> createState() => _HomeworkWebViewState();
}

class _HomeworkWebViewState extends State<HomeworkWebView> {
  InAppWebViewController? _controller;
  final _openInBrowserUrl = ValueNotifier<String?>(null);
  Uri? _address;
  _WebFeedback? _feedback;
  bool _ready = false;
  bool _bootstrapStarted = false;
  bool _preparing = true;
  bool _capturing = false;
  bool _polling = false;
  bool _closing = false;
  bool _goingBack = false;
  bool _failed = false;
  late final Widget _browser = _buildBrowser();

  bool get _hasTrustedHttpHosts => widget.allowedHttpHostSuffixes.isNotEmpty;
  bool get _isLoginFlow =>
      widget.prepare != null ||
      widget.waitForLogin != null ||
      widget.capture != null;
  Set<String>? get _effectiveAllowedHttpsHosts =>
      resolveEffectiveHomeworkHttpsHosts(
        initialUri: widget.uri,
        explicitAllowedHttpsHosts: widget.allowedHttpsHosts,
        isLoginFlow: _isLoginFlow,
      );

  @override
  void initState() {
    super.initState();
    _openInBrowserUrl.value = widget.uri.toString();
    final hint = widget.loginHint?.trim();
    if (hint != null && hint.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _closing) return;
        showAppToast(context, hint, level: BannerLevel.info);
      });
    }
  }

  Uri? _trustedHttpUrl(String? raw) {
    if (!_hasTrustedHttpHosts) return null;
    if (raw == null || _httpControlChars.hasMatch(raw.trim())) {
      return null;
    }
    final text = raw.trim();
    if (!text.toLowerCase().startsWith('http://') ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(raw)) {
      return null;
    }
    final suffix = text.indexOf(RegExp(r'[?#]'));
    final limit = suffix < 0 ? text.length : suffix;
    final normalized =
        text.substring(0, limit).replaceAll(r'\', '/') + text.substring(limit);
    try {
      final uri = Uri.parse(normalized);
      if (!uri.hasAuthority ||
          uri.host.isEmpty ||
          uri.port > 65535 ||
          uri.userInfo.isNotEmpty) {
        return null;
      }
      final host = uri.host.toLowerCase();
      if (!matchesHomeworkHostSuffix(host, widget.allowedHttpHostSuffixes)) {
        return null;
      }
      final httpsHosts = _effectiveAllowedHttpsHosts;
      if (httpsHosts != null && !matchesHomeworkHostSuffix(host, httpsHosts)) {
        return null;
      }
      return uri;
    } on FormatException {
      return null;
    }
  }

  Uri? _allowedHttpsUrl(String? raw) => allowedHomeworkHttpsUrl(
    raw,
    allowedHttpsHosts: _effectiveAllowedHttpsHosts,
  );

  bool _isSilentAllowedUrl(String? raw) => isSilentAllowedHomeworkUrl(raw);

  bool _isSilentCancelledExternalScheme(String? raw) {
    final text = raw?.trim() ?? '';
    final match = _schemeMatcher.firstMatch(text);
    if (match == null) return false;
    return _silentExternalSchemes.contains(match.group(1)!.toLowerCase());
  }

  bool _isIgnorableLoadError(WebResourceError error) {
    if (error.type == WebResourceErrorType.CANCELLED ||
        error.type ==
            WebResourceErrorType.FRAME_LOAD_INTERRUPTED_BY_POLICY_CHANGE) {
      return true;
    }
    final description = error.description.toUpperCase();
    return description.contains('ERR_ABORTED') ||
        description.contains('ERR_CACHE_MISS') ||
        description.contains('NSURLERRORCANCELLED');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(_prepare());
    }
  }

  Future<void> _prepare() async {
    try {
      if (_allowedHttpsUrl(widget.uri.toString()) == null) {
        await prepareWebView(context);
        if (!mounted || _closing) return;
        _reject(_WebFeedback.blocked);
        return;
      }
      final customPrepare = widget.prepare;
      await Future.wait<void>([
        prepareWebView(context),
        if (customPrepare != null) customPrepare(),
      ]);
      if (!mounted || _closing) return;
      setState(() => _ready = true);
      unawaited(_waitForLogin());
    } on Exception {
      _report(_WebFeedback.loadFailed);
    } finally {
      if (mounted && !_closing) setState(() => _preparing = false);
    }
  }

  Future<void> _waitForLogin() async {
    final waitForLogin = widget.waitForLogin;
    if (waitForLogin == null || _polling || _closing) return;
    _polling = true;
    try {
      final cookie = await waitForLogin(() => _address);
      if (mounted && !_closing) _close(cookie);
    } on Exception {
      _report(_WebFeedback.loadFailed);
    } finally {
      _polling = false;
    }
  }

  Future<void> _capture() async {
    if (_capturing || _closing || _failed) return;
    setState(() => _capturing = true);
    try {
      final cookie = await widget.capture!();
      if (!mounted || _closing) return;
      if (cookie == null) {
        _report(_WebFeedback.loginMissing);
      } else {
        _close(cookie);
      }
    } on Exception {
      _report(_WebFeedback.loadFailed);
    } finally {
      if (mounted && !_closing) setState(() => _capturing = false);
    }
  }

  void _report(_WebFeedback feedback) {
    if (mounted && !_closing) setState(() => _feedback = feedback);
  }

  void _reject(_WebFeedback feedback) {
    _failed = true;
    _address = null;
    _report(feedback);
  }

  void _stop() {
    if (_closing) return;
    _closing = true;
    if (_controller case final controller?) unawaited(_stopLoading(controller));
  }

  Future<void> _stopLoading(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Exception {
      // 页面退出时，原生视图可能已经释放。
    }
  }

  void _close([String? cookie]) {
    if (_closing) return;
    _stop();
    Navigator.of(context).pop(cookie);
  }

  @override
  void dispose() {
    _stop();
    _openInBrowserUrl.dispose();
    super.dispose();
  }

  Future<bool> _back(BuildContext context) async {
    if (_goingBack || _closing) return false;
    final controller = _controller;
    if (controller == null) return true;
    _goingBack = true;
    try {
      if (await controller.canGoBack()) {
        if (!_closing) await controller.goBack();
        return false;
      }
      return !_closing;
    } on Exception {
      _report(_WebFeedback.loadFailed);
      return false;
    } finally {
      _goingBack = false;
    }
  }

  Future<void> _reload() async {
    final controller = _controller;
    if (controller == null) {
      if (!_ready && !_preparing) {
        setState(() {
          _feedback = null;
          _failed = false;
          _preparing = true;
        });
        await _prepare();
      }
      return;
    }
    setState(() {
      _failed = false;
      _feedback = null;
    });
    try {
      if (_address == null) {
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri.uri(widget.uri)),
        );
      } else {
        await controller.reload();
      }
      unawaited(_waitForLogin());
    } on Exception {
      _reject(_WebFeedback.loadFailed);
    }
  }

  Widget _buildBrowser() => InAppWebView(
    initialUrlRequest: URLRequest(url: WebUri.uri(widget.uri)),
    initialSettings: InAppWebViewSettings(
      userAgent: widget.userAgent,
      javaScriptEnabled: true,
      javaScriptBridgeEnabled: false,
      domStorageEnabled: true,
      thirdPartyCookiesEnabled: true,
      // 作业详情页中的 <input type=file> 附件上传依赖文件与 Content URI 访问权限。
      allowFileAccess: widget.allowAttachments,
      allowContentAccess: widget.allowAttachments,
      allowFileAccessFromFileURLs: false,
      allowUniversalAccessFromFileURLs: false,
      mixedContentMode: _hasTrustedHttpHosts
          ? MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE
          : MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
      useShouldOverrideUrlLoading: true,
      useShouldInterceptRequest: false,
      useOnShowFileChooser: true,
      // 启用受信任域名 HTTP 跳转时放行 HTTP 子框架；附件页放行 content: 子资源。
      regexToCancelSubFramesLoading: _hasTrustedHttpHosts
          ? (widget.allowAttachments ? r'(?i)^file:' : r'(?i)^(file|content):')
          : (widget.allowAttachments
                ? r'(?i)^(http|file):'
                : r'(?i)^(http|file|content):'),
    ),
    onWebViewCreated: (controller) {
      if (_closing) {
        unawaited(_stopLoading(controller));
      } else {
        setState(() => _controller = controller);
      }
    },
    shouldOverrideUrlLoading: (_, action) async {
      if (_closing) return NavigationActionPolicy.CANCEL;
      final raw = action.request.url?.toString();
      if (_allowedHttpsUrl(raw) != null ||
          _isSilentAllowedUrl(raw) ||
          _trustedHttpUrl(raw) != null) {
        return NavigationActionPolicy.ALLOW;
      }
      if (_isSilentCancelledExternalScheme(raw)) {
        return NavigationActionPolicy.CANCEL;
      }
      if (action.isForMainFrame) _reject(_WebFeedback.blocked);
      return NavigationActionPolicy.CANCEL;
    },
    onLoadStart: (controller, url) async {
      if (_closing) return;
      final raw = url?.toString();
      if (_isSilentAllowedUrl(raw)) {
        return;
      }
      _address = null;
      _failed = false;
      if (_allowedHttpsUrl(raw) == null && _trustedHttpUrl(raw) == null) {
        if (_isSilentCancelledExternalScheme(raw)) {
          await _stopLoading(controller);
          return;
        }
        _reject(_WebFeedback.blocked);
        await _stopLoading(controller);
      } else if (_feedback != null) {
        setState(() => _feedback = null);
      }
    },
    onLoadStop: (_, url) {
      if (!_closing && !_failed) {
        final raw = url?.toString();
        _openInBrowserUrl.value = raw;
        _address =
            _allowedHttpsUrl(raw) ??
            _trustedHttpUrl(raw)?.replace(scheme: 'https');
        if (_address != null) widget.onPageReady?.call();
      }
    },
    onUpdateVisitedHistory: (_, url, _) {
      // 非 HTTPS 或非白名单地址不写回，否则 _address 变 null 后 pushState 再也追不上。
      final raw = url?.toString();
      final next = _allowedHttpsUrl(raw);
      if (!_closing && !_failed && _address != null && next != null) {
        _openInBrowserUrl.value = raw;
        final changed = _address != next;
        _address = next;
        if (changed) widget.onPageReady?.call();
      }
    },
    onReceivedError: (_, request, error) {
      if (_closing || request.isForMainFrame != true) return;
      if (_isIgnorableLoadError(error)) return;
      if (!_failed) {
        _reject(_WebFeedback.loadFailed);
      }
    },
    onReceivedServerTrustAuthRequest: (controller, _) async {
      if (!_closing) _reject(_WebFeedback.certificate);
      unawaited(_stopLoading(controller));
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    },
    onShowFileChooser: (_, request) async {
      // 只将传智任务网页的文件输入交给 Android 默认选择器。
      final allow =
          !_closing &&
          !_failed &&
          widget.allowAttachments &&
          _address?.host == ItyxbRepository.host &&
          _address?.port == 443 &&
          request.isCaptureEnabled != true;
      return ShowFileChooserResponse(handledByClient: !allow);
    },
  );

  String? _status(AppLocalizations l10n) => switch (_feedback) {
    _WebFeedback.blocked => l10n.loginErrorBlockedRedirect,
    _WebFeedback.certificate => l10n.loginErrorCertificate,
    _WebFeedback.loadFailed => l10n.loginErrorLoadFailed,
    _WebFeedback.loginMissing => l10n.loginErrorNotLoggedIn,
    null => null,
  };

  Widget _buildErrorOverlay(BuildContext context, String message) {
    final colorScheme = context.colorScheme;
    return ColoredBox(
      color: colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Semantics(
            liveRegion: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 14,
              children: [
                GlyphIcon(AppGlyphs.error, size: 32, color: colorScheme.error),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.body
                      .of(context)
                      .copyWith(color: colorScheme.onSurface),
                ),
                FilledButton(
                  onPressed: _reload,
                  child: Text(context.l10n.homeworkWebReload),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final status = _status(l10n);
    final showOverlay = status != null && (_failed || (!_ready && !_preparing));
    final canCapture = _ready && !_capturing && !_failed;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopGuard(
      onPop: _back,
      onPopSuccess: _stop,
      child: PageScaffold(
        title: widget.title,
        floatingBar: false,
        primaryAction: IconButtonData(
          glyph: Glyphs.close,
          tooltip: l10n.uiClose,
          onPressed: _close,
        ),
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: l10n.loginReload,
            onPressed: _controller != null || (!_ready && !_preparing)
                ? _reload
                : null,
          ),
        ],
        actions: [
          WebViewOpenInBrowserButton(
            currentUrl: _openInBrowserUrl,
            readUrl: () async => (await _controller?.getUrl())?.toString(),
          ),
        ],
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_ready)
                        _browser
                      else if (_preparing)
                        const Center(child: ActivityIndicator())
                      else
                        const SizedBox.shrink(),
                      if (showOverlay) _buildErrorOverlay(context, status),
                    ],
                  ),
                ),
                if (status != null && !showOverlay)
                  Padding(
                    padding: context.listInsets.page(
                      top: infoSectionContentGap,
                      bottom: infoSectionContentGap,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: context.colorScheme.error),
                      ),
                    ),
                  ),
                if (widget.capture != null && !keyboard)
                  Padding(
                    padding: context.listInsets.page(
                      top: status == null || showOverlay
                          ? infoSectionContentGap
                          : 0,
                      bottom: infoSectionContentGap,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton(
                        key: ValueKey(canCapture),
                        onPressed: canCapture ? _capture : null,
                        child: Text(l10n.homeworkLoginComplete),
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
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/library/library_databases.dart';
import 'package:hatucampushub/data/library/library_providers.dart';
import 'package:hatucampushub/data/library/library_web_policy.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:hatucampushub/views/library/library_databases_view.dart';
import 'package:prism_ui/prism_ui.dart';

enum _DatabaseWebFeedback {
  unavailable,
  openLinkFailed,
  blockedNavigation,
  certificate,
  loadFailed,
  httpFailed,
}

class DatabaseWebView extends ConsumerStatefulWidget {
  const DatabaseWebView({super.key, required this.database});

  final LibraryDatabase database;

  @override
  ConsumerState<DatabaseWebView> createState() => _DatabaseWebViewState();
}

class _DatabaseWebViewState extends ConsumerState<DatabaseWebView> {
  InAppWebViewController? _webView;
  final _openInBrowserUrl = ValueNotifier<String?>(null);
  late final Widget _browser = _buildWebView();
  var _ready = false;
  var _bootstrapStarted = false;
  var _browserAvailable = false;
  var _loading = true;
  var _closed = false;
  _DatabaseWebFeedback? _error;

  String get _initialUrl => widget.database.url ?? '';
  late final Set<String> _allowedHostSuffixes =
      widget.database.effectiveAllowedHostSuffixes;

  @override
  void initState() {
    super.initState();
    // 禁止输出调试日志，防止含机构账号 query 的地址进入日志。
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    _openInBrowserUrl.value = sanitizeDatabaseExternalUrl(_initialUrl);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bootstrapStarted && _initialUrl.isNotEmpty) {
      _bootstrapStarted = true;
      unawaited(_prepareBrowser());
    }
  }

  Future<void> _prepareBrowser() async {
    try {
      await prepareWebView(context);
      if (_closed || !mounted) return;
      setState(() {
        _browserAvailable = true;
        _ready = true;
      });
    } on Object {
      if (_closed) return;
      setState(() {
        _browserAvailable = false;
        _ready = true;
        _loading = false;
        _error = _DatabaseWebFeedback.unavailable;
      });
    }
  }

  @override
  void dispose() {
    _closed = true;
    final webView = _webView;
    _webView = null;
    if (webView != null) {
      unawaited(_stopQuietly(webView));
    }
    _openInBrowserUrl.dispose();
    super.dispose();
  }

  Future<void> _stopQuietly(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Object {
      // 底层视图可能已销毁。
    }
  }

  Future<void> _handleBack() async {
    final controller = _webView;
    if (controller != null) {
      var canGoBack = false;
      try {
        canGoBack = await controller.canGoBack();
      } on Object {
        canGoBack = false;
      }
      if (canGoBack) {
        try {
          await controller.goBack();
          return;
        } on Object {
          // 网页后退失败时直接退出页面，避免困住用户。
        }
      }
    }
    _closePage();
  }

  void _closePage() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _reloadInitial() async {
    final controller = _webView;
    if (controller == null || _initialUrl.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri(_initialUrl), method: 'GET'),
      );
    } on Object {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _error = _DatabaseWebFeedback.loadFailed;
        });
      }
    }
  }

  InAppWebViewSettings _settings() => InAppWebViewSettings(
    javaScriptEnabled: true,
    javaScriptBridgeEnabled: false,
    domStorageEnabled: true,
    thirdPartyCookiesEnabled: false,
    javaScriptCanOpenWindowsAutomatically: false,
    supportMultipleWindows: false,
    allowFileAccess: false,
    allowContentAccess: false,
    allowFileAccessFromFileURLs: false,
    allowUniversalAccessFromFileURLs: false,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
    useShouldOverrideUrlLoading: true,
    useShouldInterceptRequest: false,
    regexToCancelSubFramesLoading: r'(?i)^(http|file|content):',
    transparentBackground: false,
    disableDefaultErrorPage: false,
    hardwareAcceleration: true,
  );

  Widget _buildWebView() => InAppWebView(
    initialUrlRequest: URLRequest(url: WebUri(_initialUrl), method: 'GET'),
    initialSettings: _settings(),
    onWebViewCreated: (controller) {
      _webView = controller;
      if (_closed) {
        unawaited(_stopQuietly(controller));
      } else if (mounted) {
        setState(() {});
      }
    },
    shouldOverrideUrlLoading: (_, action) async {
      if (_closed) return NavigationActionPolicy.CANCEL;
      final target = action.request.url?.toString() ?? '';
      switch (libraryNavigation(
        target,
        mainFrame: action.isForMainFrame,
        database: true,
        allowedDatabaseHostSuffixes: _allowedHostSuffixes,
      )) {
        case LibraryNavigation.load:
          if (action.isForMainFrame && mounted) {
            setState(() => _error = null);
          }
          return NavigationActionPolicy.ALLOW;
        case LibraryNavigation.openExternally:
          final externalUrl = sanitizeDatabaseExternalUrl(target);
          final opened =
              externalUrl != null &&
              await ref.read(libraryExternalUrlOpenerProvider)(externalUrl);
          if (!opened && !_closed && mounted) {
            setState(() => _error = _DatabaseWebFeedback.openLinkFailed);
          }
          return NavigationActionPolicy.CANCEL;
        case LibraryNavigation.block:
          if (action.isForMainFrame && !_closed && mounted) {
            setState(() => _error = _DatabaseWebFeedback.blockedNavigation);
          }
          return NavigationActionPolicy.CANCEL;
      }
    },
    onLoadStart: (controller, url) async {
      if (_closed) return;
      final target = url?.toString() ?? '';
      if (target.isEmpty || (target == 'about:blank' && _error != null)) {
        return;
      }
      if (libraryNavigation(
            target,
            mainFrame: true,
            database: true,
            allowedDatabaseHostSuffixes: _allowedHostSuffixes,
          ) !=
          LibraryNavigation.load) {
        if (mounted) {
          setState(() {
            _loading = false;
            _error = _DatabaseWebFeedback.blockedNavigation;
          });
        }
        await _stopQuietly(controller);
        return;
      }
      if (mounted) {
        setState(() {
          _loading = true;
          _error = null;
          _openInBrowserUrl.value = sanitizeDatabaseExternalUrl(target);
        });
      }
    },
    onLoadStop: (_, url) {
      if (_closed) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _openInBrowserUrl.value = sanitizeDatabaseExternalUrl(
            url?.toString(),
          );
        });
      }
    },
    onUpdateVisitedHistory: (_, url, _) {
      if (_closed || !mounted) return;
      _openInBrowserUrl.value = sanitizeDatabaseExternalUrl(url?.toString());
    },
    onReceivedError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _DatabaseWebFeedback.loadFailed;
        });
      }
    },
    onReceivedHttpError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _DatabaseWebFeedback.httpFailed;
        });
      }
    },
    onReceivedServerTrustAuthRequest: (controller, _) async {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _error = _DatabaseWebFeedback.certificate;
        });
      }
      await _stopQuietly(controller);
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    },
  );

  String _errorMessage(
    AppLocalizations l10n,
    _DatabaseWebFeedback error,
  ) => switch (error) {
    _DatabaseWebFeedback.unavailable => l10n.libraryWebUnavailable,
    _DatabaseWebFeedback.openLinkFailed => l10n.libraryDatabaseOpenLinkFailed,
    _DatabaseWebFeedback.blockedNavigation =>
      l10n.libraryDatabaseErrorBlockedNavigation,
    _DatabaseWebFeedback.certificate => l10n.libraryDatabaseErrorCertificate,
    _DatabaseWebFeedback.loadFailed => l10n.libraryDatabaseErrorLoadFailed,
    _DatabaseWebFeedback.httpFailed => l10n.libraryDatabaseErrorHttpFailed,
  };

  @override
  Widget build(BuildContext context) {
    if (_initialUrl.isEmpty) {
      return LibraryDatabaseGuideView(title: widget.database.name);
    }
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBack());
        }
      },
      child: PageScaffold(
        title: widget.database.name,
        floatingBar: false,
        isLoading: _loading && _ready && _browserAvailable,
        backAction: () => unawaited(_handleBack()),
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: l10n.loginReload,
            onPressed: _webView == null
                ? null
                : () => unawaited(_reloadInitial()),
          ),
          IconButtonData(
            glyph: Glyphs.close,
            tooltip: l10n.libraryWebClose,
            onPressed: _closePage,
          ),
        ],
        actions: [
          WebViewOpenInBrowserButton(
            currentUrl: _openInBrowserUrl,
            readUrl: () async => sanitizeDatabaseExternalUrl(
              (await _webView?.getUrl())?.toString(),
            ),
          ),
        ],
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(top: context.contentTopPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: !_ready
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 12,
                            children: [
                              const ActivityIndicator(),
                              Text(
                                l10n.libraryDatabaseLoading,
                                style: AppTextStyle.subheadline
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        )
                      : _browserAvailable
                      ? _browser
                      : const SizedBox.shrink(),
                ),
                if (_error case final error?)
                  Padding(
                    padding: context.listInsets.page(
                      top: 10,
                      bottom: 12 + context.bottomInset,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Card(
                        radius: AppCorner.lg,
                        inert: true,
                        padding: figureCardPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 10,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 10,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: GlyphIcon(
                                    AppGlyphs.error,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    _errorMessage(l10n, error),
                                    style: AppTextStyle.subheadline
                                        .of(context)
                                        .copyWith(color: colorScheme.error),
                                  ),
                                ),
                              ],
                            ),
                            if (_webView != null)
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: FilledButton(
                                  onPressed: () => unawaited(_reloadInitial()),
                                  child: Text(l10n.libraryDatabaseReload),
                                ),
                              ),
                          ],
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
}

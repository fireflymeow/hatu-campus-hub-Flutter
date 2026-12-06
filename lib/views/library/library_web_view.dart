import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/library/library_autofill.dart';
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/data/library/library_credential_store.dart';
import 'package:hatucampushub/data/library/library_credentials_controller.dart';
import 'package:hatucampushub/data/library/library_providers.dart';
import 'package:hatucampushub/data/library/library_web_policy.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/security_localizations.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

enum _LibraryWebError { unavailable, certificate, loadFailed, httpFailed }

enum _LibraryWebMessageTone { info, success, warning, error }

class _LibraryWebMessage {
  const _LibraryWebMessage(this.tone, this.text);

  final _LibraryWebMessageTone tone;
  final String Function(AppLocalizations l10n) text;
}

enum _AutofillModalPage { fill, defaultHelp, privacy }

const _blankPage = 'about:blank';

class LibraryWebView extends ConsumerStatefulWidget {
  const LibraryWebView({super.key, this.initialAutofillVersion = 0});

  final int initialAutofillVersion;

  @override
  ConsumerState<LibraryWebView> createState() => _LibraryWebViewState();
}

class _LibraryWebViewState extends ConsumerState<LibraryWebView> {
  late LibraryBrowserOriginCleaner _cleaner;
  late LibraryCredentialsController _credentials;
  final _dialogSignals = ValueNotifier<int>(0);

  InAppWebViewController? _webView;
  final _openInBrowserUrl = ValueNotifier<String?>(null);
  late final Widget _browser = _buildWebView();
  ModalRoute<dynamic>? _dialogRoute;
  String? _ownerAccount;
  String? _currentUrl;
  var _autofillRequestVersion = 0;
  var _ready = false;
  var _bootstrapStarted = false;
  var _browserAvailable = false;
  var _loading = true;
  var _failedLoad = false;
  var _securePage = false;
  var _canAutofill = false;
  var _closed = false;
  var _dialogOpen = false;
  var _openingAutofill = false;
  var _submitting = false;
  _LibraryWebError? _error;
  _LibraryWebMessage? _message;
  _LibraryWebMessage? _dialogMessage;

  bool get _hasOwner => _ownerAccount != null && _ownerAccount!.isNotEmpty;

  String? _readOwner() {
    final account = ref.read(appStateProvider).value?.account.trim();
    return account != null && account.isNotEmpty ? account : null;
  }

  LibraryCredentialsController _createCredentialsController({
    required int initialVersion,
  }) {
    _ownerAccount = _readOwner();
    final store = _hasOwner
        ? LibraryCredentialStore(
            currentOwner: _readOwner,
            storage: ref.read(librarySecretStorageProvider),
            probe: ref.read(libraryKeySecurityProbeProvider),
          )
        : null;
    return LibraryCredentialsController(
      store: store,
      initialVersion: initialVersion,
    );
  }

  @override
  void initState() {
    super.initState();
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    _openInBrowserUrl.value = libraryHome;
    _cleaner = ref.read(libraryBrowserCleanerProvider);
    _autofillRequestVersion = widget.initialAutofillVersion;
    _credentials = _createCredentialsController(
      initialVersion: widget.initialAutofillVersion,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(_prepareBrowser());
    }
  }

  Future<void> _prepareBrowser() async {
    try {
      await prepareWebView(context);
      if (_closed || !mounted) return;
      _cleaner.markUsed();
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
        _error = _LibraryWebError.unavailable;
      });
    }
  }

  @override
  void dispose() {
    _closed = true;
    _credentials.clearSessionInput();
    final webView = _webView;
    _webView = null;
    if (webView != null) {
      unawaited(_stopQuietly(webView));
    }
    unawaited(_cleaner.clearLibraryOrigin());
    _openInBrowserUrl.dispose();
    _dialogSignals.dispose();
    super.dispose();
  }

  Future<void> _stopQuietly(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Object {
      // 平台视图可能已销毁。
    }
  }

  bool get _pageEligibleForFill =>
      !_closed &&
      !_loading &&
      !_failedLoad &&
      _securePage &&
      canFillLibraryPage(_currentUrl, mainFrame: true, pageLoaded: true);

  void _refreshAutofillEligibility({bool explainIfClosed = false}) {
    final next = _pageEligibleForFill;
    if (next != _canAutofill) {
      _canAutofill = next;
    }
    if (!next && _dialogOpen && !_submitting) {
      _dismissAutofillDialog(
        reason: explainIfClosed
            ? _LibraryWebMessage(
                _LibraryWebMessageTone.warning,
                (l10n) => l10n.libraryAutofillPageLeftReenter,
              )
            : null,
      );
    }
  }

  void _dismissAutofillDialog({_LibraryWebMessage? reason}) {
    _credentials.resetDialogInput();
    final route = _dialogRoute;
    _dialogRoute = null;
    _dialogOpen = false;
    _dialogMessage = null;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
    if (reason != null && !_closed && mounted) {
      setState(() => _message = reason);
    }
  }

  void _notifyDialog() {
    if (!_closed) {
      _dialogSignals.value++;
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
          // 网页后退失败时退出当前页。
        }
      }
    }
    _closePage();
  }

  void _closePage() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _reloadLibrary() async {
    final controller = _webView;
    if (controller == null) return;
    setState(() {
      _loading = true;
      _failedLoad = false;
      _securePage = false;
      _error = null;
      _message = null;
      _refreshAutofillEligibility(explainIfClosed: true);
    });
    try {
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri(libraryHome), method: 'GET'),
      );
    } on Object {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _failedLoad = true;
          _error = _LibraryWebError.loadFailed;
        });
      }
    }
  }

  void _onAccountChanged(String? nextOwner) {
    if (nextOwner == _ownerAccount) return;
    _dismissAutofillDialog();
    _credentials.clearSessionInput();
    _credentials = _createCredentialsController(
      initialVersion: _autofillRequestVersion,
    );
    unawaited(_resetBrowserSession());
    if (mounted) {
      setState(() {
        _message = null;
        _canAutofill = false;
      });
    }
  }

  /// 换号或退出时先停载、换空白页、清历史，再按源清理，旧账号的页面与 Cookie 都不留下。
  Future<void> _resetBrowserSession() async {
    final controller = _webView;
    if (controller != null) {
      try {
        await controller.stopLoading();
        await controller.loadUrl(
          urlRequest: URLRequest(url: WebUri(_blankPage), method: 'GET'),
        );
        await controller.clearHistory();
      } on Object {
        // 平台视图可能已销毁，清理仍继续执行。
      }
    }
    await _cleaner.clearLibraryOrigin();
    if (_closed || !mounted) return;
    // 宽屏下本页可能被压在目的地导航栈里：回到栈根，不在新账号下重新露出来。
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _triggerAutofill() async {
    if (_openingAutofill || _dialogOpen) return;
    _openingAutofill = true;
    try {
      final version = ++_autofillRequestVersion;
      if (!_credentials.consumeAutofill(version)) return;

      String? liveUrl;
      try {
        liveUrl = (await _webView?.getUrl())?.toString();
      } on Object {
        liveUrl = null;
      }
      liveUrl ??= _currentUrl;
      if (!_closed && liveUrl != null && liveUrl != _currentUrl) {
        _currentUrl = liveUrl;
        _openInBrowserUrl.value = liveUrl;
        if (!trustedLibraryPage(liveUrl)) {
          _securePage = false;
        }
      }
      if (!_pageEligibleForFill) {
        if (!_closed && mounted) {
          setState(() {
            _canAutofill = false;
            _message = _LibraryWebMessage(
              _LibraryWebMessageTone.warning,
              (l10n) => l10n.libraryAutofillRequireLoginPage,
            );
          });
        }
        return;
      }

      if (_dialogOpen || !mounted) return;
      setState(() {
        _dialogOpen = true;
        _dialogMessage = null;
        _message = null;
      });
      unawaited(_loadSavedCredentials());
    } finally {
      _openingAutofill = false;
    }

    if (!_dialogOpen || !mounted) return;
    try {
      await showFloatingDialog<void>(
        context: context,
        dismissible: false,
        child: Builder(
          builder: (dialogContext) {
            _dialogRoute = ModalRoute.of(dialogContext);
            return _LibraryAutofillDialog(
              credentials: _credentials,
              signals: _dialogSignals,
              hasOwner: _hasOwner,
              readFeedback: () => _dialogMessage,
              onClearFeedback: () {
                if (_dialogMessage != null) {
                  _dialogMessage = null;
                  _notifyDialog();
                }
              },
              onChanged: _notifyDialog,
              onSubmit: _submitAutofill,
              onClearSaved: _clearSavedCredentials,
              onDismiss: () {
                if (!_credentials.busy) {
                  Navigator.of(dialogContext).pop();
                }
              },
            );
          },
        ),
      );
    } finally {
      _dialogRoute = null;
      _dialogOpen = false;
      _dialogMessage = null;
      _credentials.resetDialogInput();
      if (!_closed && mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _loadSavedCredentials() async {
    await _credentials.loadSaved();
    if (!_closed &&
        mounted &&
        _dialogOpen &&
        !_submitting &&
        !_pageEligibleForFill) {
      _dismissAutofillDialog(
        reason: _LibraryWebMessage(
          _LibraryWebMessageTone.warning,
          (l10n) => l10n.libraryAutofillPageLeftReenter,
        ),
      );
      return;
    }
    _notifyDialog();
  }

  Future<void> _clearSavedCredentials() async {
    try {
      await _credentials.clearSaved();
      _dialogMessage = _LibraryWebMessage(
        _LibraryWebMessageTone.info,
        (l10n) => l10n.libraryAutofillClearSavedDone,
      );
      _notifyDialog();
    } on Object {
      _dialogMessage = _LibraryWebMessage(
        _LibraryWebMessageTone.error,
        (l10n) => l10n.libraryAutofillClearSavedFailed,
      );
      _notifyDialog();
    }
  }

  Future<void> _submitAutofill() async {
    if (_submitting) return;
    if (!_pageEligibleForFill) {
      _dismissAutofillDialog(
        reason: _LibraryWebMessage(
          _LibraryWebMessageTone.warning,
          (l10n) => l10n.libraryAutofillPageLeftReenter,
        ),
      );
      return;
    }

    _submitting = true;
    _dialogMessage = null;
    final LibraryFillOutcome outcome;
    try {
      final fillFuture = _credentials.fill(() => _pageEligibleForFill);
      _notifyDialog();
      outcome = await fillFuture;
    } finally {
      _submitting = false;
    }
    _notifyDialog();
    if (_closed || !mounted) return;

    switch (outcome) {
      case Ready(:final user, :final secret):
        final script = libraryAutofillScript(
          url: _currentUrl,
          mainFrame: true,
          pageLoaded: _pageEligibleForFill,
          account: user,
          password: secret,
        );
        if (script == null) {
          _dismissAutofillDialog(
            reason: _LibraryWebMessage(
              _LibraryWebMessageTone.warning,
              (l10n) => l10n.libraryAutofillPageLeftNotFilled,
            ),
          );
          return;
        }
        final webView = _webView;
        if (webView == null) {
          _dismissAutofillDialog(
            reason: _LibraryWebMessage(
              _LibraryWebMessageTone.error,
              (l10n) => l10n.libraryAutofillFailed,
            ),
          );
          return;
        }
        try {
          final rawResult = await webView.evaluateJavascript(source: script);
          final status = _normalizeJsString(rawResult);
          final feedback = switch (status) {
            'filled' => _LibraryWebMessage(
              _LibraryWebMessageTone.success,
              (l10n) => l10n.libraryAutofillFilled,
            ),
            'wrong_page' => _LibraryWebMessage(
              _LibraryWebMessageTone.warning,
              (l10n) => l10n.libraryAutofillPageLeftNotFilled,
            ),
            _ => _LibraryWebMessage(
              _LibraryWebMessageTone.warning,
              (l10n) => l10n.libraryAutofillMissingFields,
            ),
          };
          _dismissAutofillDialog(reason: feedback);
        } on Object {
          _dismissAutofillDialog(
            reason: _LibraryWebMessage(
              _LibraryWebMessageTone.error,
              (l10n) => l10n.libraryAutofillFailed,
            ),
          );
        }
      case SaveFailed():
        _dialogMessage = _LibraryWebMessage(
          _LibraryWebMessageTone.error,
          (l10n) => l10n.libraryAutofillSaveFailed,
        );
        _notifyDialog();
      case PageLeftBeforeFill():
        _dismissAutofillDialog(
          reason: _LibraryWebMessage(
            _LibraryWebMessageTone.warning,
            (l10n) => l10n.libraryAutofillPageLeftNotFilled,
          ),
        );
    }
  }

  static String? _normalizeJsString(Object? value) {
    if (value is! String) return null;
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    return value;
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
    regexToCancelSubFramesLoading: librarySubFrameCancelPattern,
  );

  Widget _buildWebView() => InAppWebView(
    initialUrlRequest: URLRequest(url: WebUri(libraryHome), method: 'GET'),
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
        database: false,
      )) {
        case LibraryNavigation.load:
          if (action.isForMainFrame && mounted) {
            setState(() {
              _error = null;
              _message = null;
            });
          }
          return NavigationActionPolicy.ALLOW;
        case LibraryNavigation.openExternally:
          final opened = await ref.read(libraryExternalUrlOpenerProvider)(
            target,
          );
          if (!opened && !_closed && mounted) {
            setState(() {
              _message = _LibraryWebMessage(
                _LibraryWebMessageTone.error,
                (l10n) => l10n.libraryErrorExternalBrowser,
              );
            });
          }
          return NavigationActionPolicy.CANCEL;
        case LibraryNavigation.block:
          if (!_closed && mounted) {
            setState(() {
              _message = _LibraryWebMessage(
                _LibraryWebMessageTone.warning,
                (l10n) => l10n.libraryErrorBlockedNavigation,
              );
            });
          }
          return NavigationActionPolicy.CANCEL;
      }
    },
    onLoadStart: (controller, url) async {
      if (_closed) return;
      final target = url?.toString();
      if (target == _blankPage) {
        if (mounted) {
          setState(() {
            _loading = false;
            _failedLoad = false;
            _securePage = false;
            _error = null;
            _currentUrl = target;
            _openInBrowserUrl.value = target;
            _refreshAutofillEligibility(explainIfClosed: true);
          });
        }
        return;
      }
      if (target != null && !trustedLibraryPage(target)) {
        if (mounted) {
          setState(() {
            _loading = false;
            _failedLoad = true;
            _securePage = false;
            _currentUrl = target;
            _message = _LibraryWebMessage(
              _LibraryWebMessageTone.warning,
              (l10n) => l10n.libraryErrorBlockedNavigation,
            );
            _refreshAutofillEligibility(explainIfClosed: true);
          });
        }
        await _stopQuietly(controller);
        return;
      }
      if (mounted) {
        setState(() {
          _loading = true;
          _failedLoad = false;
          _securePage = false;
          _error = null;
          _currentUrl = target;
          _openInBrowserUrl.value = target;
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
    },
    onLoadStop: (_, url) {
      if (_closed) return;
      final target = url?.toString();
      if (mounted) {
        setState(() {
          _loading = false;
          _currentUrl = target;
          _openInBrowserUrl.value = target;
          _securePage = !_failedLoad && trustedLibraryPage(target);
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
    },
    onUpdateVisitedHistory: (controller, url, _) {
      if (_closed) return;
      final target = url?.toString();
      if (mounted) {
        setState(() {
          _currentUrl = target;
          _openInBrowserUrl.value = target;
          if (!trustedLibraryPage(target)) {
            _securePage = false;
          }
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
    },
    onReceivedError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _failedLoad = true;
          _securePage = false;
          _error = _LibraryWebError.loadFailed;
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
    },
    onReceivedHttpError: (_, request, _) {
      if (_closed || request.isForMainFrame != true) return;
      if (mounted) {
        setState(() {
          _loading = false;
          _failedLoad = true;
          _securePage = false;
          _error = _LibraryWebError.httpFailed;
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
    },
    onReceivedServerTrustAuthRequest: (controller, _) async {
      if (!_closed && mounted) {
        setState(() {
          _loading = false;
          _failedLoad = true;
          _securePage = false;
          _error = _LibraryWebError.certificate;
          _refreshAutofillEligibility(explainIfClosed: true);
        });
      }
      await _stopQuietly(controller);
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    },
  );

  String _errorMessage(AppLocalizations l10n, _LibraryWebError error) =>
      switch (error) {
        _LibraryWebError.unavailable => l10n.libraryWebUnavailable,
        _LibraryWebError.certificate => l10n.libraryErrorCertificate,
        _LibraryWebError.loadFailed => l10n.libraryErrorLoadFailed,
        _LibraryWebError.httpFailed => l10n.libraryErrorHttpFailed,
      };

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppState>>(appStateProvider, (_, next) {
      final account = next.value?.account.trim();
      _onAccountChanged(account != null && account.isNotEmpty ? account : null);
    });

    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final bannerText = _error != null
        ? _errorMessage(l10n, _error!)
        : _message?.text(l10n);
    final bannerTone = _error != null
        ? _LibraryWebMessageTone.error
        : _message?.tone;

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_handleBack());
        }
      },
      child: PageScaffold(
        title: l10n.featureEntryLibraryPersonal,
        floatingBar: false,
        isLoading: _loading && _ready && _browserAvailable,
        backAction: () => unawaited(_handleBack()),
        actions: [
          TonalButtonGroup(
            children: [
              WebViewOpenInBrowserButton(
                currentUrl: _openInBrowserUrl,
                readUrl: () async => (await _webView?.getUrl())?.toString(),
              ),
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.key,
                  tooltip: l10n.featureLibraryAutofill,
                  isSelected: _canAutofill,
                  onPressed: _canAutofill
                      ? () => unawaited(_triggerAutofill())
                      : null,
                ),
              ),
              AppBarActionButton(
                data: IconButtonData(
                  glyph: AppGlyphs.refresh,
                  tooltip: l10n.loginReload,
                  onPressed: _webView == null
                      ? null
                      : () => unawaited(_reloadLibrary()),
                ),
              ),
              AppBarActionButton(
                data: IconButtonData(
                  glyph: Glyphs.close,
                  tooltip: l10n.libraryWebClose,
                  onPressed: _closePage,
                ),
              ),
            ],
          ),
        ],
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(top: context.contentTopPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!_ready)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 12,
                            children: [
                              const ActivityIndicator(),
                              Text(
                                l10n.libraryLoading,
                                style: AppTextStyle.subheadline
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        )
                      else if (_browserAvailable)
                        _browser
                      else
                        const SizedBox.shrink(),
                    ],
                  ),
                ),
                if (bannerText != null && bannerTone != null)
                  Padding(
                    padding: context.listInsets.page(
                      top: 10,
                      bottom: 12 + context.bottomInset,
                    ),
                    child: _LibraryBannerCard(
                      text: bannerText,
                      tone: bannerTone,
                      showReload: _error != null && _webView != null,
                      onReload: () => unawaited(_reloadLibrary()),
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

class _LibraryBannerCard extends StatelessWidget {
  const _LibraryBannerCard({
    required this.text,
    required this.tone,
    required this.showReload,
    required this.onReload,
  });

  final String text;
  final _LibraryWebMessageTone tone;
  final bool showReload;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (toneColor, glyph) = switch (tone) {
      _LibraryWebMessageTone.info => (
        colorScheme.onSurfaceVariant,
        AppGlyphs.info,
      ),
      _LibraryWebMessageTone.success => (
        colorScheme.success,
        AppGlyphs.checkCircle,
      ),
      _LibraryWebMessageTone.warning => (
        colorScheme.warning,
        AppGlyphs.warning,
      ),
      _LibraryWebMessageTone.error => (colorScheme.error, AppGlyphs.error),
    };

    return Semantics(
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
                  child: GlyphIcon(glyph, size: 18, color: toneColor),
                ),
                Expanded(
                  child: Text(
                    text,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: toneColor),
                  ),
                ),
              ],
            ),
            if (showReload)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton(
                  onPressed: onReload,
                  child: Text(l10n.libraryReload),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LibraryAutofillDialog extends StatefulWidget {
  const _LibraryAutofillDialog({
    required this.credentials,
    required this.signals,
    required this.hasOwner,
    required this.readFeedback,
    required this.onClearFeedback,
    required this.onChanged,
    required this.onSubmit,
    required this.onClearSaved,
    required this.onDismiss,
  });

  final LibraryCredentialsController credentials;
  final Listenable signals;
  final bool hasOwner;
  final _LibraryWebMessage? Function() readFeedback;
  final VoidCallback onClearFeedback;
  final VoidCallback onChanged;
  final Future<void> Function() onSubmit;
  final Future<void> Function() onClearSaved;
  final VoidCallback onDismiss;

  @override
  State<_LibraryAutofillDialog> createState() => _LibraryAutofillDialogState();
}

class _LibraryAutofillDialogState extends State<_LibraryAutofillDialog> {
  final _accountController = TextEditingController();
  final _passwordController = TextEditingController();
  var _page = _AutofillModalPage.fill;
  var _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _syncControllersFromModel();
    widget.signals.addListener(_onModelUpdated);
  }

  @override
  void dispose() {
    widget.signals.removeListener(_onModelUpdated);
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _syncControllersFromModel() {
    final account = widget.credentials.account;
    final password = widget.credentials.password;
    if (_accountController.text != account) {
      _accountController.value = TextEditingValue(
        text: account,
        selection: TextSelection.collapsed(offset: account.length),
      );
    }
    if (_passwordController.text != password) {
      _passwordController.value = TextEditingValue(
        text: password,
        selection: TextSelection.collapsed(offset: password.length),
      );
    }
  }

  void _onModelUpdated() {
    if (!mounted) return;
    _syncControllersFromModel();
    setState(() {});
  }

  String _protectionText(AppLocalizations l10n) {
    final level = widget.credentials.protection;
    if (level == null) {
      return l10n.libraryAutofillProtectionChecking;
    }
    if (!widget.hasOwner) {
      return l10n.libraryAutofillProtectionGuest;
    }
    if (!level.canSavePassword) {
      return level == KeySecurityLevel.software
          ? l10n.corePasswordProtectionSoftware
          : l10n.libraryAutofillProtectionUnavailable;
    }
    return l10n.passwordProtectionLabel(level);
  }

  void _handleBackOrDismiss() {
    if (widget.credentials.busy) return;
    if (_page == _AutofillModalPage.defaultHelp ||
        _page == _AutofillModalPage.privacy) {
      setState(() => _page = _AutofillModalPage.fill);
      return;
    }
    widget.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final busy = widget.credentials.busy;
    final protectionText = _protectionText(l10n);
    final canFill =
        !busy &&
        widget.credentials.account.trim().isNotEmpty &&
        widget.credentials.password.isNotEmpty;

    final title = switch (_page) {
      _AutofillModalPage.fill => l10n.libraryAutofillDialogTitle,
      _AutofillModalPage.defaultHelp => l10n.libraryDefaultLoginTitle,
      _AutofillModalPage.privacy => l10n.libraryPasswordProtectionTitle,
    };

    final actions = switch (_page) {
      _AutofillModalPage.defaultHelp => [
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() => _page = _AutofillModalPage.fill),
          child: Text(l10n.libraryDefaultLoginBack),
        ),
      ],
      _AutofillModalPage.privacy => [
        TextButton(
          onPressed: busy
              ? null
              : () {
                  widget.credentials.rememberPassword = false;
                  widget.onChanged();
                  setState(() => _page = _AutofillModalPage.fill);
                },
          child: Text(l10n.libraryPasswordProtectionDontSave),
        ),
        TextButton(
          onPressed: !busy && widget.credentials.savingAvailable
              ? () {
                  widget.credentials.rememberPassword = true;
                  widget.onChanged();
                  setState(() => _page = _AutofillModalPage.fill);
                }
              : null,
          child: Text(l10n.libraryPasswordProtectionConfirm),
        ),
      ],
      _AutofillModalPage.fill => [
        TextButton(
          onPressed: busy ? null : widget.onDismiss,
          child: Text(l10n.uiCancel),
        ),
        TextButton(
          onPressed: canFill ? () => unawaited(widget.onSubmit()) : null,
          child: Text(l10n.libraryAutofillSubmit),
        ),
      ],
    };

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackOrDismiss();
        }
      },
      child: AlertDialog(
        title: title,
        hasFields: _page == _AutofillModalPage.fill,
        actions: actions,
        child: switch (_page) {
          _AutofillModalPage.defaultHelp => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                l10n.libraryDefaultLoginCredentials,
                style: AppTextStyle.body
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              Text(
                l10n.libraryDefaultLoginNote,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          _AutofillModalPage.privacy => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                protectionText,
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              Text(
                l10n.libraryCredentialSaveBody(),
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          _AutofillModalPage.fill => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Card(
                radius: AppCorner.md,
                inert: true,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                        children: [
                          TextSpan(
                            text: l10n.libraryAutofillInlineLabel,
                            style: AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          TextSpan(text: l10n.libraryAutofillInlineBody),
                        ],
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                        children: [
                          TextSpan(
                            text: l10n.libraryDefaultPasswordInlineLabel,
                            style: AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          TextSpan(text: l10n.libraryDefaultPasswordInlineBody),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              TextField(
                controller: _accountController,
                enabled: !busy,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: l10n.libraryAutofillAccountLabel,
                ),
                onChanged: (value) {
                  widget.credentials.account = value;
                  widget.onClearFeedback();
                  setState(() {});
                },
              ),
              TextField(
                controller: _passwordController,
                enabled: !busy,
                obscureText: _obscurePassword,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: l10n.libraryAutofillPasswordLabel,
                  suffixIcon: IconButton(
                    onPressed: busy
                        ? null
                        : () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                    tooltip: _obscurePassword
                        ? l10n.uiShowPassword
                        : l10n.uiHidePassword,
                    icon: GlyphIcon(
                      _obscurePassword ? Glyphs.eye : Glyphs.eyeOff,
                    ),
                  ),
                ),
                onChanged: (value) {
                  widget.credentials.password = value;
                  widget.onClearFeedback();
                  setState(() {});
                },
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          l10n.libraryAutofillRememberTitle,
                          style: AppTextStyle.subheadline
                              .of(context)
                              .copyWith(color: colorScheme.onSurface),
                        ),
                        Text(
                          protectionText,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: widget.credentials.rememberPassword,
                    semanticLabel: l10n.libraryAutofillRememberTitle,
                    onChanged: !busy && widget.credentials.savingAvailable
                        ? (remember) {
                            widget.onClearFeedback();
                            if (remember) {
                              setState(
                                () => _page = _AutofillModalPage.privacy,
                              );
                            } else {
                              widget.credentials.rememberPassword = false;
                              setState(() {});
                            }
                          }
                        : null,
                  ),
                ],
              ),
              if (widget.readFeedback() case final feedback?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    feedback.text(l10n),
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(
                          color: switch (feedback.tone) {
                            _LibraryWebMessageTone.info =>
                              colorScheme.onSurfaceVariant,
                            _LibraryWebMessageTone.success =>
                              colorScheme.success,
                            _LibraryWebMessageTone.warning =>
                              colorScheme.warning,
                            _LibraryWebMessageTone.error => colorScheme.error,
                          },
                        ),
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  TonalButton(
                    size: TonalButtonSize.compact,
                    glyph: AppGlyphs.info,
                    label: l10n.libraryDefaultLoginTitle,
                    onPressed: busy
                        ? null
                        : () => setState(
                            () => _page = _AutofillModalPage.defaultHelp,
                          ),
                  ),
                  if (widget.credentials.hasSaved)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => unawaited(widget.onClearSaved()),
                      style: ButtonStyle.from(
                        foregroundColor: colorScheme.error,
                        backgroundColor: colorScheme.errorContainer,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: AppShape.full,
                      ),
                      child: Text(l10n.libraryAutofillClearSaved),
                    ),
                ],
              ),
            ],
          ),
        },
      ),
    );
  }
}

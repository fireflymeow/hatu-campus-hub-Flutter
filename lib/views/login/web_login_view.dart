import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/data/login/web_login_controller.dart';
import 'package:hatucampushub/data/login/web_login_ua_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

enum _LoginFeedback {
  invalidAddress,
  blockedNavigation,
  certificate,
  loadFailed,
  missingCredentials,
  preferenceFailed,
}

class WebLoginView extends StatefulWidget {
  const WebLoginView({super.key, required this.app, required this.store});

  final AppController app;
  final Future<AppStore> store;

  @override
  State<WebLoginView> createState() => _WebLoginViewState();
}

class _WebLoginViewState extends State<WebLoginView> {
  final _address = TextEditingController(text: webLoginDefaultUrl);
  final _addressDraft = TextEditingController();
  final _customAgent = TextEditingController();
  final _openInBrowserUrl = ValueNotifier<String?>(webLoginDefaultUrl);

  late final WebLoginController _login;
  late final StreamSubscription<AppState> _appChanges;
  late final Widget _browser = _buildWebView();
  WebLoginUserAgentStore? _agentStore;
  WebLoginUserAgent _preset = WebLoginUserAgent.dingTalk;
  String _custom = '';
  InAppWebViewController? _webView;
  ModalRoute<dynamic>? _pageRoute;
  ModalRoute<dynamic>? _dialog;
  _LoginFeedback? _feedback;
  var _ready = false;
  var _bootstrapStarted = false;
  var _browserAvailable = false;
  var _closed = false;
  var _changingAgent = false;
  var _editingAddress = false;
  var _importing = false;
  var _failedLoad = false;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    // The plugin's debug events include navigation URLs and console payloads.
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    _login = WebLoginController(
      readPageUrl: () async => (await _webView?.getUrl())?.toString(),
      evaluateJavascript: (source) async =>
          await _webView?.evaluateJavascript(source: source),
      stopLoading: () async => await _webView?.stopLoading(),
      importCredentials: widget.app.importFromWeb,
      setWebLoginOpen: (open) {
        if (!open && widget.app.state.webLoginOpen) {
          widget.app.setWebLoginOpen(false);
        }
      },
    );
    _login.addListener(_onSessionChanged);
    _appChanges = widget.app.changes.listen((state) {
      if (!state.webLoginOpen && !widget.app.state.webLoginOpen) {
        _closeFromApp();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pageRoute = ModalRoute.of(context);
    if (!widget.app.state.webLoginOpen) {
      _closeFromApp();
      return;
    }
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(_restoreAgent());
    }
  }

  Future<void> _readAgentPreference() async {
    try {
      final store = WebLoginUserAgentStore(await widget.store);
      final preference = await store.read();
      if (_closed) return;
      _agentStore = store;
      _preset = preference.preset;
      _custom = sanitizeWebLoginUserAgent(preference.custom);
    } on Exception {
      if (_closed) return;
      _feedback = _LoginFeedback.preferenceFailed;
    }
  }

  Future<void> _restoreAgent() async {
    final agentPreference = _readAgentPreference();
    try {
      await prepareWebView(context);
      if (_closed || !mounted) return;
      _browserAvailable = true;
    } on Exception {
      if (!_closed && mounted) {
        setState(() {
          _ready = true;
          _feedback = _LoginFeedback.loadFailed;
        });
      }
      return;
    }
    await agentPreference;
    if (_closed || !mounted) return;
    setState(() => _ready = true);
  }

  void _onSessionChanged() => setState(() {});

  void _close() {
    if (_closed) return;
    _closed = true;
    unawaited(_appChanges.cancel());
    _login.dispose();
  }

  void _closeFromApp() {
    if (_closed) return;
    _close();
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) => unawaited(_dismissPage()));
    binding.ensureVisualUpdate();
  }

  Future<void> _dismissPage() async {
    final dialog = _dialog;
    if (dialog != null && dialog.isActive) {
      dialog.navigator?.removeRoute(dialog);
      await dialog.completed;
    }
    final page = _pageRoute;
    if (page == null || !page.isActive) return;
    if (page.isCurrent) {
      page.navigator?.pop();
    } else {
      page.navigator?.removeRoute(page);
    }
  }

  @override
  void dispose() {
    _close();
    _address.dispose();
    _addressDraft.dispose();
    _customAgent.dispose();
    _openInBrowserUrl.dispose();
    super.dispose();
  }

  void _report(_LoginFeedback feedback) {
    if (!_closed) setState(() => _feedback = feedback);
  }

  void _startNavigation() {
    _failedLoad = false;
    _loading = true;
    _login.onLoadStarted();
    setState(() => _feedback = null);
  }

  Future<void> _navigate(Future<void> Function() action) async {
    _startNavigation();
    try {
      await action();
    } on Exception {
      _report(_LoginFeedback.loadFailed);
    }
  }

  Future<void> _openAddress(String text) async {
    final url = normalizeWebLoginAddress(text);
    final webView = _webView;
    if (url == null) {
      _report(_LoginFeedback.invalidAddress);
    } else if (webView != null) {
      _address.text = url.toString();
      await _navigate(
        () => webView.loadUrl(urlRequest: _request(url.toString())),
      );
    } else {
      _report(_LoginFeedback.loadFailed);
    }
  }

  void _updateAddress(WebUri? url) {
    if (url != null) {
      final next = url.toString();
      _address.text = next;
      _openInBrowserUrl.value = next;
    }
  }

  Future<void> _editAddress() async {
    if (_closed || _editingAddress) return;
    _editingAddress = true;
    try {
      _addressDraft.text = _address.text;
      String? error;
      final target = await _showDialog<String>((context) {
        final l10n = context.l10n;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void submit() {
              final url = normalizeWebLoginAddress(_addressDraft.text);
              if (url == null) {
                setDialogState(() => error = l10n.loginErrorHttpsOnly);
                return;
              }
              // 网页还没就绪时不能把地址丢掉，留在弹窗里提示重试。
              if (_webView == null) {
                setDialogState(() => error = l10n.loginErrorLoadFailed);
                return;
              }
              Navigator.of(context).pop(url.toString());
            }

            return AlertDialog(
              title: l10n.loginAddress,
              hasFields: true,
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.uiCancel),
                ),
                TextButton(onPressed: submit, child: Text(l10n.loginAddressGo)),
              ],
              child: TextField(
                controller: _addressDraft,
                decoration: InputDecoration(
                  hintText: l10n.loginAddress,
                  errorText: error,
                ),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                onChanged: (_) {
                  if (error != null) setDialogState(() => error = null);
                },
                onSubmitted: (_) => submit(),
              ),
            );
          },
        );
      });
      if (target == null || _closed) return;
      await _openAddress(target);
    } finally {
      _editingAddress = false;
    }
  }

  URLRequest _request(String url) =>
      URLRequest(url: WebUri(url), method: 'GET');

  InAppWebViewSettings _settings(String? agent) {
    final sanitizedAgent = agent == null
        ? null
        : sanitizeWebLoginUserAgent(agent);
    return InAppWebViewSettings(
      userAgent: sanitizedAgent != null && sanitizedAgent.isNotEmpty
          ? sanitizedAgent
          : null,
      javaScriptEnabled: true,
      javaScriptBridgeEnabled: false,
      domStorageEnabled: true,
      thirdPartyCookiesEnabled: true,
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
  }

  Widget _buildWebView() => InAppWebView(
    initialUrlRequest: _request(webLoginDefaultUrl),
    initialSettings: _settings(_preset.resolve(_custom)),
    onWebViewCreated: (controller) {
      _webView = controller;
      if (_closed) {
        unawaited(_stopLateWebView(controller));
      } else {
        setState(() {});
      }
    },
    shouldOverrideUrlLoading: (_, action) async {
      if (!_closed &&
          httpsWebLoginUrl(action.request.url?.toString()) != null) {
        if (action.isForMainFrame) _startNavigation();
        return NavigationActionPolicy.ALLOW;
      }
      if (action.isForMainFrame) _report(_LoginFeedback.blockedNavigation);
      return NavigationActionPolicy.CANCEL;
    },
    onLoadStart: (controller, url) async {
      if (_closed) return;
      _startNavigation();
      if (httpsWebLoginUrl(url?.toString()) == null) {
        _failedLoad = true;
        _loading = false;
        _report(_LoginFeedback.blockedNavigation);
        await _stopLateWebView(controller);
      } else {
        _updateAddress(url);
      }
    },
    onLoadStop: (_, url) {
      if (_closed || _failedLoad || httpsWebLoginUrl(url?.toString()) == null) {
        return;
      }
      _loading = false;
      _updateAddress(url);
      _login.onLoadFinished(url?.toString());
      if (mounted) setState(() {});
    },
    onUpdateVisitedHistory: (_, url, _) {
      if (_closed || _failedLoad) return;
      if (httpsWebLoginUrl(url?.toString()) != null) _updateAddress(url);
      _login.onHistoryChanged(url?.toString());
    },
    onReceivedError: (_, request, _) {
      if (_closed || request.isForMainFrame != true || _failedLoad) return;
      _failedLoad = true;
      _loading = false;
      _login.onLoadStarted();
      _report(_LoginFeedback.loadFailed);
    },
    onReceivedServerTrustAuthRequest: (_, _) async {
      if (!_closed) {
        _failedLoad = true;
        _loading = false;
        _login.onLoadStarted();
        _report(_LoginFeedback.certificate);
      }
      return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL,
      );
    },
  );

  Future<void> _stopLateWebView(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Exception {
      // The platform view may already have been destroyed.
    }
  }

  Future<T?> _showDialog<T>(WidgetBuilder builder) async {
    try {
      return await showFloatingDialog<T>(
        context: context,
        child: Builder(
          builder: (context) {
            _dialog = ModalRoute.of(context);
            return builder(context);
          },
        ),
      );
    } finally {
      _dialog = null;
    }
  }

  Future<void> _prepareImport() async {
    if (_closed || _importing) return;
    setState(() => _importing = true);
    try {
      final account = await _login.prepareImport();
      if (!mounted || _closed) return;
      if (account == null) {
        _report(_LoginFeedback.missingCredentials);
        return;
      }
      final l10n = context.l10n;
      final confirmed = await _showDialog<bool>(
        (context) => AlertDialog(
          title: l10n.loginImportTitle,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.uiCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.loginImportAction),
            ),
          ],
          child: Text(l10n.loginImportBody),
        ),
      );
      if (_closed) return;
      if (confirmed == true) {
        if (!await _login.confirmImport() && !_closed) {
          _report(_LoginFeedback.missingCredentials);
        }
      } else {
        _login.cancelImport();
      }
    } finally {
      if (!_closed) setState(() => _importing = false);
    }
  }

  String _presetLabel(AppLocalizations l10n, WebLoginUserAgent preset) =>
      switch (preset) {
        WebLoginUserAgent.system => l10n.loginUaSystemDefault,
        WebLoginUserAgent.androidChrome => l10n.loginUaAndroidChrome,
        WebLoginUserAgent.iphoneSafari => l10n.loginUaIphoneSafari,
        WebLoginUserAgent.dingTalk => l10n.loginUaDingtalk,
        WebLoginUserAgent.custom => l10n.loginUaCustom,
      };

  Future<void> _selectPreset(WebLoginUserAgent preset) async {
    final store = _agentStore;
    final controller = _webView;
    if (store == null || controller == null || _changingAgent) return;
    setState(() => _changingAgent = true);
    try {
      var custom = _custom;
      if (preset == WebLoginUserAgent.custom) {
        final input = await _editCustomAgent();
        if (_closed || input == null) return;
        custom = sanitizeWebLoginUserAgent(input);
      }
      final before = _preset.resolve(_custom);
      final after = preset.resolve(custom);
      var reload = false;
      if (before != after) {
        final system = before == null || after == null
            ? await InAppWebViewController.getDefaultUserAgent()
            : null;
        if (_closed) return;
        if ((before ?? system) != (after ?? system)) {
          // Android ignores an empty UA in setSettings, so pass its default.
          await controller.setSettings(settings: _settings(after ?? system));
          if (_closed) return;
          reload = true;
        }
      }
      // 选单跟随网页实际使用的标识；之后落盘失败只提示，不回退选单。
      setState(() {
        _preset = preset;
        _custom = custom;
      });
      if (preset == WebLoginUserAgent.custom) await store.saveCustom(custom);
      if (_closed) return;
      await store.savePreset(preset);
      if (_closed || !reload) return;
      _startNavigation();
      await controller.reload();
    } on Exception {
      _report(_LoginFeedback.preferenceFailed);
    } finally {
      if (!_closed) setState(() => _changingAgent = false);
    }
  }

  Future<String?> _editCustomAgent() {
    _customAgent.text = _custom;
    final l10n = context.l10n;
    return _showDialog<String>(
      (context) => AlertDialog(
        title: l10n.loginUaCustom,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.uiCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(
              context,
              sanitizeWebLoginUserAgent(_customAgent.text),
            ),
            child: Text(l10n.loginUaDone),
          ),
        ],
        child: TextField(
          controller: _customAgent,
          decoration: InputDecoration(hintText: l10n.loginUaCustomField),
          autocorrect: false,
          enableSuggestions: false,
        ),
      ),
    );
  }

  String _status(AppLocalizations l10n, _LoginFeedback? feedback) =>
      switch (feedback) {
        _LoginFeedback.invalidAddress => l10n.loginErrorHttpsOnly,
        _LoginFeedback.blockedNavigation => l10n.loginErrorBlockedRedirect,
        _LoginFeedback.certificate => l10n.loginErrorCertificate,
        _LoginFeedback.loadFailed => l10n.loginErrorLoadFailed,
        _LoginFeedback.missingCredentials => l10n.loginErrorMissingCredentials,
        _LoginFeedback.preferenceFailed => l10n.loginErrorUaPreference,
        null =>
          _login.hasWebSession
              ? l10n.loginHintReadyToImport
              : l10n.loginHintPending,
      };

  Widget _actionBar(AppLocalizations l10n) => TonalButtonGroup(
    children: [
      IconButton(
        key: ValueKey(('loginAddress', _webView != null && !_changingAgent)),
        tooltip: l10n.loginAddress,
        onPressed: _webView == null || _changingAgent
            ? null
            : () => unawaited(_editAddress()),
        icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.link)),
      ),
      WebViewOpenInBrowserButton(
        currentUrl: _openInBrowserUrl,
        readUrl: () async => (await _webView?.getUrl())?.toString(),
      ),
      IconButton(
        key: ValueKey(('loginReload', _webView != null && !_changingAgent)),
        tooltip: l10n.loginReload,
        onPressed: _webView == null || _changingAgent
            ? null
            : () => unawaited(_navigate(_webView!.reload)),
        icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.refresh)),
      ),
      PopupAnchor(
        targetBuilder: (open) => Semantics(
          label: l10n.loginUaDescriptionTemplate(_presetLabel(l10n, _preset)),
          child: IconButton(
            key: ValueKey(
              _webView != null && _agentStore != null && !_changingAgent,
            ),
            tooltip: l10n.loginUaTitle,
            onPressed:
                _webView != null && _agentStore != null && !_changingAgent
                ? open
                : null,
            icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.devices)),
          ),
        ),
        popupBuilder: (_) => PopupMenu(
          items: [
            for (final preset in WebLoginUserAgent.values)
              PopupMenuItem(
                label: _presetLabel(l10n, preset),
                checked: preset == _preset,
                onPressed: () => unawaited(_selectPreset(preset)),
              ),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canImport =
        !_closed && _login.hasWebSession && !_importing && !_changingAgent;
    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _close();
      },
      child: PageScaffold(
        title: l10n.loginTitle,
        floatingBar: false,
        isLoading: _loading && _ready && _browserAvailable,
        actions: [_actionBar(l10n)],
        body: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: context.contentTopPadding),
                  child: !_ready
                      ? const Center(child: ActivityIndicator())
                      : _browserAvailable
                      ? _browser
                      : const SizedBox.shrink(),
                ),
              ),
              if (!keyboardVisible)
                Padding(
                  padding: context.listInsets.page(
                    top: infoSectionContentGap,
                    bottom: context.bottomInset + infoSectionContentGap,
                  ),
                  child: Row(
                    spacing: infoSectionContentGap,
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _status(l10n, _feedback),
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(
                                  color: _feedback == null
                                      ? context.colorScheme.onSurfaceVariant
                                      : context.colorScheme.error,
                                ),
                          ),
                        ),
                      ),
                      FilledButton(
                        key: ValueKey(canImport),
                        onPressed: canImport ? _prepareImport : null,
                        child: Text(l10n.loginImportAction),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

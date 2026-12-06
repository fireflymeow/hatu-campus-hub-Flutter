import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/security_localizations.dart';
import 'package:hatucampushub/views/login/web_login_view.dart';
import 'package:prism_ui/prism_ui.dart';

class AppLoginFlow extends ConsumerStatefulWidget {
  const AppLoginFlow({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLoginFlow> createState() => _AppLoginFlowState();
}

class _AppLoginFlowState extends ConsumerState<AppLoginFlow> {
  ModalRoute<dynamic>? _loginRoute;
  ModalRoute<dynamic>? _saveRoute;
  var _loginInProgress = false;
  var _saveInProgress = false;
  var _scheduled = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      appStateProvider.select(
        (s) => (s.value?.webLoginOpen, s.value?.saveCredentialPrompt),
      ),
      (_, _) => _scheduleNavigation(),
      fireImmediately: true,
    );
  }

  void _scheduleNavigation() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _reconcileNavigation();
    });
    binding.ensureVisualUpdate();
  }

  void _reconcileNavigation() {
    final app = ref.read(appControllerProvider).value;
    if (app == null) return;
    final state = app.state;
    final save = _saveRoute;
    if (!state.saveCredentialPrompt && save != null && save.isActive) {
      save.navigator?.removeRoute(save);
    }
    if (state.webLoginOpen) {
      if (!_loginInProgress) unawaited(_openLogin(app));
    } else if (state.saveCredentialPrompt &&
        !_loginInProgress &&
        !_saveInProgress) {
      unawaited(_askToSave(app));
    }
  }

  Future<void> _openLogin(AppController app) async {
    _loginInProgress = true;
    final view = WebLoginView(
      app: app,
      store: ref.read(appStoreProvider.future),
    );
    try {
      await BaseNavigator.push<void>(
        context,
        Builder(
          builder: (context) {
            _loginRoute = ModalRoute.of(context);
            return view;
          },
        ),
      );
      await _loginRoute?.completed;
    } finally {
      _loginRoute = null;
      _loginInProgress = false;
      _scheduleNavigation();
    }
  }

  Future<void> _askToSave(AppController app) async {
    _saveInProgress = true;
    final account = app.state.account;
    final l10n = context.l10n;
    try {
      final save = await showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (context) {
            _saveRoute = ModalRoute.of(context);
            if (!app.state.saveCredentialPrompt) _scheduleNavigation();
            return AlertDialog(
              title: l10n.coreSaveCredentialsTitle,
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(l10n.coreActionDontSave),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l10n.coreActionSave),
                ),
              ],
              child: Text(l10n.schoolCredentialSaveBody()),
            );
          },
        ),
      );
      _saveRoute = null;
      if (!mounted ||
          !app.state.saveCredentialPrompt ||
          app.state.account != account) {
        return;
      }
      if (save == null) {
        app.dismissCredentialPrompt();
        return;
      }
      await app.resolveSaveCredentials(save);
      if (!mounted || app.state.account != account) return;
      final issue = app.state.issue;
      final notice = switch (issue) {
        AppIssue.passwordSaveFailed => (
          l10n.coreCredentialsNotSavedTitle,
          l10n.appCredentialsSaveFailed,
        ),
        AppIssue.storageFailed when save => (
          l10n.coreSessionProtectionNotSaved,
          l10n.loginErrorSessionSave,
        ),
        AppIssue.storageFailed => (
          l10n.coreCredentialsNotClearedTitle,
          l10n.appCredentialsClearFailed,
        ),
        _ => null,
      };
      if (notice == null) return;
      final (title, message) = notice;
      await showFloatingDialog<void>(
        context: context,
        child: Builder(
          builder: (context) => AlertDialog(
            title: title,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.coreActionGotIt),
              ),
            ],
            child: Text(message),
          ),
        ),
      );
      if (mounted && app.state.account == account && app.state.issue == issue) {
        app.dismissCredentialPrompt();
      }
    } finally {
      _saveRoute = null;
      _saveInProgress = false;
      _scheduleNavigation();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

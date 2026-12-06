import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/homework/homework_navigation.dart';
import 'package:hatucampushub/views/homework/homework_web_port.dart';
import 'package:hatucampushub/views/homework/homework_web_view.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';
import 'package:hatucampushub/views/profile_detail_view.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:hatucampushub/views/settings/account_sync_rows.dart';
import 'package:prism_ui/prism_ui.dart';

Glyph _pluginAccountGlyph(String pluginId) => switch (pluginId) {
  chaoxingPluginId => HatuGlyphs.bookOpen,
  ityxbPluginId => HatuGlyphs.graduationCap,
  _ => HatuGlyphs.clipboardCheck,
};

class AccountView extends ConsumerStatefulWidget {
  const AccountView({super.key});

  @override
  ConsumerState<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends ConsumerState<AccountView> {
  var _busySchool = false;
  var _disableFailed = false;
  final _busyPlugins = <String>{};

  HomeworkWebPort _webPort(
    String title, {
    Set<String> allowedHttpHostSuffixes = const {},
  }) =>
      InAppHomeworkWebPort((uri, userAgent, {required allowAttachments}) async {
        await BaseNavigator.push<String>(
          context,
          HomeworkWebView(
            title: title,
            uri: uri,
            userAgent: userAgent,
            allowAttachments: allowAttachments,
            allowedHttpHostSuffixes: allowedHttpHostSuffixes,
          ),
        );
      });

  Future<bool> _confirmLogout({
    required String title,
    required String body,
  }) async {
    final l10n = context.l10n;
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => AlertDialog(
          title: title,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.uiCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.coreLogoutConfirm),
            ),
          ],
          child: Text(body),
        ),
      ),
    );
    return confirmed == true;
  }

  Future<void> _disableSchoolAutoUpdate() async {
    setState(() {
      _busySchool = true;
      _disableFailed = false;
    });
    var failed = false;
    try {
      final controller = ref.read(appControllerProvider).requireValue;
      await controller.disableAutoUpdate();
      failed =
          controller.state.issue == AppIssue.storageFailed &&
          controller.state.credentialsSaved;
    } on Object {
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _busySchool = false;
      _disableFailed = failed;
    });
    if (failed) {
      showAppToast(
        context,
        context.l10n.accountDisableAutologinFailed,
        level: BannerLevel.error,
      );
    } else {
      showAppToast(
        context,
        context.l10n.accountSchoolAutoLoginDisabled,
        level: BannerLevel.info,
      );
    }
  }

  Future<void> _updateSchoolPassword(String account) async {
    final controller = ref.read(appControllerProvider).asData?.value;
    if (controller == null) return;
    final originalAccount = controller.state.account;
    final password = await showFloatingDialog<String>(
      context: context,
      child: _PasswordOnlyDialog(
        title: context.l10n.accountSchoolSavePasswordTitle,
        description: context.l10n.accountSchoolSavePasswordBodyTemplate(
          account,
        ),
      ),
    );
    if (password == null ||
        !mounted ||
        controller.state.account != originalAccount ||
        !identical(ref.read(appControllerProvider).asData?.value, controller)) {
      return;
    }
    setState(() => _busySchool = true);
    var saved = false;
    try {
      saved = await controller.saveCredentials(password);
    } on Object {
      saved = false;
    }
    if (!mounted) return;
    setState(() => _busySchool = false);
    if (saved) {
      showAppToast(
        context,
        context.l10n.accountSchoolPasswordSaved,
        level: BannerLevel.success,
      );
    } else {
      showAppToast(
        context,
        context.l10n.appCredentialsSaveFailed,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _logoutSchool() async {
    final controller = ref.read(appControllerProvider).asData?.value;
    if (controller == null) return;
    final originalAccount = controller.state.account;
    final l10n = context.l10n;
    final confirmed = await _confirmLogout(
      title: l10n.accountSchoolLogoutTitle,
      body: l10n.coreLogoutBody,
    );
    if (!confirmed ||
        !mounted ||
        controller.state.account != originalAccount ||
        !identical(ref.read(appControllerProvider).asData?.value, controller)) {
      return;
    }
    setState(() => _busySchool = true);
    var failed = false;
    try {
      await controller.logout();
      failed = controller.state.issue == AppIssue.storageFailed;
    } on Object {
      failed = true;
    }
    if (!mounted) return;
    setState(() => _busySchool = false);
    if (failed) {
      showAppToast(
        context,
        l10n.appLogoutCleanupFailed,
        level: BannerLevel.error,
      );
    } else {
      showAppToast(
        context,
        l10n.accountSchoolLogoutDone,
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _loginPlugin(HomeworkPlatformSession session) async {
    final pluginId = session.manifest.id;
    if (_busyPlugins.contains(pluginId)) return;
    setState(() => _busyPlugins.add(pluginId));
    try {
      await openHomeworkPluginLogin(
        context,
        session,
        _webPort(
          context.l10n.homeworkTaskDetails,
          allowedHttpHostSuffixes: session.manifest.trustedHttpHosts,
        ),
      );
    } finally {
      if (mounted) setState(() => _busyPlugins.remove(pluginId));
    }
  }

  Future<void> _savePluginPassword(HomeworkPlatformSession session) async {
    final manifest = session.manifest;
    final account = session.accountInfo;
    final initialUser =
        account.savedUsername ??
        (account.accountId?.replaceFirst(RegExp(r'^UID\s+'), '') ?? '');
    final creds = await showFloatingDialog<({String user, String password})>(
      context: context,
      child: _AccountPasswordDialog(
        title: context.l10n.accountPluginSavePasswordTitleTemplate(
          manifest.name,
        ),
        description:
            manifest.passwordGuide ??
            context.l10n.accountPluginSavePasswordBodyTemplate(manifest.name),
        initialUser: initialUser,
        accountHint: manifest.accountHint,
      ),
    );
    if (creds == null || !mounted) return;
    setState(() => _busyPlugins.add(manifest.id));
    var saved = false;
    try {
      saved = await session.saveCredentials(creds.user, creds.password);
    } on Object {
      saved = false;
    }
    if (!mounted) return;
    setState(() => _busyPlugins.remove(manifest.id));
    if (saved) {
      final supportsAutoRelogin = manifest.supports(
        HomeworkPluginCapability.autoRelogin,
      );
      showAppToast(
        context,
        supportsAutoRelogin
            ? context.l10n.accountPluginPasswordSavedAutoTemplate(manifest.name)
            : context.l10n.accountPluginPasswordSavedTemplate(manifest.name),
        level: BannerLevel.success,
      );
    } else {
      showAppToast(
        context,
        session.accountNoticeMessage ?? context.l10n.appCredentialsSaveFailed,
        level: BannerLevel.error,
      );
    }
  }

  Future<void> _disablePluginAutoLogin(HomeworkPlatformSession session) async {
    final manifest = session.manifest;
    setState(() => _busyPlugins.add(manifest.id));
    try {
      await session.clearSavedCredentials();
    } finally {
      if (mounted) setState(() => _busyPlugins.remove(manifest.id));
    }
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.accountPluginAutoLoginDisabledTemplate(manifest.name),
      level: BannerLevel.info,
    );
  }

  Future<void> _logoutPlugin(HomeworkPlatformSession session) async {
    final manifest = session.manifest;
    final confirmed = await _confirmLogout(
      title: context.l10n.accountPluginLogoutTitleTemplate(manifest.name),
      body: context.l10n.accountPluginLogoutBodyTemplate(manifest.name),
    );
    if (!confirmed || !mounted) return;
    setState(() => _busyPlugins.add(manifest.id));
    try {
      await session.logout();
    } finally {
      if (mounted) setState(() => _busyPlugins.remove(manifest.id));
    }
    if (!mounted) return;
    showAppToast(
      context,
      context.l10n.accountPluginLogoutDoneTemplate(manifest.name),
      level: BannerLevel.success,
    );
  }

  Future<void> _refreshPlugin(HomeworkPlatformSession session) async {
    final manifest = session.manifest;
    if (_busyPlugins.contains(manifest.id) || session.loading) return;
    setState(() => _busyPlugins.add(manifest.id));
    Object? error;
    try {
      await session.refresh();
    } on Object catch (e) {
      error = e;
    } finally {
      if (mounted) setState(() => _busyPlugins.remove(manifest.id));
    }
    if (!mounted) return;
    final failed =
        error != null ||
        session.error != null ||
        session.needLogin ||
        !session.loaded;
    showAppToast(
      context,
      failed
          ? context.l10n.accountPluginSyncUpdateFailedTemplate(manifest.name)
          : context.l10n.accountPluginSyncUpdatedTemplate(manifest.name),
      level: failed ? BannerLevel.error : BannerLevel.success,
    );
  }

  List<Widget> _buildPluginSection(
    BuildContext context,
    HomeworkPlatformSession session,
  ) {
    final l10n = context.l10n;
    final manifest = session.manifest;
    final account = session.accountInfo;
    final busy = _busyPlugins.contains(manifest.id);
    final summaryParts = account.summaryParts();
    final supportsAutoRelogin = manifest.supports(
      HomeworkPluginCapability.autoRelogin,
    );
    final supportsCredentials =
        supportsAutoRelogin ||
        manifest.supports(HomeworkPluginCapability.saveCredentials);
    final hasIdentity =
        account.loggedIn ||
        account.hasSavedCredentials ||
        (account.accountId != null && account.accountId!.trim().isNotEmpty) ||
        (account.savedUsername != null &&
            account.savedUsername!.trim().isNotEmpty);
    final canSync =
        account.loggedIn ||
        session.hasActiveSession ||
        account.hasSavedCredentials;
    final syncLines = <String>[
      if (session.loading)
        l10n.settingsSyncRunning
      else if (session.error != null)
        l10n.accountPluginSyncFailed
      else if (session.syncedAt > 0)
        schoolSyncTimeText(l10n, session.syncedAt)
      else if (canSync)
        l10n.settingsSyncNever
      else
        l10n.accountPluginSyncHint(manifest.name),
      if (!session.loading && account.courseCount > 0)
        l10n.accountPluginSyncCoursesTemplate(account.courseCount),
    ];
    final syncAction = canSync && !busy && !session.loading
        ? () => unawaited(_refreshPlugin(session))
        : null;

    return [
      ListHeader(title: l10n.accountPluginSectionTemplate(manifest.name)),
      generateGroup([
        DecorationListItem(
          leading: GlyphIcon(_pluginAccountGlyph(manifest.id)),
          title: Text(
            account.loggedIn
                ? l10n.accountStatusLoggedIn
                : l10n.accountStatusLoggedOut,
          ),
          subtitle: summaryParts.isEmpty
              ? Text(
                  l10n
                      .accountPluginSyncHint(manifest.name)
                      .replaceFirstMapped(
                        RegExp(r'(.)(.)$'),
                        (match) => match.groups([1, 2]).join('\u2060'),
                      ),
                )
              : Text(summaryParts.join(' · ')),
          trailing: TextButton(
            key: ValueKey((manifest.id, busy)),
            onPressed: busy ? null : () => unawaited(_loginPlugin(session)),
            child: Text(
              account.loggedIn
                  ? l10n.accountActionRelogin
                  : l10n.accountActionGoLogin,
            ),
          ),
        ),
        if (hasIdentity || canSync)
          DecorationListItem(
            leading: const GlyphIcon(AppGlyphs.cloudSync),
            title: Text(l10n.accountPluginDataSyncTitle(manifest.name)),
            subtitle: Semantics(
              liveRegion: true,
              child: Text(
                syncLines.join(' · '),
                style: session.error != null && !session.loading
                    ? AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: context.colorScheme.error)
                    : null,
              ),
            ),
            trailing: session.loading
                ? const ActivityIndicator(size: 16)
                : TextButton(
                    key: ValueKey((manifest.id, syncAction != null)),
                    onPressed: syncAction,
                    child: Text(l10n.settingsSyncAction),
                  ),
            onPressed: syncAction,
          ),
        if (supportsCredentials) ...[
          DecorationListItem(
            title: Text(l10n.accountAutoLoginTitle),
            subtitle: Text(
              account.hasSavedCredentials
                  ? (supportsAutoRelogin
                        ? l10n.accountPluginAutoReloginDesc
                        : l10n.accountPluginCredentialsSavedDesc)
                  : l10n.accountDisabled,
            ),
            trailing: Switch(
              value: account.hasSavedCredentials,
              semanticLabel: l10n.accountPluginAutoLoginSemanticsTemplate(
                manifest.name,
              ),
              onChanged: busy
                  ? null
                  : (enabled) async {
                      if (enabled) {
                        await _savePluginPassword(session);
                      } else {
                        await _disablePluginAutoLogin(session);
                      }
                    },
            ),
          ),
          DecorationListItem(
            leading: const GlyphIcon(AppGlyphs.password),
            title: Text(
              account.hasSavedCredentials
                  ? l10n.accountChangeSavedPasswordAction
                  : l10n.accountSavePasswordAction,
            ),
            trailing: const GlyphIcon(AppGlyphs.chevronForward),
            onPressed: busy
                ? null
                : () => unawaited(_savePluginPassword(session)),
          ),
        ],
        if (hasIdentity)
          DecorationListItem(
            title: Text(
              l10n.accountPluginLogoutActionTemplate(manifest.name),
              style: AppTextStyle.body
                  .of(context)
                  .copyWith(color: context.colorScheme.error),
            ),
            onPressed: busy ? null : () => unawaited(_logoutPlugin(session)),
          ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final localProfile =
        ref.watch(localProfileProvider).value ?? const LocalProfile();
    final activeSuite = ref.watch(activeTimetableSuiteProvider);
    final store = ref.watch(appStoreProvider).value;
    final sessions = ref.watch(homeworkPluginSessionsProvider);
    if (store != null) {
      for (final session in sessions) {
        session.attachMetaStore(store);
      }
    }
    final view = ref.watch(
      appStateProvider.select((snapshot) {
        final s = snapshot.asData?.value;
        return (
          hasError: snapshot.hasError,
          loaded: s != null,
          restoring: s?.restoring ?? true,
          authenticated: s?.authenticated ?? false,
          issue: s?.issue,
          account: s?.account ?? '',
          profileName: s?.profile?.name ?? '',
          sessionSaved: s?.sessionSaved ?? false,
          credentialsSaved: s?.credentialsSaved ?? false,
          syncing: s?.syncing ?? false,
        );
      }),
    );

    final schoolStatusTitle = view.authenticated
        ? l10n.settingsAccountLoggedIn
        : view.issue == AppIssue.restoreFailed
        ? l10n.appSyncRestoreFailed
        : l10n.settingsAccountLoggedOut;
    final schoolSubtitleParts = <String>[
      if (view.profileName.trim().isNotEmpty) view.profileName.trim(),
      if (view.account.trim().isNotEmpty) view.account.trim(),
    ];
    final isAiSchedule =
        activeSuite?.contributes.timetable?.driver == 'aischedule_js';

    return PageScaffold(
      title: l10n.accountManagementTitle,
      body: view.hasError
          ? Center(child: Text(l10n.appSyncRestoreFailed))
          : !view.loaded || view.restoring
          ? const Center(child: ActivityIndicator())
          : ListenableBuilder(
              listenable: Listenable.merge(sessions),
              builder: (context, _) => SettingsList(
                children: [
                  ListHeader(
                    title: l10n.accountLocalProfileSectionTitle,
                    atTop: true,
                  ),
                  generateGroup([
                    DecorationListItem(
                      leading: LocalProfileAvatar(
                        profile: localProfile,
                        size: 42,
                      ),
                      title: Text(localProfile.nickname),
                      subtitle: Text(l10n.profileEditIdentityHint),
                      trailing: const GlyphIcon(AppGlyphs.chevronForward),
                      onPressed: () => unawaited(
                        BaseNavigator.push<void>(
                          context,
                          const ProfileDetailView(),
                        ),
                      ),
                    ),
                  ]),
                  if (activeSuite != null &&
                      (isAiSchedule ||
                          activeSuite.contributes.timetable?.driver ==
                              'qiangzhi_app')) ...[
                    ListHeader(
                      title: l10n.accountSchoolSectionWithName(
                        activeSuite.contributes.timetable?.schoolName ??
                            activeSuite.name,
                      ),
                    ),
                    generateGroup([
                      DecorationListItem(
                        leading: const GlyphIcon(HatuGlyphs.circleUserRound),
                        title: Text(schoolStatusTitle),
                        subtitle: schoolSubtitleParts.isEmpty
                            ? null
                            : Text(schoolSubtitleParts.join(' · ')),
                        trailing: TextButton(
                          key: ValueKey(!(view.syncing || _busySchool)),
                          onPressed: view.syncing || _busySchool
                              ? null
                              : () {
                                  if (isAiSchedule) {
                                    unawaited(
                                      BaseNavigator.push<bool>(
                                        context,
                                        AiScheduleImportWebView(
                                          suite: activeSuite,
                                        ),
                                      ),
                                    );
                                  } else {
                                    ref
                                        .read(appControllerProvider)
                                        .requireValue
                                        .setWebLoginOpen(true);
                                  }
                                },
                          child: Text(
                            isAiSchedule
                                ? l10n.pluginsActionAiScheduleExtract
                                : (view.authenticated
                                      ? l10n.settingsAccountRelogin
                                      : l10n.settingsAccountLogin),
                          ),
                        ),
                      ),
                      if (view.account.trim().isNotEmpty) ...[
                        DecorationListItem(
                          title: Text(
                            view.sessionSaved
                                ? l10n.settingsAccountSessionSaved
                                : view.authenticated
                                ? l10n.settingsAccountSessionTemporary
                                : l10n.settingsAccountSessionNotSaved,
                          ),
                        ),
                        DecorationListItem(
                          title: Text(l10n.accountAutoLoginTitle),
                          subtitle: Text(
                            view.credentialsSaved
                                ? l10n.settingsAccountAutoUpdateOn
                                : l10n.settingsAccountAutoUpdateOff,
                          ),
                          trailing: Switch(
                            value: view.credentialsSaved,
                            semanticLabel: l10n.accountSchoolAutoLoginSemantics,
                            onChanged: view.syncing || _busySchool
                                ? null
                                : (enabled) {
                                    if (enabled) {
                                      unawaited(
                                        _updateSchoolPassword(
                                          view.account.trim(),
                                        ),
                                      );
                                    } else {
                                      unawaited(_disableSchoolAutoUpdate());
                                    }
                                  },
                          ),
                        ),
                        DecorationListItem(
                          leading: const GlyphIcon(AppGlyphs.password),
                          title: Text(
                            view.credentialsSaved
                                ? l10n.accountChangeSavedPasswordAction
                                : l10n.accountSavePasswordAction,
                          ),
                          trailing: const GlyphIcon(AppGlyphs.chevronForward),
                          onPressed: view.syncing || _busySchool
                              ? null
                              : () => unawaited(
                                  _updateSchoolPassword(view.account.trim()),
                                ),
                        ),
                      ],
                      const SchoolSyncStatusRow(),
                      const TimetableSyncIntervalPickerRow(),
                      if (view.authenticated || view.account.trim().isNotEmpty)
                        DecorationListItem(
                          title: Text(
                            l10n.accountSchoolLogoutAction,
                            style: AppTextStyle.body
                                .of(context)
                                .copyWith(color: context.colorScheme.error),
                          ),
                          onPressed: view.syncing || _busySchool
                              ? null
                              : () => unawaited(_logoutSchool()),
                        ),
                    ]),
                    if (_disableFailed && view.credentialsSaved)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 8,
                          left: 16,
                          right: 16,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            l10n.accountDisableAutologinFailed,
                            style: AppTextStyle.body
                                .of(context)
                                .copyWith(color: context.colorScheme.error),
                          ),
                        ),
                      ),
                    if (view.account.trim().isNotEmpty)
                      ListFooter(
                        text: l10n.settingsLogoutNotice,
                        last: sessions.isEmpty,
                      ),
                  ],
                  for (final session in sessions)
                    ..._buildPluginSection(context, session),
                ],
              ),
            ),
    );
  }
}

class _PasswordOnlyDialog extends StatefulWidget {
  const _PasswordOnlyDialog({required this.title, required this.description});

  final String title;
  final String description;

  @override
  State<_PasswordOnlyDialog> createState() => _PasswordOnlyDialogState();
}

class _PasswordOnlyDialogState extends State<_PasswordOnlyDialog> {
  String _password = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canSave = _password.isNotEmpty;
    return AlertDialog(
      title: widget.title,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.uiCancel),
        ),
        TextButton(
          onPressed: canSave ? () => Navigator.pop(context, _password) : null,
          child: Text(l10n.coreActionSave),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: infoSectionContentGap,
        children: [
          Text(widget.description),
          TextField(
            autofocus: true,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: InputDecoration(
              hintText: l10n.accountSchoolPasswordHint,
            ),
            onChanged: (value) => setState(() => _password = value),
            onSubmitted: (_) {
              if (_password.isNotEmpty) Navigator.pop(context, _password);
            },
          ),
        ],
      ),
    );
  }
}

class _AccountPasswordDialog extends StatefulWidget {
  const _AccountPasswordDialog({
    required this.title,
    required this.description,
    required this.initialUser,
    required this.accountHint,
  });

  final String title;
  final String description;
  final String initialUser;
  final String accountHint;

  @override
  State<_AccountPasswordDialog> createState() => _AccountPasswordDialogState();
}

class _AccountPasswordDialogState extends State<_AccountPasswordDialog> {
  late final TextEditingController _userController = TextEditingController(
    text: widget.initialUser,
  );
  String _password = '';

  @override
  void dispose() {
    _userController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = _userController.text.trim();
    final canSave = user.isNotEmpty && _password.isNotEmpty;
    return AlertDialog(
      title: widget.title,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.uiCancel),
        ),
        TextButton(
          onPressed: canSave
              ? () => Navigator.pop(context, (user: user, password: _password))
              : null,
          child: Text(l10n.coreActionSave),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: infoSectionContentGap,
        children: [
          Text(widget.description),
          TextField(
            controller: _userController,
            decoration: InputDecoration(hintText: widget.accountHint),
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: InputDecoration(
              hintText: l10n.coreHomeworkItyxbPassword,
            ),
            onChanged: (value) => setState(() => _password = value),
            onSubmitted: (_) {
              final currentUser = _userController.text.trim();
              if (currentUser.isNotEmpty && _password.isNotEmpty) {
                Navigator.pop(context, (
                  user: currentUser,
                  password: _password,
                ));
              }
            },
          ),
        ],
      ),
    );
  }
}

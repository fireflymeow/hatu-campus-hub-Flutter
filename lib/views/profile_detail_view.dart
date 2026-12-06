import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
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
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:prism_ui/prism_ui.dart';

Glyph _pluginProfileGlyph(String pluginId) => switch (pluginId) {
  chaoxingPluginId => HatuGlyphs.bookOpen,
  ityxbPluginId => HatuGlyphs.graduationCap,
  _ => HatuGlyphs.clipboardCheck,
};

class LocalProfileAvatar extends StatelessWidget {
  const LocalProfileAvatar({super.key, required this.profile, this.size = 52});

  final LocalProfile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final path = profile.avatarPath;
    final hasFile =
        !kIsWeb && path != null && path.isNotEmpty && File(path).existsSync();
    final placeholder = DecoratedBox(
      decoration: ShapeDecoration(
        color: colorScheme.primary.withValues(alpha: 0.14),
        shape: AppShape.circle,
      ),
      child: Center(
        child: GlyphIcon(
          HatuGlyphs.circleUserRound,
          size: size * 0.56,
          color: colorScheme.primary,
        ),
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: hasFile
          ? ClipOval(
              child: Image.file(
                File(path),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
            )
          : placeholder,
    );
  }
}

Future<void> showEditLocalNicknameDialog(
  BuildContext context,
  WidgetRef ref,
  LocalProfile current,
) async {
  final result = await showFloatingDialog<String>(
    context: context,
    child: _EditNicknameDialog(initialNickname: current.nickname),
  );
  if (result == null || !context.mounted) return;
  try {
    await ref.read(localProfileProvider.notifier).updateNickname(result);
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.profileNicknameUpdated,
        level: BannerLevel.success,
      );
    }
  } on Object {
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.profileNicknameSaveFailed,
        level: BannerLevel.error,
      );
    }
  }
}

Future<void> showEditLocalAvatarDialog(
  BuildContext context,
  WidgetRef ref,
  LocalProfile current,
) async {
  final action = await showFloatingDialog<_AvatarAction>(
    context: context,
    child: Builder(
      builder: (context) => AlertDialog(
        title: context.l10n.profileAvatarEditTitle,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.uiCancel),
          ),
          if (current.hasCustomAvatar)
            TextButton(
              onPressed: () => Navigator.pop(context, _AvatarAction.reset),
              style: ButtonStyle.from(
                foregroundColor: context.colorScheme.error,
              ),
              child: Text(context.l10n.profileAvatarResetAction),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context, _AvatarAction.pick),
            child: Text(context.l10n.profileAvatarPickAction),
          ),
        ],
        child: Text(context.l10n.profileAvatarEditBody),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  if (action == _AvatarAction.reset) {
    try {
      await ref.read(localProfileProvider.notifier).updateAvatarPath(null);
      if (context.mounted) {
        showAppToast(
          context,
          context.l10n.profileAvatarResetDone,
          level: BannerLevel.info,
        );
      }
    } on Object {
      if (context.mounted) {
        showAppToast(
          context,
          context.l10n.profileAvatarResetFailed,
          level: BannerLevel.error,
        );
      }
    }
    return;
  }
  final picked = await NativeBridge.pickAvatarImage();
  if (!context.mounted) return;
  if (picked == null || picked.trim().isEmpty) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      showAppToast(
        context,
        context.l10n.profileAvatarPickUnsupported,
        level: BannerLevel.warning,
      );
    }
    return;
  }
  try {
    await ref.read(localProfileProvider.notifier).updateAvatarPath(picked);
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.profileAvatarUpdated,
        level: BannerLevel.success,
      );
    }
  } on Object {
    if (context.mounted) {
      showAppToast(
        context,
        context.l10n.profileAvatarSaveFailed,
        level: BannerLevel.error,
      );
    }
  }
}

enum _AvatarAction { pick, reset }

class _EditNicknameDialog extends StatefulWidget {
  const _EditNicknameDialog({required this.initialNickname});

  final String initialNickname;

  @override
  State<_EditNicknameDialog> createState() => _EditNicknameDialogState();
}

class _EditNicknameDialogState extends State<_EditNicknameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialNickname,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final trimmed = _controller.text.trim();
    return AlertDialog(
      title: l10n.profileNicknameEditTitle,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.uiCancel),
        ),
        TextButton(
          onPressed: trimmed.isEmpty
              ? null
              : () => Navigator.pop(context, trimmed),
          child: Text(l10n.coreActionSave),
        ),
      ],
      child: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 24,
        decoration: InputDecoration(hintText: l10n.profileNicknameHint),
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          final value = _controller.text.trim();
          if (value.isNotEmpty) Navigator.pop(context, value);
        },
      ),
    );
  }
}

class ProfileDetailView extends ConsumerStatefulWidget {
  const ProfileDetailView({super.key});

  @override
  ConsumerState<ProfileDetailView> createState() => _ProfileDetailViewState();
}

class _ProfileDetailViewState extends ConsumerState<ProfileDetailView> {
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

  List<Widget> _buildPluginSection(
    BuildContext context,
    HomeworkPlatformSession session,
  ) {
    final l10n = context.l10n;
    final manifest = session.manifest;
    final account = session.accountInfo;
    final supportsAutoRelogin = manifest.supports(
      HomeworkPluginCapability.autoRelogin,
    );
    final summaryParts = account.summaryParts();
    final summaryText = !account.loggedIn
        ? l10n.accountPluginSyncHint(manifest.name)
        : summaryParts.isNotEmpty
        ? summaryParts.join(' · ')
        : supportsAutoRelogin
        ? (account.hasSavedCredentials
              ? l10n.profilePluginAutoReloginOn
              : l10n.profilePluginAutoReloginOff)
        : l10n.accountStatusLoggedIn;

    return [
      ListHeader(
        title: l10n.profilePluginAccountSectionTemplate(manifest.name),
      ),
      generateGroup([
        DecorationListItem(
          leading: GlyphIcon(_pluginProfileGlyph(manifest.id)),
          title: Text(
            account.loggedIn
                ? l10n.accountStatusLoggedIn
                : l10n.accountStatusLoggedOut,
          ),
          subtitle: Text(summaryText),
          trailing: account.loggedIn
              ? null
              : TextButton(
                  onPressed: () => unawaited(
                    openHomeworkPluginLogin(
                      context,
                      session,
                      _webPort(
                        l10n.homeworkTaskDetails,
                        allowedHttpHostSuffixes: manifest.trustedHttpHosts,
                      ),
                    ),
                  ),
                  child: Text(l10n.accountActionGoLogin),
                ),
        ),
        if (account.loggedIn) ...[
          if (account.displayName != null &&
              account.displayName!.trim().isNotEmpty)
            DecorationListItem(
              title: Text(l10n.profileFieldName),
              subtitle: Text(account.displayName!.trim()),
            ),
          if (account.accountId != null && account.accountId!.trim().isNotEmpty)
            DecorationListItem(
              title: Text(l10n.accountPluginFieldAccount),
              subtitle: Text(account.accountId!.trim()),
            ),
          if (supportsAutoRelogin)
            DecorationListItem(
              title: Text(l10n.accountAutoLoginTitle),
              subtitle: Text(
                account.hasSavedCredentials
                    ? l10n.accountEnabled
                    : l10n.accountDisabled,
              ),
            ),
          DecorationListItem(
            title: Text(l10n.profilePluginSyncedCoursesTitle),
            subtitle: Text(
              l10n.profilePluginSyncedCoursesCountTemplate(account.courseCount),
            ),
          ),
        ],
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
    final school = ref.watch(
      appStateProvider.select((snapshot) {
        final s = snapshot.asData?.value;
        return (
          hasError: snapshot.hasError,
          loaded: s != null,
          restoring: s?.restoring ?? true,
          authenticated: s?.authenticated ?? false,
          requiresLogin: s?.requiresLogin ?? false,
          issue: s?.issue,
          account: s?.account ?? '',
          profile: s?.profile,
        );
      }),
    );

    final isAiSchedule =
        activeSuite?.contributes.timetable?.driver == 'aischedule_js';

    return PageScaffold(
      title: l10n.coreProfileTitle,
      body: ListenableBuilder(
        listenable: Listenable.merge(sessions),
        builder: (context, _) => SettingsList(
          children: [
            ListHeader(title: l10n.profileLocalSectionTitle, atTop: true),
            generateGroup([
              DecorationListItem(
                leading: LocalProfileAvatar(profile: localProfile, size: 42),
                title: Text(l10n.profileAvatarTitle),
                subtitle: Text(
                  localProfile.hasCustomAvatar
                      ? l10n.profileAvatarCustomSet
                      : l10n.profileAvatarEmpty,
                ),
                trailing: const GlyphIcon(AppGlyphs.chevronForward),
                onPressed: () => unawaited(
                  showEditLocalAvatarDialog(context, ref, localProfile),
                ),
              ),
              DecorationListItem(
                leading: const GlyphIcon(AppGlyphs.edit),
                title: Text(l10n.profileNicknameTitle),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        localProfile.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(
                              color: context.colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                    const GlyphIcon(AppGlyphs.chevronForward),
                  ],
                ),
                onPressed: () => unawaited(
                  showEditLocalNicknameDialog(context, ref, localProfile),
                ),
              ),
            ]),
            if (activeSuite != null &&
                (isAiSchedule ||
                    activeSuite.contributes.timetable?.driver ==
                        'qiangzhi_app')) ...[
              ListHeader(
                title: l10n.profileSchoolSectionWithName(
                  activeSuite.contributes.timetable?.schoolName ??
                      activeSuite.name,
                ),
              ),
              _SchoolProfileSection(
                hasError: school.hasError,
                ready: school.loaded && !school.restoring,
                authenticated: school.authenticated,
                requiresLogin: school.requiresLogin,
                issue: school.issue,
                account: school.account,
                profile: school.profile,
                loginLabel: isAiSchedule
                    ? l10n.pluginsActionAiScheduleExtract
                    : null,
                onLogin: () {
                  if (isAiSchedule) {
                    unawaited(
                      BaseNavigator.push<bool>(
                        context,
                        AiScheduleImportWebView(suite: activeSuite),
                      ),
                    );
                  } else {
                    final controller = ref.read(appControllerProvider).value;
                    controller?.setWebLoginOpen(true);
                  }
                },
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

class _SchoolProfileSection extends StatelessWidget {
  const _SchoolProfileSection({
    required this.hasError,
    required this.ready,
    required this.authenticated,
    required this.requiresLogin,
    required this.issue,
    required this.account,
    required this.profile,
    this.loginLabel,
    required this.onLogin,
  });

  final bool hasError;
  final bool ready;
  final bool authenticated;
  final bool requiresLogin;
  final AppIssue? issue;
  final String account;
  final StudentProfile? profile;
  final String? loginLabel;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (hasError) {
      return generateGroup([
        DecorationListItem(
          title: Text(l10n.appSyncRestoreFailed),
          trailing: TextButton(
            onPressed: onLogin,
            child: Text(loginLabel ?? l10n.coreProfileLogin),
          ),
        ),
      ]);
    }
    if (!ready) {
      return generateGroup([
        DecorationListItem(
          title: Text(l10n.profileSchoolLoading),
          trailing: const ActivityIndicator(),
        ),
      ]);
    }
    if (!authenticated || requiresLogin) {
      final statusText = switch ((authenticated, requiresLogin, issue)) {
        (false, _, AppIssue.restoreFailed) => l10n.appSyncRestoreFailed,
        (_, true, _) => l10n.appSyncErrorSessionExpired,
        _ => l10n.coreProfileLoggedOut,
      };
      return generateGroup([
        DecorationListItem(
          leading: const GlyphIcon(HatuGlyphs.circleUserRound),
          title: Text(statusText),
          subtitle: Text(l10n.coreProfileLoggedOutHint),
          trailing: TextButton(
            onPressed: onLogin,
            child: Text(loginLabel ?? l10n.coreProfileLogin),
          ),
        ),
      ]);
    }

    final p = profile;
    final profileAccount = p?.account;
    final fields = <String, String?>{
      l10n.profileFieldName: p?.name,
      l10n.coreProfileFieldAccount:
          profileAccount == null || profileAccount.trim().isEmpty
          ? account
          : profileAccount,
      if (p != null && p.school.trim().isNotEmpty)
        l10n.profileFieldSchool: p.school,
      l10n.coreProfileFieldDepartment: p?.department,
      l10n.coreProfileFieldMajor: p?.major,
      l10n.coreProfileFieldClass: p?.className,
      l10n.coreProfileFieldEnrollmentYear: p?.enrollmentYear,
      l10n.coreProfileFieldBirthday: p?.birthday,
    };
    return generateGroup([
      for (final MapEntry(key: label, :value) in fields.entries)
        DecorationListItem(
          title: Text(label),
          subtitle: Text(
            value == null || value.trim().isEmpty
                ? l10n.coreProfileFieldMissing
                : value,
          ),
        ),
    ]);
  }
}

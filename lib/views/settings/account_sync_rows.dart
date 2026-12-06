import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/automatic_refresh_policy.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

final _syncDateFormats = <String, DateFormat>{};

DateFormat _syncDateFormat(String pattern) =>
    _syncDateFormats.putIfAbsent(pattern, () => DateFormat(pattern));

final timetableSyncIntervalProvider =
    AsyncNotifierProvider<TimetableSyncIntervalNotifier, int>(
      TimetableSyncIntervalNotifier.new,
      retry: (_, _) => null,
    );

class TimetableSyncIntervalNotifier extends AsyncNotifier<int> {
  Future<void> _pendingWrite = Future.value();

  @override
  Future<int> build() async {
    final store = await ref.watch(appStoreProvider.future);
    return store.timetableSyncIntervalMinutes();
  }

  Future<void> setInterval(int minutes) {
    final normalized = AutomaticRefreshPolicy.normalizeIntervalMinutes(minutes);
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      final store = await ref.read(appStoreProvider.future);
      await store.setTimetableSyncIntervalMinutes(normalized);
      if (ref.mounted) state = AsyncData(normalized);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}

String schoolSyncTimeText(AppLocalizations l10n, int millisecondsSinceEpoch) {
  if (millisecondsSinceEpoch <= 0) return l10n.settingsSyncNever;
  return l10n.settingsSyncLastTemplate(
    _syncDateFormat(l10n.settingsSyncLastTimePattern).format(
      shanghaiTime(
        DateTime.fromMillisecondsSinceEpoch(
          millisecondsSinceEpoch,
          isUtc: true,
        ),
      ),
    ),
  );
}

class SchoolSyncStatusRow extends ConsumerWidget {
  const SchoolSyncStatusRow({super.key});

  Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
    final controller = await ref.read(appControllerProvider.future);
    await controller.refresh(force: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final view = ref.watch(
      appStateProvider.select((snapshot) {
        final s = snapshot.value;
        return (
          loaded: s != null,
          syncing: s?.syncing ?? false,
          error: s?.error,
          hasSessionWarning: s != null && syncWarnings(s).isNotEmpty,
          lastSuccessAt: s?.lastSuccessAt ?? 0,
          cachedWeeks: s?.timetables.length ?? 0,
          availableWeeks: s?.availableWeeks.length ?? 0,
        );
      }),
    );
    final status = !view.loaded
        ? null
        : syncStatus(
            loading: view.syncing,
            error: view.error,
            warnings: view.hasSessionWarning
                ? const [SyncWarning.sessionExpired]
                : const [],
          );
    final statusLabel = switch (status) {
      SyncStatus.loading => l10n.settingsSyncRunning,
      SyncStatus.error => l10n.coreErrorSyncFailed,
      SyncStatus.warning => l10n.coreSyncWarningSessionExpired,
      _ => null,
    };
    final sync = view.syncing ? null : () => unawaited(_syncNow(context, ref));
    return DecorationListItem(
      leading: const GlyphIcon(AppGlyphs.cloudSync),
      title: Text(l10n.settingsSchoolSyncTitle),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.settingsSyncCachedWeeksTemplate(
              view.cachedWeeks,
              view.availableWeeks,
            ),
          ),
          Text(schoolSyncTimeText(l10n, view.lastSuccessAt)),
          if (statusLabel != null)
            Semantics(
              liveRegion: true,
              child: Text(
                statusLabel,
                style: AppTextStyle.caption1
                    .of(context)
                    .copyWith(
                      color: switch (status) {
                        SyncStatus.error => context.colorScheme.error,
                        SyncStatus.warning => context.colorScheme.warning,
                        _ => context.colorScheme.onSurfaceVariant,
                      },
                    ),
              ),
            ),
        ],
      ),
      trailing: view.syncing
          ? const ActivityIndicator(size: 16)
          : TextButton(
              key: ValueKey(view.syncing),
              onPressed: sync,
              child: Text(l10n.settingsSyncAction),
            ),
      onPressed: sync,
    );
  }
}

const _intervalOptionsMinutes = <int>[0, 60, 180, 360, 720, 1440, -1];

String _intervalLabel(AppLocalizations l10n, int minutes) => switch (minutes) {
  AutomaticRefreshPolicy.everyOpenMinutes => l10n.settingsSyncIntervalEveryOpen,
  AutomaticRefreshPolicy.manualOnlyMinutes => l10n.settingsSyncIntervalManual,
  _ => l10n.settingsSyncIntervalHoursTemplate(minutes ~/ 60),
};

String _intervalSubtitle(AppLocalizations l10n, int minutes) =>
    switch (minutes) {
      AutomaticRefreshPolicy.everyOpenMinutes =>
        l10n.settingsSyncIntervalEveryOpenSubtitle,
      AutomaticRefreshPolicy.manualOnlyMinutes =>
        l10n.settingsSyncIntervalManualSubtitle,
      AutomaticRefreshPolicy.defaultIntervalMinutes =>
        l10n.settingsSyncIntervalThreeHoursSubtitle,
      _ => l10n.settingsSyncIntervalHoursSubtitleTemplate(minutes ~/ 60),
    };

class TimetableSyncIntervalPickerRow extends ConsumerWidget {
  const TimetableSyncIntervalPickerRow({super.key});

  Future<void> _selectInterval(
    BuildContext context,
    WidgetRef ref,
    int minutes,
  ) async {
    final l10n = context.l10n;
    final label = _intervalLabel(l10n, minutes);
    try {
      await ref
          .read(timetableSyncIntervalProvider.notifier)
          .setInterval(minutes);
      if (context.mounted) {
        showAppToast(
          context,
          l10n.settingsSyncFrequencyUpdatedTemplate(label),
          level: BannerLevel.success,
        );
      }
    } on Object {
      if (context.mounted) {
        showAppToast(
          context,
          l10n.settingsSyncFrequencySaveFailed,
          level: BannerLevel.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final selectedInterval =
        ref.watch(timetableSyncIntervalProvider).value ??
        AutomaticRefreshPolicy.defaultIntervalMinutes;
    PopupOpen? openMenu;
    final current = _intervalOptionsMinutes.contains(selectedInterval)
        ? selectedInterval
        : AutomaticRefreshPolicy.defaultIntervalMinutes;
    return DecorationListItem(
      leading: const GlyphIcon(AppGlyphs.refresh),
      title: Text(l10n.settingsSyncFrequencyTitle),
      subtitle: Text(_intervalSubtitle(l10n, current)),
      onPressed: () => openMenu?.call(),
      trailing: PopupAnchor(
        targetBuilder: (open) {
          openMenu = open;
          return TextButton(
            onPressed: open,
            style: ButtonStyle.from(
              foregroundColor: context.colorScheme.onSurfaceVariant,
              textStyle: context.listTitleStyle,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: PopupValueText(
                      _intervalLabel(l10n, current),
                      alignment: AlignmentDirectional.centerEnd,
                    ),
                  ),
                ),
                const GlyphIcon(Glyphs.picker),
              ],
            ),
          );
        },
        popupBuilder: (_) => PopupMenu(
          items: [
            for (final minutes in _intervalOptionsMinutes)
              PopupMenuItem(
                label: _intervalLabel(l10n, minutes),
                checked: minutes == current,
                onPressed: () =>
                    unawaited(_selectInterval(context, ref, minutes)),
              ),
          ],
        ),
      ),
    );
  }
}

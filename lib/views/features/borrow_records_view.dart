import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/classroom/borrow_records_controller.dart';
import 'package:hatucampushub/data/classroom/classroom_messages.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_provider.dart';
import 'package:hatucampushub/data/classroom/classroom_query.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

String? formatBorrowRecordsSourceTime(
  AppLocalizations l10n,
  ClassroomRecordsState state,
) {
  final timestamp = state.cachedAt > 0 ? state.cachedAt : state.queriedAt;
  if (timestamp <= 0) {
    return null;
  }
  return l10n.featureSourceTimeTemplate(
    state.cachedAt > 0 ? l10n.coreHeaderSourceCache : l10n.coreHeaderSourceRead,
    classroomReadingTime(timestamp, unreadLabel: l10n.classroomUnread),
  );
}

class BorrowRecordsView extends ConsumerStatefulWidget {
  const BorrowRecordsView({super.key});

  @override
  ConsumerState<BorrowRecordsView> createState() => _BorrowRecordsViewState();
}

class _BorrowRecordsViewState extends ConsumerState<BorrowRecordsView> {
  BorrowRecordsController? _boundController;
  bool _pendingSync = false;
  var _searchQuery = '';
  var _searchResetEpoch = 0;

  @override
  void dispose() {
    final controller = _boundController;
    _boundController = null;
    if (controller != null) {
      controller
        ..removeListener(_onControllerChanged)
        ..setPageActive(false);
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _scheduleSync() {
    if (_pendingSync) {
      return;
    }
    _pendingSync = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingSync = false;
      if (!mounted) {
        return;
      }
      final controller = ref.read(borrowRecordsControllerProvider).value;
      final appState = ref.read(appStateProvider).value;
      final active =
          PageActivityScope.isActiveOf(context) &&
          !(appState?.webLoginOpen ?? false);
      _syncController(controller, active);
    });
  }

  void _syncController(BorrowRecordsController? next, bool active) {
    final previous = _boundController;
    var changed = false;
    if (!identical(previous, next)) {
      if (previous != null) {
        previous
          ..removeListener(_onControllerChanged)
          ..setPageActive(false);
      }
      _boundController = next;
      if (next != null) {
        next.addListener(_onControllerChanged);
      }
      if (_searchQuery.isNotEmpty) {
        _searchQuery = '';
        _searchResetEpoch++;
      }
      changed = true;
    }
    if (next != null && next.state.pageActive != active) {
      next.setPageActive(active);
      changed = true;
    }
    if (changed && mounted) {
      setState(() {});
    }
  }

  void _clearSearch() {
    if (_searchQuery.isEmpty) {
      return;
    }
    setState(() {
      _searchQuery = '';
      _searchResetEpoch++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<(bool, String)?>(
      appStateProvider.select((s) {
        final a = s.value;
        return a == null ? null : (a.authenticated, a.account);
      }),
      (previous, next) {
        if (previous != null &&
            next != null &&
            !previous.$1 &&
            next.$1 &&
            previous.$2 == next.$2 &&
            next.$2.isNotEmpty) {
          final controller = _boundController;
          if (controller != null &&
              controller.state.authFailure &&
              !controller.state.busy) {
            controller.refresh();
          }
        }
      },
    );

    final controllerAsync = ref.watch(borrowRecordsControllerProvider);
    final (webLoginOpen, requiresLogin) = ref.watch(
      appStateProvider.select(
        (s) =>
            (s.value?.webLoginOpen ?? false, s.value?.requiresLogin ?? false),
      ),
    );
    final pageActive = PageActivityScope.isActiveOf(context) && !webLoginOpen;

    if (controllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureTabMyBorrowings,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.borrowRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.calendarCheck,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final controller = controllerAsync.value;
    if (!identical(_boundController, controller) ||
        (controller != null && controller.state.pageActive != pageActive)) {
      _scheduleSync();
    }

    if (controllerAsync.isLoading || controller == null) {
      return PageScaffold(
        title: l10n.featureTabMyBorrowings,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    final state = controller.state;
    final busy = state.busy;
    final sourceTime = formatBorrowRecordsSourceTime(l10n, state);

    return PageScaffold(
      key: ValueKey((controller, _searchResetEpoch)),
      title: l10n.featureTabMyBorrowings,
      subtitle: sourceTime,
      isLoading: busy,
      searchState: AppBarSearchState(
        hintText: l10n.borrowRecordsSearchHint,
        onSearch: (value) => setState(() => _searchQuery = value),
      ),
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: busy
              ? l10n.borrowRecordsSyncing
              : l10n.borrowRecordsSyncAction,
          isLoading: busy,
          onPressed: controller.refresh,
        ),
      ],
      body: Builder(
        builder: (context) => BorrowRecordsTabBody(
          controller: controller,
          requiresLogin: requiresLogin,
          searchQuery: _searchQuery,
          sourceTime: sourceTime,
          onClearSearch: _clearSearch,
          onRelogin: () => openSchoolWebLogin(ref),
        ),
      ),
    );
  }
}

/// 可嵌入独立页或合并页 Tab 内的「我的借用」主体内容。
class BorrowRecordsTabBody extends StatefulWidget {
  const BorrowRecordsTabBody({
    super.key,
    required this.controller,
    required this.requiresLogin,
    required this.searchQuery,
    required this.sourceTime,
    required this.onClearSearch,
    required this.onRelogin,
  });

  final BorrowRecordsController controller;
  final bool requiresLogin;
  final String searchQuery;
  final String? sourceTime;
  final VoidCallback onClearSearch;
  final VoidCallback onRelogin;

  @override
  State<BorrowRecordsTabBody> createState() => _BorrowRecordsTabBodyState();
}

class _BorrowRecordsTabBodyState extends State<BorrowRecordsTabBody> {
  String? _selectedStatus;
  List<ClassroomBorrowRecord>? _statusSource;
  List<String> _cachedStatuses = const [];
  (List<ClassroomBorrowRecord>, String, String?)? _filterSource;
  List<ClassroomBorrowRecord> _cachedShown = const [];

  @override
  void didUpdateWidget(BorrowRecordsTabBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _selectedStatus = null;
      _statusSource = null;
      _filterSource = null;
    }
  }

  List<String> _distinctStatuses(List<ClassroomBorrowRecord> records) {
    if (!identical(_statusSource, records)) {
      final seen = <String>{};
      _cachedStatuses = [
        for (final record in records)
          if (seen.add(record.status)) record.status,
      ];
      _statusSource = records;
    }
    return _cachedStatuses;
  }

  List<ClassroomBorrowRecord> _shownFor(
    List<ClassroomBorrowRecord> records,
    String? status,
  ) {
    final source = (records, widget.searchQuery, status);
    if (_filterSource != source) {
      _cachedShown = filterClassroomBorrowRecords(
        records,
        widget.searchQuery,
        status,
      );
      _filterSource = source;
    }
    return _cachedShown;
  }

  void _clearFilters() {
    setState(() => _selectedStatus = null);
    widget.onClearSearch();
  }

  Future<void> _showDetailSheet(
    BuildContext context,
    ClassroomBorrowRecord record,
  ) {
    return showSheet<void>(
      context: context,
      builder: (_) => _BorrowRecordDetailSheet(record: record),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final state = widget.controller.state;
    final records = state.records;
    final busy = state.busy;
    final errorText = classroomRecordsMessage(state.error, l10n);
    final authFailure = state.authFailure || widget.requiresLogin;

    if (records.isEmpty && busy) {
      return const Center(child: ActivityIndicator());
    }
    if (records.isEmpty && !busy && (errorText != null || authFailure)) {
      return Padding(
        padding: EdgeInsets.only(
          top: context.contentTopPadding,
          bottom: context.bottomInset,
        ),
        child: NullStatus(
          label: errorText ?? l10n.schoolErrorSessionExpired,
          illustration: const FeatureIllustration(
            HatuGlyphs.calendarCheck,
            isError: true,
          ),
          action: authFailure
              ? FilledButton(
                  onPressed: widget.onRelogin,
                  child: Text(l10n.coreActionRelogin),
                )
              : FilledButton(
                  onPressed: widget.controller.refresh,
                  child: Text(l10n.featureRetrySync),
                ),
        ),
      );
    }

    final statuses = _distinctStatuses(records);
    final effectiveStatus =
        _selectedStatus != null && statuses.contains(_selectedStatus)
        ? _selectedStatus
        : null;
    if (_selectedStatus != effectiveStatus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedStatus != effectiveStatus) {
          setState(() => _selectedStatus = effectiveStatus);
        }
      });
    }
    final statusOptions = <String?, String>{
      null: l10n.borrowRecordsStatusAll,
      for (final status in statuses)
        status: status.trim().isEmpty
            ? l10n.borrowRecordsStatusMissing
            : status,
    };
    final shown = _shownFor(records, effectiveStatus);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    generateGroup([
                      FeatureChoiceRow<String?>(
                        title: l10n.borrowRecordsStatusFilter,
                        glyph: AppGlyphs.filter,
                        value: effectiveStatus,
                        options: statusOptions,
                        onSelect: (value) =>
                            setState(() => _selectedStatus = value),
                      ),
                    ]),
                    if (widget.sourceTime != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                        child: Text(
                          widget.sourceTime!,
                          style: AppTextStyle.footnote
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                    if (records.isNotEmpty &&
                        (errorText != null || authFailure)) ...[
                      const SizedBox(height: 12),
                      FeatureStatusCard(
                        message: errorText ?? l10n.schoolErrorSessionExpired,
                        hint: l10n.featureFailedKeepPrevious,
                        authFailure: authFailure,
                        loading: busy,
                        onRelogin: widget.onRelogin,
                        onRetry: widget.controller.refresh,
                      ),
                    ],
                    if (!busy &&
                        errorText == null &&
                        !authFailure &&
                        records.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.borrowRecordsEmpty,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.calendarCheck,
                          ),
                        ),
                      )
                    else if (records.isNotEmpty && shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.borrowRecordsSearchEmpty,
                          illustration: Illustration.search,
                          action: FilledButton(
                            onPressed: _clearFilters,
                            child: Text(l10n.borrowRecordsClearFilters),
                          ),
                        ),
                      )
                    else if (records.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                        child: Text(
                          l10n.borrowRecordsCountTemplate(
                            shown.length,
                            records.length,
                          ),
                          style: AppTextStyle.footnote
                              .of(context)
                              .toTabular
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
              ),
              if (records.isNotEmpty && shown.isNotEmpty)
                SliverPrismList(
                  itemCount: shown.length,
                  itemBuilder: (_, index) {
                    final record = shown[index];
                    return ItemPositionProvider(
                      position: ItemPosition.get(index, shown.length),
                      child: _BorrowRecordRow(
                        key: ValueKey(
                          'borrow-record:${record.title}:${record.week}:'
                          '${record.day}:${record.node}:${record.room}:'
                          '${record.status}:$index',
                        ),
                        record: record,
                        onTap: () =>
                            unawaited(_showDetailSheet(context, record)),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BorrowRecordRow extends StatelessWidget {
  const _BorrowRecordRow({
    super.key,
    required this.record,
    required this.onTap,
  });

  final ClassroomBorrowRecord record;
  final VoidCallback onTap;

  Color _statusColor(ColorScheme colorScheme, String status) {
    final text = status.trim();
    if (text.isEmpty) {
      return colorScheme.onSurfaceVariant;
    }
    if (text.contains('未通过') || text.contains('拒绝') || text.contains('驳回')) {
      return colorScheme.error;
    }
    if (text.contains('通过') || text.contains('同意')) {
      return colorScheme.success;
    }
    if (text.contains('待') || text.contains('审')) {
      return colorScheme.warning;
    }
    return colorScheme.onSurfaceVariant;
  }

  /// 学校字段有的自带「第/周/星期/节」，套模板前先去掉，免得拼成「第 第3周 周」。
  String _schedulePart(
    String value, {
    List<String> prefixes = const [],
    String? suffix,
  }) {
    var text = value.trim();
    for (final prefix in prefixes) {
      if (text.length > prefix.length && text.startsWith(prefix)) {
        text = text.substring(prefix.length).trim();
        break;
      }
    }
    if (suffix != null &&
        text.length > suffix.length &&
        text.endsWith(suffix)) {
      text = text.substring(0, text.length - suffix.length).trim();
    }
    return text;
  }

  String _dash(AppLocalizations l10n, String value) =>
      value.trim().isEmpty ? l10n.featureFieldDash : value;

  String _locationLine(AppLocalizations l10n) {
    final location = [
      record.campus,
      record.building,
      record.room,
    ].where((part) => part.trim().isNotEmpty).join(' ');
    final capacity = record.capacity.trim();
    if (location.isNotEmpty && capacity.isNotEmpty) {
      return l10n.borrowRecordsLocationCapacityTemplate(location, capacity);
    }
    if (location.isNotEmpty) {
      return location;
    }
    if (capacity.isNotEmpty) {
      return l10n.classroomSeatSummaryTemplate(capacity);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final title = record.title.trim().isEmpty
        ? l10n.borrowRecordsUntitled
        : record.title;
    final statusLabel = record.status.trim().isEmpty
        ? l10n.borrowRecordsStatusMissing
        : record.status;
    final scheduleLine = l10n.borrowRecordsScheduleTemplate(
      _dash(
        l10n,
        _schedulePart(record.week, prefixes: const ['第'], suffix: '周'),
      ),
      _dash(l10n, _schedulePart(record.day, prefixes: const ['星期', '周'])),
      _dash(
        l10n,
        _schedulePart(record.node, prefixes: const ['第'], suffix: '节'),
      ),
    );
    final locationLine = _locationLine(l10n);

    return DecorationListItem(
      alignment: ListRowAlignment.top,
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            scheduleLine,
            style: AppTextStyle.footnote
                .of(context)
                .toTabular
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          if (locationLine.isNotEmpty)
            Text(
              locationLine,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context)
                  .toTabular
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 112),
            child: Text(
              statusLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle.footnote
                  .of(context, emphasized: true)
                  .copyWith(color: _statusColor(colorScheme, record.status)),
            ),
          ),
          const GlyphIcon(AppGlyphs.chevronForward),
        ],
      ),
      onPressed: onTap,
    );
  }
}

class _BorrowRecordDetailSheet extends StatelessWidget {
  const _BorrowRecordDetailSheet({required this.record});

  final ClassroomBorrowRecord record;

  String _orMissing(AppLocalizations l10n, String value) =>
      value.trim().isEmpty ? l10n.featureFieldNotProvided : value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = <(String, String)>[
      (l10n.borrowFieldReason, _orMissing(l10n, record.title)),
      (
        l10n.borrowRecordsStatusFilter,
        record.status.trim().isEmpty
            ? l10n.borrowRecordsStatusMissing
            : record.status,
      ),
      (l10n.borrowRecordsFieldWeek, _orMissing(l10n, record.week)),
      (l10n.borrowRecordsFieldDay, _orMissing(l10n, record.day)),
      (l10n.borrowRecordsFieldNode, _orMissing(l10n, record.node)),
      (l10n.classroomFieldCampus, _orMissing(l10n, record.campus)),
      (l10n.classroomFieldBuilding, _orMissing(l10n, record.building)),
      (l10n.borrowRecordsFieldRoom, _orMissing(l10n, record.room)),
      (l10n.borrowRecordsFieldCapacity, _orMissing(l10n, record.capacity)),
      (l10n.borrowRecordsFieldRemarks, _orMissing(l10n, record.remarks)),
      (l10n.borrowFieldPhone, _orMissing(l10n, record.contact)),
    ];
    return PageScaffold(
      title: l10n.borrowRecordsDetailTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: generateGroup([
            for (final (label, value) in rows)
              FeatureDetailRow(label: label, value: value),
          ]),
        ),
      ),
    );
  }
}

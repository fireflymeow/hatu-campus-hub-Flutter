import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/classroom/borrow_records_controller.dart';
import 'package:hatucampushub/data/classroom/classroom_messages.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_provider.dart';
import 'package:hatucampushub/data/classroom/classroom_query.dart';
import 'package:hatucampushub/data/classroom/classroom_query_controller.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/collapsing_bar_switcher.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/borrow_application_view.dart';
import 'package:hatucampushub/views/features/borrow_records_view.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

enum ClassroomBorrowTab { query, records }

final _shortClockFormat = DateFormat('HH:mm');

class ClassroomQueryView extends ConsumerStatefulWidget {
  const ClassroomQueryView({
    super.key,
    this.initialTab = ClassroomBorrowTab.query,
  });

  final ClassroomBorrowTab initialTab;

  @override
  ConsumerState<ClassroomQueryView> createState() => _ClassroomQueryViewState();
}

class _ClassroomQueryViewState extends ConsumerState<ClassroomQueryView> {
  late ClassroomBorrowTab _tab = widget.initialTab;
  ClassroomQueryController? _boundQueryController;
  BorrowRecordsController? _boundRecordsController;
  var _querySearch = '';
  var _recordsSearch = '';
  var _searchResetEpoch = 0;
  // 底栏胶囊的滑动指示器状态须跨 Tab 存活：`PageScaffold` 的键含 `_tab`，切 Tab 会
  // 重建整棵子树，稳定键让底栏元素被复用，`TweenAnimationBuilder` 才能从旧位置滑出。
  final _bottomBarKey = GlobalKey();
  var _childPageOpen = false;
  var _pendingSync = false;
  (List<AvailableClassroom>, String)? _filterSource;
  List<AvailableClassroom> _cachedMatching = const [];
  AiClassroomPrefill? _pendingAiPrefill;

  List<AvailableClassroom> _matchingFor(List<AvailableClassroom> rooms) {
    final source = (rooms, _querySearch);
    if (_filterSource != source) {
      _cachedMatching = filterAvailableClassrooms(rooms, _querySearch);
      _filterSource = source;
    }
    return _cachedMatching;
  }

  @override
  void dispose() {
    final queryController = _boundQueryController;
    _boundQueryController = null;
    if (queryController != null) {
      queryController
        ..removeListener(_onControllerChanged)
        ..setPageActive(false);
    }
    final recordsController = _boundRecordsController;
    _boundRecordsController = null;
    if (recordsController != null) {
      recordsController
        ..removeListener(_onControllerChanged)
        ..setPageActive(false);
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (_pendingAiPrefill != null && _boundQueryController != null) {
      _applyPendingAiPrefill(_boundQueryController!);
    }
    if (mounted) {
      setState(() {});
    }
  }

  bool _computePageActive(BuildContext context, bool webLoginOpen) =>
      PageActivityScope.isActiveOf(context) && !_childPageOpen && !webLoginOpen;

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
      final queryController = ref.read(classroomQueryControllerProvider).value;
      final recordsController = ref.read(borrowRecordsControllerProvider).value;
      final webLoginOpen =
          ref.read(appStateProvider).value?.webLoginOpen ?? false;
      _syncControllers(
        queryController,
        recordsController,
        _computePageActive(context, webLoginOpen),
      );
    });
  }

  void _syncControllers(
    ClassroomQueryController? nextQuery,
    BorrowRecordsController? nextRecords,
    bool pageActive,
  ) {
    final incomingPrefill = ref.read(aiClassroomPrefillProvider);
    var changed = false;
    if (incomingPrefill != null) {
      ref.read(aiClassroomPrefillProvider.notifier).consume();
      _pendingAiPrefill = incomingPrefill;
      if (_tab != ClassroomBorrowTab.query) {
        _tab = ClassroomBorrowTab.query;
        changed = true;
      }
      final dateText = incomingPrefill.date?.trim();
      if (dateText != null && dateText.isNotEmpty && nextQuery != null) {
        try {
          nextQuery.selectDate(WeekDate.parse(dateText));
        } on FormatException {
          // Ignore invalid prefill dates and retain the controller's default.
        }
      }
    }

    final queryActive = pageActive && _tab == ClassroomBorrowTab.query;
    final recordsActive = pageActive && _tab == ClassroomBorrowTab.records;

    final prevQuery = _boundQueryController;
    if (!identical(prevQuery, nextQuery)) {
      if (prevQuery != null) {
        prevQuery
          ..removeListener(_onControllerChanged)
          ..setPageActive(false);
      }
      _boundQueryController = nextQuery;
      if (nextQuery != null) {
        nextQuery.addListener(_onControllerChanged);
      }
      if (_querySearch.isNotEmpty) {
        _querySearch = '';
        _searchResetEpoch++;
      }
      changed = true;
    }
    if (nextQuery != null && nextQuery.state.pageActive != queryActive) {
      nextQuery.setPageActive(queryActive);
      changed = true;
    }
    if (nextQuery != null && _pendingAiPrefill != null) {
      _applyPendingAiPrefill(nextQuery);
    }

    final prevRecords = _boundRecordsController;
    if (!identical(prevRecords, nextRecords)) {
      if (prevRecords != null) {
        prevRecords
          ..removeListener(_onControllerChanged)
          ..setPageActive(false);
      }
      _boundRecordsController = nextRecords;
      if (nextRecords != null) {
        nextRecords.addListener(_onControllerChanged);
      }
      if (_recordsSearch.isNotEmpty) {
        _recordsSearch = '';
        _searchResetEpoch++;
      }
      changed = true;
    }
    if (nextRecords != null && nextRecords.state.pageActive != recordsActive) {
      nextRecords.setPageActive(recordsActive);
      changed = true;
    }

    if (changed && mounted) {
      setState(() {});
    }
  }

  void _applyPendingAiPrefill(ClassroomQueryController controller) {
    final prefill = _pendingAiPrefill;
    if (prefill == null) {
      return;
    }
    final s = controller.state;
    if (s.filterError != null || s.buildingError != null) {
      _pendingAiPrefill = null;
      return;
    }
    if (!s.filtersReady ||
        !s.buildingsReady ||
        s.busy ||
        s.buildingBusy ||
        !s.pageActive) {
      return;
    }
    _pendingAiPrefill = null;

    final dateText = prefill.date?.trim();
    if (dateText != null && dateText.isNotEmpty) {
      try {
        controller.selectDate(WeekDate.parse(dateText));
      } on FormatException {
        // Ignore invalid prefill dates and retain the controller's default.
      }
    }

    if (s.nodes.isNotEmpty) {
      final minNode = s.nodes.first;
      final maxNode = s.nodes.last;
      if (prefill.startPeriod != null) {
        final targetStart = prefill.startPeriod!.clamp(minNode, maxNode);
        controller.selectStart(targetStart, true);
      }
      if (prefill.endPeriod != null) {
        final floorNode =
            prefill.startPeriod?.clamp(minNode, maxNode) ??
            controller.state.start;
        final targetEnd = prefill.endPeriod!.clamp(floorNode, maxNode);
        controller.selectEnd(targetEnd, true);
      }
    }

    final kw = prefill.buildingKeyword?.trim();
    if (kw != null && kw.isNotEmpty && s.buildings.isNotEmpty) {
      final lower = kw.toLowerCase();
      for (final choice in s.buildings) {
        if (choice.label.toLowerCase().contains(lower)) {
          controller.selectBuilding(choice);
          break;
        }
      }
    }

    if (controller.state.canQuery) {
      controller.runQuery();
    }
  }

  void _selectTab(ClassroomBorrowTab nextTab) {
    if (_tab == nextTab) {
      return;
    }
    setState(() {
      _tab = nextTab;
      _querySearch = '';
      _recordsSearch = '';
      _searchResetEpoch++;
    });
    final webLoginOpen =
        ref.read(appStateProvider).value?.webLoginOpen ?? false;
    final pageActive = _computePageActive(context, webLoginOpen);
    _syncControllers(
      ref.read(classroomQueryControllerProvider).value,
      ref.read(borrowRecordsControllerProvider).value,
      pageActive,
    );
  }

  void _clearRecordsSearch() {
    if (_recordsSearch.isEmpty) {
      return;
    }
    setState(() {
      _recordsSearch = '';
      _searchResetEpoch++;
    });
  }

  Future<void> _pushChildPage(Widget page) async {
    if (_childPageOpen) {
      return;
    }
    setState(() => _childPageOpen = true);
    _boundQueryController?.setPageActive(false);
    _boundRecordsController?.setPageActive(false);
    try {
      await BaseNavigator.push<void>(context, page);
    } finally {
      if (mounted) {
        setState(() => _childPageOpen = false);
        final webLoginOpen =
            ref.read(appStateProvider).value?.webLoginOpen ?? false;
        _syncControllers(
          ref.read(classroomQueryControllerProvider).value,
          ref.read(borrowRecordsControllerProvider).value,
          _computePageActive(context, webLoginOpen),
        );
      }
    }
  }

  Future<void> _openBorrowFlow(
    ClassroomQueryController controller,
    AvailableClassroom room,
    ClassroomQuerySnapshot applied,
  ) async {
    if (applied.quickMode != null) {
      final confirmed = await showSheet<({int start, int end})>(
        context: context,
        props: const SheetProps(detents: [0.75, 0.9]),
        builder: (_) => _ConfirmBorrowPeriodsSheet(
          applied: applied,
          nodes: controller.state.nodes,
        ),
      );
      if (confirmed == null || !mounted) {
        return;
      }
      await _pushChildPage(
        BorrowApplicationView(
          selection: BorrowRoomSelection(
            roomId: room.id,
            name: room.name,
            building: room.building,
            capacity: room.capacity,
            number: room.number,
            date: applied.date,
            start: confirmed.start,
            end: confirmed.end,
            campus: room.campus,
          ),
        ),
      );
      return;
    }

    await _pushChildPage(
      BorrowApplicationView(
        selection: BorrowRoomSelection(
          roomId: room.id,
          name: room.name,
          building: room.building,
          capacity: room.capacity,
          number: room.number,
          date: applied.date,
          start: applied.start,
          end: applied.end,
          campus: room.campus,
        ),
      ),
    );
  }

  Future<void> _openDatePicker(
    BuildContext context,
    ClassroomQueryController controller,
  ) async {
    final picked = await showSheet<WeekDate>(
      context: context,
      props: const SheetProps(detents: [0.82, 0.92]),
      builder: (_) => _ClassroomDatePickerSheet(
        initialDate: controller.state.date,
        endDate: controller.state.endDate,
      ),
    );
    if (picked != null && mounted) {
      controller.selectDate(picked);
    }
  }

  Future<void> _openPeriodPicker(
    BuildContext context,
    ClassroomQueryController controller,
  ) async {
    final picked = await showSheet<({int start, int end})>(
      context: context,
      props: const SheetProps(detents: [0.68, 0.85]),
      builder: (_) => _ClassroomPeriodPickerSheet(
        initialStart: controller.state.start,
        initialEnd: controller.state.end,
        nodes: controller.state.nodes,
      ),
    );
    if (picked != null && mounted) {
      controller.selectStart(picked.start, true);
      controller.selectEnd(picked.end, true);
    }
  }

  Future<void> _openMoreFilters(
    BuildContext context,
    ClassroomQueryController controller,
  ) {
    return showSheet<void>(
      context: context,
      builder: (_) => _MoreFiltersSheet(
        controller: controller,
        onRelogin: () => openSchoolWebLogin(ref),
      ),
    );
  }

  Future<void> _openRoomDetail(
    BuildContext context, {
    required AvailableClassroom room,
    required ClassroomQuerySnapshot? applied,
    required int cachedAt,
    required int queriedAt,
  }) {
    return showSheet<void>(
      context: context,
      builder: (_) => _ClassroomDetailSheet(
        room: room,
        applied: applied,
        cachedAt: cachedAt,
        queriedAt: queriedAt,
      ),
    );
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
          if (_tab == ClassroomBorrowTab.query) {
            final controller = _boundQueryController;
            if (controller != null &&
                controller.state.authFailure &&
                !controller.state.busy) {
              if (controller.state.filterError != null) {
                controller.reloadFilters();
              } else if (controller.state.buildingError != null) {
                controller.reloadBuildings();
              } else {
                controller.runQuery();
              }
            }
          } else {
            final controller = _boundRecordsController;
            if (controller != null &&
                controller.state.authFailure &&
                !controller.state.busy) {
              controller.refresh();
            }
          }
        }
      },
    );

    final queryControllerAsync = ref.watch(classroomQueryControllerProvider);
    final recordsControllerAsync = ref.watch(borrowRecordsControllerProvider);
    final (webLoginOpen, requiresLogin, borrowPending) = ref.watch(
      appStateProvider.select(
        (s) => (
          s.value?.webLoginOpen ?? false,
          s.value?.requiresLogin ?? false,
          s.value?.borrowSubmissionPending ?? false,
        ),
      ),
    );
    final pageActive = _computePageActive(context, webLoginOpen);
    final queryController = queryControllerAsync.value;
    final recordsController = recordsControllerAsync.value;
    final aiPrefill = ref.watch(aiClassroomPrefillProvider);
    final desiredQueryActive = pageActive && _tab == ClassroomBorrowTab.query;
    final desiredRecordsActive =
        pageActive && _tab == ClassroomBorrowTab.records;

    if (aiPrefill != null ||
        !identical(_boundQueryController, queryController) ||
        !identical(_boundRecordsController, recordsController) ||
        (queryController != null &&
            queryController.state.pageActive != desiredQueryActive) ||
        (recordsController != null &&
            recordsController.state.pageActive != desiredRecordsActive)) {
      _scheduleSync();
    }

    final bottomBar = _ClassroomBorrowBottomBar(
      key: _bottomBarKey,
      tab: _tab,
      showPendingDot: borrowPending,
      onSelect: _selectTab,
    );

    if (_tab == ClassroomBorrowTab.records) {
      if (recordsControllerAsync.hasError) {
        return PageScaffold(
          title: l10n.featureTabMyBorrowings,
          foot: bottomBar,
          footInset: _ClassroomBorrowBottomBar.inset,
          body: Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.only(
                top: context.contentTopPadding,
                bottom: context.bottomInset,
              ),
              child: NullStatus(
                label: l10n.classroomRestoreFailed,
                illustration: const FeatureIllustration(
                  HatuGlyphs.calendarCheck,
                  isError: true,
                ),
              ),
            ),
          ),
        );
      }

      if (recordsControllerAsync.isLoading || recordsController == null) {
        return PageScaffold(
          title: l10n.featureTabMyBorrowings,
          isLoading: true,
          foot: bottomBar,
          footInset: _ClassroomBorrowBottomBar.inset,
          body: const Center(child: ActivityIndicator()),
        );
      }

      final recordsState = recordsController.state;
      final recordsBusy = recordsState.busy;
      final recordsSourceTime = formatBorrowRecordsSourceTime(
        l10n,
        recordsState,
      );

      return PageScaffold(
        key: ValueKey((_tab, recordsController, _searchResetEpoch)),
        title: l10n.featureTabMyBorrowings,
        subtitle: recordsSourceTime,
        isLoading: recordsBusy,
        searchState: AppBarSearchState(
          hintText: l10n.borrowRecordsSearchHint,
          onSearch: (value) => setState(() => _recordsSearch = value),
        ),
        iconActions: [
          IconButtonData(
            glyph: AppGlyphs.refresh,
            tooltip: recordsBusy
                ? l10n.borrowRecordsSyncing
                : l10n.borrowRecordsSyncAction,
            isLoading: recordsBusy,
            onPressed: recordsController.refresh,
          ),
        ],
        foot: bottomBar,
        footInset: _ClassroomBorrowBottomBar.inset,
        body: Builder(
          builder: (context) => BorrowRecordsTabBody(
            controller: recordsController,
            requiresLogin: requiresLogin,
            searchQuery: _recordsSearch,
            sourceTime: recordsSourceTime,
            onClearSearch: _clearRecordsSearch,
            onRelogin: () => openSchoolWebLogin(ref),
          ),
        ),
      );
    }

    if (queryControllerAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryClassrooms,
        foot: bottomBar,
        footInset: _ClassroomBorrowBottomBar.inset,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.classroomRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.doorOpen,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    if (queryControllerAsync.isLoading || queryController == null) {
      return PageScaffold(
        title: l10n.featureEntryClassrooms,
        isLoading: true,
        foot: bottomBar,
        footInset: _ClassroomBorrowBottomBar.inset,
        body: const Center(child: ActivityIndicator()),
      );
    }

    final state = queryController.state;
    final loading = state.busy || (state.applied == null && state.buildingBusy);
    final applied = state.applied;
    final timestamp = state.cachedAt > 0 ? state.cachedAt : state.queriedAt;
    final sourceTime = applied != null && timestamp > 0
        ? l10n.featureSourceTimeTemplate(
            state.cachedAt > 0
                ? l10n.coreHeaderSourceCache
                : l10n.classroomSourceRealtime,
            classroomReadingTime(timestamp, unreadLabel: l10n.classroomUnread),
          )
        : null;

    return PageScaffold(
      key: ValueKey((_tab, queryController, _searchResetEpoch)),
      title: l10n.featureEntryClassrooms,
      subtitle: sourceTime,
      isLoading: loading,
      searchState: AppBarSearchState(
        hintText: l10n.classroomSearchHint,
        onSearch: (value) => setState(() => _querySearch = value),
      ),
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.refresh,
          tooltip: loading ? l10n.coreSyncRunning : l10n.featureSyncClassrooms,
          isLoading: loading,
          onPressed: () {
            if (state.filterError != null) {
              queryController.reloadFilters();
            } else if (state.buildingError != null) {
              queryController.reloadBuildings();
            } else if (state.canQuery) {
              queryController.runQuery();
            }
          },
        ),
      ],
      foot: bottomBar,
      footInset: _ClassroomBorrowBottomBar.inset,
      body: Builder(
        builder: (context) => _buildQueryBody(
          context,
          controller: queryController,
          state: state,
          requiresLogin: requiresLogin,
        ),
      ),
    );
  }

  Widget _buildQueryBody(
    BuildContext context, {
    required ClassroomQueryController controller,
    required ClassroomQueryState state,
    required bool requiresLogin,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final applied = state.applied;
    final authFailure = state.authFailure || requiresLogin;
    final filterErrorText = classroomFilterMessage(state.filterError, l10n);
    final buildingErrorText = classroomBuildingMessage(
      state.buildingError,
      l10n,
    );
    final queryErrorText = state.error is ClassroomDateOutOfRange
        ? null
        : classroomQueryMessage(state.error, l10n);

    if (applied == null &&
        !state.filtersReady &&
        filterErrorText == null &&
        buildingErrorText == null &&
        queryErrorText == null &&
        (state.busy || state.buildingBusy)) {
      return const Center(child: ActivityIndicator());
    }

    final matching = _matchingFor(state.rooms);
    final today = WeekDate.today();
    final quickEntries = <(String, String, (int, int))>[
      ('M', l10n.classroomQuickMorning, (1, 4)),
      ('A', l10n.classroomQuickAfternoon, (5, 8)),
      ('E', l10n.classroomQuickEvening, (9, 99)),
      ('allday', l10n.classroomQuickAllday, (1, 99)),
    ];
    final dateLabel = _compactDateLabel(state.date, today);
    final periodLabel = state.quickMode != null
        ? l10n.classroomQuickPeriodCompactTemplate(
            _quickModeLabel(l10n, state.quickMode!),
            state.start,
            state.end,
          )
        : l10n.classroomPeriodRangeTemplate(state.start, state.end);
    final filterSummary = _compactFiltersBadge(l10n, state);
    final timestamp = state.cachedAt > 0 ? state.cachedAt : state.queriedAt;
    final compactSourceClock = applied != null && timestamp > 0
        ? _formatCompactSourceClock(
            l10n,
            timestamp: timestamp,
            fromCache: state.cachedAt > 0,
          )
        : null;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      radius: AppCorner.lg,
                      inert: true,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              spacing: 8,
                              children: [
                                for (final (mode, label, range) in quickEntries)
                                  Chip(
                                    label: label,
                                    selected: state.quickMode == mode,
                                    onPressed:
                                        !state.busy &&
                                            state.nodes.any(
                                              (node) =>
                                                  node >= range.$1 &&
                                                  node <= range.$2,
                                            )
                                        ? () {
                                            controller.applyQuickMode(
                                              mode,
                                              range,
                                            );
                                            controller.runQuery();
                                          }
                                        : null,
                                  ),
                              ],
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            spacing: 8,
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _FilterPillButton(
                                      glyph: HatuGlyphs.calendarDays,
                                      label: dateLabel,
                                      semanticsLabel:
                                          '${l10n.classroomDateLabel} ${state.date.date}',
                                      onPressed: state.busy
                                          ? null
                                          : () => unawaited(
                                              _openDatePicker(
                                                context,
                                                controller,
                                              ),
                                            ),
                                    ),
                                    _FilterPillButton(
                                      glyph: AppGlyphs.clock,
                                      label: periodLabel,
                                      semanticsLabel:
                                          '${l10n.classroomStartPeriod} $periodLabel',
                                      onPressed:
                                          state.busy || state.nodes.isEmpty
                                          ? null
                                          : () => unawaited(
                                              _openPeriodPicker(
                                                context,
                                                controller,
                                              ),
                                            ),
                                    ),
                                    _FilterPillButton(
                                      glyph: AppGlyphs.sliders,
                                      label: filterSummary.label,
                                      semanticsLabel: l10n.classroomMoreFilters,
                                      highlighted: filterSummary.active,
                                      onPressed: state.busy
                                          ? null
                                          : () => unawaited(
                                              _openMoreFilters(
                                                context,
                                                controller,
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                              Semantics(
                                button: true,
                                label: state.busy
                                    ? l10n.classroomQueryRunningSemantics
                                    : l10n.classroomQuerySemantics,
                                child: FilledButton(
                                  onPressed: state.canQuery
                                      ? controller.runQuery
                                      : null,
                                  child: Text(
                                    state.busy
                                        ? l10n.classroomQueryRunning
                                        : l10n.classroomQueryAction,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!state.dateValid)
                            Text(
                              l10n.classroomDateOutOfRange,
                              style: AppTextStyle.footnote
                                  .of(context, emphasized: true)
                                  .copyWith(color: colorScheme.warning),
                            )
                          else if (applied != null && state.draft != applied)
                            Text(
                              l10n.classroomDraftModifiedHint,
                              style: AppTextStyle.footnote
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                        ],
                      ),
                    ),
                    if (authFailure) ...[
                      const SizedBox(height: 10),
                      _ClassroomErrorCard(
                        message: l10n.schoolErrorSessionExpired,
                        authFailure: true,
                        retryLabel: l10n.classroomReloadFilters,
                        disabled: state.busy || state.buildingBusy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: () {
                          controller.reloadFilters();
                          controller.reloadBuildings();
                        },
                      ),
                    ],
                    if (!authFailure && filterErrorText != null) ...[
                      const SizedBox(height: 10),
                      _ClassroomErrorCard(
                        message: filterErrorText,
                        authFailure: authFailure,
                        retryLabel: l10n.classroomReloadFilters,
                        disabled: state.busy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: controller.reloadFilters,
                      ),
                    ],
                    if (!authFailure && buildingErrorText != null) ...[
                      const SizedBox(height: 10),
                      _ClassroomErrorCard(
                        message: buildingErrorText,
                        authFailure: authFailure,
                        retryLabel: l10n.classroomReloadBuildings,
                        disabled: state.buildingBusy || state.busy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: controller.reloadBuildings,
                      ),
                    ],
                    if (!authFailure && queryErrorText != null) ...[
                      const SizedBox(height: 10),
                      FeatureStatusCard(
                        message: queryErrorText,
                        hint: state.rooms.isNotEmpty
                            ? l10n.featureFailedKeepPrevious
                            : null,
                        authFailure: authFailure,
                        loading: state.busy,
                        onRelogin: () => openSchoolWebLogin(ref),
                        onRetry: state.canQuery ? controller.runQuery : null,
                      ),
                    ],
                    if (applied != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 0, 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                compactSourceClock == null
                                    ? (_querySearch.trim().isEmpty
                                          ? l10n.classroomAppliedTotalTemplate(
                                              state.rooms.length,
                                            )
                                          : l10n.classroomAppliedCountTemplate(
                                              matching.length,
                                              state.rooms.length,
                                            ))
                                    : '${_querySearch.trim().isEmpty ? l10n.classroomAppliedTotalTemplate(state.rooms.length) : l10n.classroomAppliedCountTemplate(matching.length, state.rooms.length)} · $compactSourceClock',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.footnote
                                    .of(context)
                                    .toTabular
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.classroomAvailabilityNotice,
                              onPressed: () => showAppToast(
                                context,
                                l10n.classroomAvailabilityNotice,
                              ),
                              icon: GlyphIcon(
                                AppGlyphs.info,
                                size: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (!state.busy &&
                        !state.buildingBusy &&
                        filterErrorText == null &&
                        buildingErrorText == null &&
                        queryErrorText == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                        child: Text(
                          l10n.classroomPromptBeforeQuery,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                    if (state.busy && state.rooms.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: ActivityIndicator()),
                      )
                    else if (state.searched &&
                        !state.busy &&
                        state.error == null &&
                        state.rooms.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: applied != null
                              ? l10n.classroomEmptyForScopeTemplate(
                                  _formatDateSpan(l10n, applied),
                                )
                              : l10n.classroomEmpty,
                          illustration: const FeatureIllustration(
                            HatuGlyphs.doorOpen,
                          ),
                        ),
                      )
                    else if (state.searched &&
                        state.rooms.isNotEmpty &&
                        matching.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: NullStatus(
                          label: l10n.classroomSearchEmpty,
                          illustration: Illustration.search,
                        ),
                      ),
                  ],
                ),
              ),
              if (matching.isNotEmpty)
                SliverList.separated(
                  itemCount: matching.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final room = matching[i];
                    return _ClassroomResultCard(
                      key: ValueKey('room:${room.id}:${room.number}:$i'),
                      room: room,
                      canBorrow:
                          room.id.trim().isNotEmpty &&
                          applied != null &&
                          applied.canBorrowOn(today, endDate: state.endDate),
                      missingRoomId: room.id.trim().isEmpty,
                      onBorrow: applied == null
                          ? null
                          : () => unawaited(
                              _openBorrowFlow(controller, room, applied),
                            ),
                      onDetails: () => unawaited(
                        _openRoomDetail(
                          context,
                          room: room,
                          applied: applied,
                          cachedAt: state.cachedAt,
                          queriedAt: state.queriedAt,
                        ),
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

const _schoolNamePrefix = '湖南应用技术学院';

String _stripLeadingSeparators(String text) =>
    text.replaceFirst(RegExp(r'^[\s\-/／·]+'), '').trim();

String _stripPrefixIfRemainder(String text, String prefix) {
  if (prefix.isEmpty || !text.startsWith(prefix)) {
    return text;
  }
  final rest = _stripLeadingSeparators(text.substring(prefix.length));
  return rest.isEmpty ? text : rest;
}

({String title, String subtitle}) _formatClassroomDisplay(
  AvailableClassroom room,
  AppLocalizations l10n,
) {
  final rawCampus = room.campus.trim();
  final rawBuilding = room.building.trim();
  final rawName = room.name.trim();

  final cleanCampus = _stripPrefixIfRemainder(rawCampus, _schoolNamePrefix);
  var cleanBuilding = rawBuilding;
  cleanBuilding = _stripPrefixIfRemainder(cleanBuilding, rawCampus);
  cleanBuilding = _stripPrefixIfRemainder(cleanBuilding, _schoolNamePrefix);
  cleanBuilding = _stripPrefixIfRemainder(cleanBuilding, cleanCampus);

  final title = rawName.isNotEmpty
      ? rawName
      : [
          cleanCampus,
          cleanBuilding,
        ].where((part) => part.isNotEmpty).join(' · ').isNotEmpty
      ? [
          cleanCampus,
          cleanBuilding,
        ].where((part) => part.isNotEmpty).join(' · ')
      : l10n.classroomLocationMissing;

  final metaParts = <String>[
    if (cleanCampus.isNotEmpty && cleanCampus != title) cleanCampus,
    if (cleanBuilding.isNotEmpty &&
        cleanBuilding != title &&
        cleanBuilding != cleanCampus)
      cleanBuilding,
    if (room.capacity.trim().isNotEmpty)
      l10n.classroomSeatCompactTemplate(room.capacity.trim()),
    if (room.number.trim().isNotEmpty)
      l10n.classroomNumberTemplate(room.number.trim()),
  ];
  return (title: title, subtitle: metaParts.join(' · '));
}

String _compactDateLabel(WeekDate date, WeekDate today) {
  if (date.date.length >= 10 &&
      date.date.substring(0, 4) == today.date.substring(0, 4)) {
    return date.date.substring(5);
  }
  return date.date;
}

String _formatCompactSourceClock(
  AppLocalizations l10n, {
  required int timestamp,
  required bool fromCache,
}) {
  final clock = _shortClockFormat.format(
    shanghaiTime(DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true)),
  );
  final prefix = fromCache
      ? l10n.coreHeaderSourceCacheShort
      : l10n.classroomSourceRealtimeShort;
  return '$prefix $clock';
}

({String label, bool active}) _compactFiltersBadge(
  AppLocalizations l10n,
  ClassroomQueryState state,
) {
  final activeLabels = <String>[
    if (state.campus.id.trim().isNotEmpty)
      _stripPrefixIfRemainder(state.campus.label.trim(), _schoolNamePrefix),
    if (state.building.id.trim().isNotEmpty)
      _stripPrefixIfRemainder(
        _stripPrefixIfRemainder(
          state.building.label.trim(),
          state.campus.label.trim(),
        ),
        _schoolNamePrefix,
      ),
    if (state.roomType.id.trim().isNotEmpty) state.roomType.label.trim(),
  ].where((item) => item.isNotEmpty).toList();
  if (activeLabels.isEmpty) {
    return (label: l10n.classroomFilterBadge, active: false);
  }
  if (activeLabels.length == 1) {
    return (label: activeLabels.first, active: true);
  }
  return (
    label: l10n.classroomFilterBadgeActiveTemplate(activeLabels.length),
    active: true,
  );
}

String _choiceLabel(AppLocalizations l10n, ClassroomChoice choice) =>
    choice.id.trim().isEmpty || choice.label.trim().isEmpty
    ? l10n.classroomAllChoice
    : choice.label;

String _quickModeLabel(AppLocalizations l10n, String mode) => switch (mode) {
  'M' => l10n.classroomQuickMorning,
  'A' => l10n.classroomQuickAfternoon,
  'E' => l10n.classroomQuickEvening,
  'allday' => l10n.classroomQuickAllday,
  _ => mode,
};

String _formatDateSpan(AppLocalizations l10n, ClassroomQuerySnapshot snapshot) {
  final span = snapshot.quickMode == null
      ? l10n.classroomPeriodRangeTemplate(snapshot.start, snapshot.end)
      : l10n.classroomQuickScopeTemplate(
          _quickModeLabel(l10n, snapshot.quickMode!),
          snapshot.start,
          snapshot.end,
        );
  return '${snapshot.date.date} · $span';
}

String _formatAppliedScope(
  AppLocalizations l10n,
  ClassroomQuerySnapshot snapshot,
) {
  final parts = <String>[
    _formatDateSpan(l10n, snapshot),
    if (snapshot.campus.id.trim().isNotEmpty)
      _choiceLabel(l10n, snapshot.campus),
    if (snapshot.building.id.trim().isNotEmpty)
      _choiceLabel(l10n, snapshot.building),
    if (snapshot.quickMode == null && snapshot.roomType.id.trim().isNotEmpty)
      _choiceLabel(l10n, snapshot.roomType),
  ];
  return parts.join(' · ');
}

class _FilterPillButton extends StatelessWidget {
  const _FilterPillButton({
    required this.glyph,
    required this.label,
    required this.semanticsLabel,
    required this.onPressed,
    this.highlighted = false,
  });

  final Glyph glyph;
  final String label;
  final String semanticsLabel;
  final VoidCallback? onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final fill = highlighted
        ? colorScheme.primary.withValues(alpha: 0.14)
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.7);
    final fg = highlighted ? colorScheme.primary : colorScheme.onSurface;
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: PressSurface(
        fill: fill,
        shape: AppShape.full,
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              GlyphIcon(glyph, size: 14, color: fg),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 136),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: highlighted)
                      .toTabular
                      .copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassroomBorrowBottomBar extends StatelessWidget {
  const _ClassroomBorrowBottomBar({
    super.key,
    required this.tab,
    required this.showPendingDot,
    required this.onSelect,
  });

  static const double inset = 76;

  final ClassroomBorrowTab tab;
  final bool showPendingDot;
  final ValueChanged<ClassroomBorrowTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final items = <(ClassroomBorrowTab, Glyph, String, bool)>[
      (
        ClassroomBorrowTab.query,
        HatuGlyphs.doorOpen,
        l10n.featureEntryClassrooms,
        false,
      ),
      (
        ClassroomBorrowTab.records,
        HatuGlyphs.calendarCheck,
        l10n.featureTabMyBorrowings,
        showPendingDot,
      ),
    ];
    final selectedIndex = items.indexWhere((item) => item.$1 == tab);
    final slideDuration = context.motionDuration(
      const Duration(milliseconds: 250),
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: SizedBox(
          height: 50,
          child: LiquidGlassCapsule(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Stack(
                children: [
                  if (selectedIndex >= 0)
                    TweenAnimationBuilder<Rect?>(
                      tween: RectTween(
                        end: Rect.fromLTWH(
                          selectedIndex / items.length,
                          0,
                          1 / items.length,
                          1,
                        ),
                      ),
                      duration: slideDuration,
                      curve: Curves.easeOutCubic,
                      builder: (context, span, child) => Align(
                        alignment: AlignmentDirectional(
                          span!.width < 1
                              ? 2 * span.left / (1 - span.width) - 1
                              : 0,
                          0,
                        ),
                        child: FractionallySizedBox(
                          widthFactor: span.width,
                          heightFactor: 1,
                          child: child,
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colorScheme.primary,
                          shape: AppShape.full,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      for (final (option, glyph, label, hasDot) in items)
                        Expanded(
                          child: PressSurface(
                            fill: Colors.transparent,
                            shape: AppShape.full,
                            look: option == tab
                                ? PressLook.none
                                : PressLook.ink,
                            ringStandsOff: option == tab,
                            selected: option == tab,
                            childFills: true,
                            onPressed: option == tab
                                ? () {}
                                : () => onSelect(option),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 6,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        GlyphIcon(
                                          glyph,
                                          size: 16,
                                          color: option == tab
                                              ? colorScheme.onPrimary
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                        if (hasDot)
                                          PositionedDirectional(
                                            top: -2,
                                            end: -4,
                                            child: Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: option == tab
                                                    ? colorScheme.onPrimary
                                                    : colorScheme.error,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    Flexible(
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyle.subheadline
                                            .of(
                                              context,
                                              emphasized: option == tab,
                                            )
                                            .copyWith(
                                              color: option == tab
                                                  ? colorScheme.onPrimary
                                                  : colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClassroomErrorCard extends StatelessWidget {
  const _ClassroomErrorCard({
    required this.message,
    required this.authFailure,
    required this.retryLabel,
    required this.disabled,
    required this.onRelogin,
    required this.onRetry,
  });

  final String message;
  final bool authFailure;
  final String retryLabel;
  final bool disabled;
  final VoidCallback onRelogin;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final tone = authFailure ? colorScheme.warning : colorScheme.error;
    final glyph = authFailure ? AppGlyphs.warning : AppGlyphs.error;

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
                  child: GlyphIcon(glyph, size: 18, color: tone),
                ),
                Expanded(
                  child: Text(
                    message,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: tone),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (authFailure)
                  FilledButton(
                    style: ButtonStyle.from(minimumSize: const Size(48, 48)),
                    onPressed: onRelogin,
                    child: Text(l10n.coreActionRelogin),
                  ),
                if (authFailure)
                  TextButton(
                    key: ValueKey(disabled),
                    style: ButtonStyle.from(minimumSize: const Size(48, 48)),
                    onPressed: disabled ? null : onRetry,
                    child: Text(retryLabel),
                  )
                else
                  FilledButton(
                    onPressed: disabled ? null : onRetry,
                    child: Text(retryLabel),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ClassroomResultCard extends StatelessWidget {
  const _ClassroomResultCard({
    super.key,
    required this.room,
    required this.canBorrow,
    required this.missingRoomId,
    required this.onBorrow,
    required this.onDetails,
  });

  final AvailableClassroom room;
  final bool canBorrow;
  final bool missingRoomId;
  final VoidCallback? onBorrow;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final display = _formatClassroomDisplay(room, l10n);

    return Card(
      radius: AppCorner.lg,
      onPressed: onDetails,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  display.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.headline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                if (display.subtitle.isNotEmpty)
                  Text(
                    display.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.footnote
                        .of(context)
                        .toTabular
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                if (missingRoomId)
                  Text(
                    l10n.classroomMissingRoomIdHint,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          FilledButton(
            onPressed: canBorrow ? onBorrow : null,
            child: Text(l10n.classroomActionBorrow),
          ),
        ],
      ),
    );
  }
}

class _ClassroomPeriodPickerSheet extends StatefulWidget {
  const _ClassroomPeriodPickerSheet({
    required this.initialStart,
    required this.initialEnd,
    required this.nodes,
  });

  final int initialStart;
  final int initialEnd;
  final List<int> nodes;

  @override
  State<_ClassroomPeriodPickerSheet> createState() =>
      _ClassroomPeriodPickerSheetState();
}

class _ClassroomPeriodPickerSheetState
    extends State<_ClassroomPeriodPickerSheet> {
  late int _start;
  late int _end;

  @override
  void initState() {
    super.initState();
    if (widget.nodes.isNotEmpty) {
      _start = widget.nodes.contains(widget.initialStart)
          ? widget.initialStart
          : widget.nodes.first;
      final ends = widget.nodes.where((n) => n >= _start).toList();
      _end = ends.contains(widget.initialEnd) ? widget.initialEnd : ends.first;
    } else {
      _start = widget.initialStart;
      _end = widget.initialEnd < _start ? _start : widget.initialEnd;
    }
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final endCandidates = widget.nodes.where((n) => n >= _start).toList();

    return PageScaffold(
      title: l10n.classroomDraftSection,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                l10n.classroomPeriodSpanCaptionTemplate(
                  _two(_start),
                  _two(_end),
                ),
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .toTabular
                    .copyWith(color: colorScheme.onSurface),
              ),
              Text(
                l10n.classroomStartPeriod,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final node in widget.nodes)
                    Chip(
                      label: _two(node),
                      selected: _start == node,
                      onPressed: () {
                        setState(() {
                          _start = node;
                          if (_end < node) {
                            _end = node;
                          }
                        });
                      },
                    ),
                ],
              ),
              Text(
                l10n.classroomEndPeriod,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final node in endCandidates)
                    Chip(
                      label: _two(node),
                      selected: _end == node,
                      onPressed: () => setState(() => _end = node),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FilledButton(
                onPressed: widget.nodes.isEmpty
                    ? null
                    : () =>
                          Navigator.of(context).pop((start: _start, end: _end)),
                child: Text(l10n.actionConfirm),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreFiltersSheet extends StatelessWidget {
  const _MoreFiltersSheet({required this.controller, required this.onRelogin});

  final ClassroomQueryController controller;
  final VoidCallback onRelogin;

  ClassroomChoice _resolveChoice(List<ClassroomChoice> list, String id) {
    if (id.isEmpty) {
      return ClassroomChoice.all;
    }
    for (final item in list) {
      if (item.id == id) {
        return item;
      }
    }
    return ClassroomChoice.all;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final campusOptions = <String, String>{
          '': l10n.classroomAllChoice,
          for (final campus in state.campuses) campus.id: campus.label,
        };
        final buildingOptions = <String, String>{
          '': l10n.classroomAllChoice,
          for (final building in state.buildings) building.id: building.label,
        };
        final typeOptions = <String, String>{
          '': l10n.classroomAllChoice,
          for (final type in state.roomTypes) type.id: type.label,
        };
        final buildingError = classroomBuildingMessage(
          state.buildingError,
          l10n,
        );

        return PageScaffold(
          title: l10n.classroomMoreFilters,
          body: Builder(
            builder: (context) => SingleChildScrollView(
              padding: context.listInsets.page(
                top: context.contentTopPadding,
                bottom: 20 + context.bottomInset,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  generateGroup([
                    FeatureChoiceRow<String>(
                      title: l10n.classroomCampusLabel,
                      glyph: HatuGlyphs.mapPin,
                      value: state.campus.id,
                      options: campusOptions,
                      onSelect: (id) => controller.selectCampus(
                        _resolveChoice(state.campuses, id),
                      ),
                    ),
                    if (state.buildingBusy)
                      DecorationListItem(
                        leading: const ActivityIndicator(size: 18),
                        title: Text(l10n.classroomBuildingLabel),
                        subtitle: Text(l10n.classroomBuildingLoading),
                      )
                    else
                      FeatureChoiceRow<String>(
                        title: l10n.classroomBuildingLabel,
                        glyph: HatuGlyphs.house,
                        value: state.building.id,
                        options: buildingOptions,
                        enabled: buildingError == null,
                        onSelect: (id) => controller.selectBuilding(
                          _resolveChoice(state.buildings, id),
                        ),
                      ),
                    FeatureChoiceRow<String>(
                      title: l10n.classroomRoomTypeLabel,
                      glyph: AppGlyphs.filter,
                      value: state.roomType.id,
                      options: typeOptions,
                      onSelect: (id) => controller.selectRoomType(
                        _resolveChoice(state.roomTypes, id),
                      ),
                    ),
                  ]),
                  if (buildingError != null)
                    _ClassroomErrorCard(
                      message: buildingError,
                      authFailure: state.authFailure,
                      retryLabel: l10n.classroomReloadBuildings,
                      disabled: state.buildingBusy,
                      onRelogin: onRelogin,
                      onRetry: controller.reloadBuildings,
                    ),
                  if (state.typeError)
                    Card(
                      radius: AppCorner.lg,
                      inert: true,
                      padding: figureCardPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 8,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: GlyphIcon(
                                  AppGlyphs.warning,
                                  size: 16,
                                  color: colorScheme.warning,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  l10n.classroomRoomTypeLoadFailed,
                                  style: AppTextStyle.footnote
                                      .of(context, emphasized: true)
                                      .copyWith(color: colorScheme.warning),
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TonalButton(
                              size: TonalButtonSize.section,
                              label: l10n.classroomRoomTypeRetry,
                              onPressed: controller.reloadTypes,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ClassroomDetailSheet extends StatelessWidget {
  const _ClassroomDetailSheet({
    required this.room,
    required this.applied,
    required this.cachedAt,
    required this.queriedAt,
  });

  final AvailableClassroom room;
  final ClassroomQuerySnapshot? applied;
  final int cachedAt;
  final int queriedAt;

  String _orMissing(AppLocalizations l10n, String value) =>
      value.trim().isEmpty ? l10n.featureFieldNotProvided : value;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final timestamp = cachedAt > 0 ? cachedAt : queriedAt;
    final rows = <(String, String)>[
      (l10n.classroomFieldCampus, _orMissing(l10n, room.campus)),
      (l10n.classroomFieldBuilding, _orMissing(l10n, room.building)),
      (l10n.classroomFieldName, _orMissing(l10n, room.name)),
      (l10n.classroomFieldNumber, _orMissing(l10n, room.number)),
      (l10n.classroomFieldSeats, _orMissing(l10n, room.capacity)),
      (l10n.classroomFieldExamSeats, _orMissing(l10n, room.examCapacity)),
      if (applied != null)
        (l10n.classroomFieldAppliedScope, _formatAppliedScope(l10n, applied!)),
      (
        l10n.classroomFieldSource,
        cachedAt > 0
            ? l10n.coreHeaderSourceCache
            : l10n.classroomSourceRealtime,
      ),
      (
        l10n.classroomFieldDataTime,
        classroomReadingTime(timestamp, unreadLabel: l10n.classroomUnread),
      ),
    ];

    return PageScaffold(
      title: l10n.classroomDetailTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              generateGroup([
                for (final (label, value) in rows)
                  FeatureDetailRow(label: label, value: value),
              ]),
              ListFooter(text: l10n.classroomAvailabilityNotice, last: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmBorrowPeriodsSheet extends StatefulWidget {
  const _ConfirmBorrowPeriodsSheet({
    required this.applied,
    required this.nodes,
  });

  final ClassroomQuerySnapshot applied;
  final List<int> nodes;

  @override
  State<_ConfirmBorrowPeriodsSheet> createState() =>
      _ConfirmBorrowPeriodsSheetState();
}

class _ConfirmBorrowPeriodsSheetState
    extends State<_ConfirmBorrowPeriodsSheet> {
  late int _start;
  late int _end;

  @override
  void initState() {
    super.initState();
    final available = widget.nodes;
    if (available.isNotEmpty) {
      _start = available.contains(widget.applied.start)
          ? widget.applied.start
          : available.first;
      final endCandidates = available.where((node) => node >= _start).toList();
      _end = endCandidates.contains(widget.applied.end)
          ? widget.applied.end
          : endCandidates.last;
    } else {
      _start = widget.applied.start;
      _end = widget.applied.end < _start ? _start : widget.applied.end;
    }
  }

  String _two(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final endCandidates = widget.nodes.where((node) => node >= _start).toList();

    return PageScaffold(
      title: l10n.classroomConfirmPeriodsTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                l10n.classroomConfirmPeriodsNotice,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Text(
                l10n.classroomPeriodSpanCaptionTemplate(
                  _two(_start),
                  _two(_end),
                ),
                style: AppTextStyle.subheadline
                    .of(context, emphasized: true)
                    .toTabular
                    .copyWith(color: colorScheme.onSurface),
              ),
              Text(
                l10n.classroomStartPeriod,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final node in widget.nodes)
                    Chip(
                      label: _two(node),
                      selected: _start == node,
                      onPressed: () {
                        setState(() {
                          _start = node;
                          if (_end < node) {
                            _end = node;
                          }
                        });
                      },
                    ),
                ],
              ),
              Text(
                l10n.classroomEndPeriod,
                style: AppTextStyle.footnote
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final node in endCandidates)
                    Chip(
                      label: _two(node),
                      selected: _end == node,
                      onPressed: () => setState(() => _end = node),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FilledButton(
                onPressed: widget.nodes.isEmpty
                    ? null
                    : () =>
                          Navigator.of(context).pop((start: _start, end: _end)),
                child: Text(l10n.classroomConfirmPeriodsAction),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassroomDatePickerSheet extends StatefulWidget {
  const _ClassroomDatePickerSheet({
    required this.initialDate,
    required this.endDate,
  });

  final WeekDate initialDate;
  final WeekDate? endDate;

  @override
  State<_ClassroomDatePickerSheet> createState() =>
      _ClassroomDatePickerSheetState();
}

class _ClassroomDatePickerSheetState extends State<_ClassroomDatePickerSheet> {
  late final WeekDate _today = WeekDate.today();
  late final WeekDate _earliest;
  late final WeekDate _latest;
  late WeekDate _selected;
  late int _displayYear;
  late int _displayMonth;

  @override
  void initState() {
    super.initState();
    final todayYear = int.parse(widget.initialDate.date.substring(0, 4));
    final currentYear = int.parse(_today.date.substring(0, 4));
    final baseYear = todayYear < currentYear ? todayYear : currentYear;
    _earliest = WeekDate.parse('$baseYear-01-01');
    final maxCalendar = WeekDate.parse('${currentYear + 1}-12-31');
    final schoolEnd = widget.endDate;
    _latest = schoolEnd != null && schoolEnd.compareTo(maxCalendar) < 0
        ? schoolEnd
        : maxCalendar;
    _selected = widget.initialDate;
    _displayYear = int.parse(_selected.date.substring(0, 4));
    _displayMonth = int.parse(_selected.date.substring(5, 7));
  }

  bool _inRange(WeekDate day) =>
      day.compareTo(_earliest) >= 0 && day.compareTo(_latest) <= 0;

  bool get _canPrevMonth {
    final prevYear = _displayMonth == 1 ? _displayYear - 1 : _displayYear;
    final prevMonth = _displayMonth == 1 ? 12 : _displayMonth - 1;
    final lastDay = _daysInMonth(prevYear, prevMonth);
    final candidate = _dateOf(prevYear, prevMonth, lastDay);
    return candidate.compareTo(_earliest) >= 0;
  }

  bool get _canNextMonth {
    final nextYear = _displayMonth == 12 ? _displayYear + 1 : _displayYear;
    final nextMonth = _displayMonth == 12 ? 1 : _displayMonth + 1;
    final candidate = _dateOf(nextYear, nextMonth, 1);
    return candidate.compareTo(_latest) <= 0;
  }

  void _shiftMonth(int delta) {
    var year = _displayYear;
    var month = _displayMonth + delta;
    if (month < 1) {
      year--;
      month = 12;
    } else if (month > 12) {
      year++;
      month = 1;
    }
    setState(() {
      _displayYear = year;
      _displayMonth = month;
    });
  }

  void _pickQuickDate(WeekDate date) {
    setState(() {
      _selected = date;
      _displayYear = int.parse(date.date.substring(0, 4));
      _displayMonth = int.parse(date.date.substring(5, 7));
    });
  }

  static int _daysInMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  static WeekDate _dateOf(int year, int month, int day) {
    final mm = month.toString().padLeft(2, '0');
    final dd = day.toString().padLeft(2, '0');
    return WeekDate.parse('$year-$mm-$dd');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final weekdays = [
      l10n.coreWeekdayShort1,
      l10n.coreWeekdayShort2,
      l10n.coreWeekdayShort3,
      l10n.coreWeekdayShort4,
      l10n.coreWeekdayShort5,
      l10n.coreWeekdayShort6,
      l10n.coreWeekdayShort7,
    ];
    final firstDay = _dateOf(_displayYear, _displayMonth, 1);
    final leadingBlanks = firstDay.dayOfWeek - 1;
    final daysCount = _daysInMonth(_displayYear, _displayMonth);
    final totalCells = ((leadingBlanks + daysCount + 6) ~/ 7) * 7;
    final quickDates = <(String, WeekDate)>[
      (l10n.classroomDateToday, _today),
      (l10n.classroomDateTomorrow, _today.addDays(1)),
      (l10n.classroomDateAfterTomorrow, _today.addDays(2)),
    ];

    return PageScaffold(
      title: l10n.classroomDateSelectTitle,
      body: Builder(
        builder: (context) => SingleChildScrollView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (label, day) in quickDates)
                    Chip(
                      label: label,
                      selected: _selected == day,
                      onPressed: _inRange(day)
                          ? () => _pickQuickDate(day)
                          : null,
                    ),
                ],
              ),
              Card(
                radius: AppCorner.lg,
                inert: true,
                padding: figureCardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: l10n.classroomDatePrevMonth,
                          onPressed: _canPrevMonth
                              ? () => _shiftMonth(-1)
                              : null,
                          icon: const GlyphIcon(AppGlyphs.chevronBack),
                        ),
                        Expanded(
                          child: Text(
                            l10n.classroomDateMonthYearTemplate(
                              _displayYear,
                              _displayMonth,
                            ),
                            textAlign: TextAlign.center,
                            style: AppTextStyle.headline
                                .of(context)
                                .toTabular
                                .copyWith(color: colorScheme.onSurface),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.classroomDateNextMonth,
                          onPressed: _canNextMonth
                              ? () => _shiftMonth(1)
                              : null,
                          icon: const GlyphIcon(AppGlyphs.chevronForward),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        for (final dayLabel in weekdays)
                          Expanded(
                            child: Text(
                              dayLabel,
                              textAlign: TextAlign.center,
                              style: AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    for (var rowStart = 0; rowStart < totalCells; rowStart += 7)
                      Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: _buildDayCell(
                                context,
                                dayIndex: rowStart + col - leadingBlanks + 1,
                                daysCount: daysCount,
                              ),
                            ),
                        ],
                      ),
                    if (widget.endDate != null)
                      Text(
                        l10n.classroomDateRangeHintTemplate(
                          widget.endDate!.date,
                        ),
                        textAlign: TextAlign.center,
                        style: AppTextStyle.footnote
                            .of(context)
                            .toTabular
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: _inRange(_selected)
                    ? () => Navigator.of(context).pop(_selected)
                    : null,
                child: Text(l10n.classroomDateConfirm),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(
    BuildContext context, {
    required int dayIndex,
    required int daysCount,
  }) {
    if (dayIndex < 1 || dayIndex > daysCount) {
      return const SizedBox(height: 36);
    }
    final colorScheme = context.colorScheme;
    final date = _dateOf(_displayYear, _displayMonth, dayIndex);
    final enabled = _inRange(date);
    final selected = _selected == date;
    final isToday = _today == date;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      child: SizedBox(
        height: 36,
        child: PressSurface(
          fill: selected ? colorScheme.primary : Colors.transparent,
          shape: AppShape.full,
          onPressed: enabled ? () => setState(() => _selected = date) : null,
          child: Center(
            child: Text(
              '$dayIndex',
              style: AppTextStyle.subheadline
                  .of(context, emphasized: selected || isToday)
                  .toTabular
                  .copyWith(
                    color: selected
                        ? colorScheme.onPrimary
                        : !enabled
                        ? colorScheme.onSurface.withValues(alpha: 0.32)
                        : isToday
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

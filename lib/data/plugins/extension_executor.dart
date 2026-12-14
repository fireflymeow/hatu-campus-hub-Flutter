import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../ui/feedback/app_message.dart';
import '../../ui/icons/icons.dart';
import '../../ui/shell/destination.dart';
import '../../ui/shell/navigation_state.dart';
import '../../l10n/l10n.dart';
import '../ai/ai_assistant_controller.dart';
import '../app/app_providers.dart';
import '../core/native_bridge.dart';
import '../core/school_clock.dart';
import '../core/week_timetable.dart';
import '../grade/grades.dart';
import '../grade/grades_provider.dart';
import '../homework/homework_aggregator.dart';
import '../homework/homework_plugin.dart';
import '../schedule/schedule_models.dart';
import '../schedule/schedule_provider.dart';
import '../timetable/timetable_week.dart';
import 'plugin_manager.dart';
import 'plugin_package.dart';
import 'plugin_repo_client.dart';
import 'runtime/plugin_timetable_store.dart';

/// 注册给插件执行器的内置安全网页打开器回调签名。
typedef PluginWebPageOpener = Future<void> Function(
  BuildContext context, {
  required String title,
  required Uri uri,
  required List<String> allowedHosts,
  String? suiteId,
});

/// UI 壳层可写入的安全网页打开器 Provider；未挂载时回退剪贴板复制。
final pluginWebPageOpenerProvider = StateProvider<PluginWebPageOpener?>(
  (_) => null,
);

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 功能拓展插件的宿主安全执行器：负责把声明式动作转化为真实的客户端行为。
abstract final class PluginExtensionExecutor {
  static final _timeFmt = DateFormat('yyyy-MM-dd HH:mm');
  static final _fileStampFmt = DateFormat('yyyyMMdd_HHmm');
  static final _filePrefixPattern = RegExp(r'^[a-zA-Z0-9_-]{1,48}$');

  /// 允许由主壳层直接注入的默认网页打开器钩子。
  static PluginWebPageOpener? defaultWebPageOpener;

  static Future<void> Function(
    BuildContext,
    WidgetRef,
    ResolvedFeatureNode,
    AiClassroomPrefill?,
  )?
  defaultFeatureOpener;
  static Future<void> Function(BuildContext, WidgetRef, DateTime?)?
  defaultScheduleAddOpener;

  static HookAppearance? watchAppearance(WidgetRef ref, String target) =>
      ref.watch(
        installedPluginsProvider.select(
          (state) => state.value
              ?.hookFor(target, HookChannel.appearance)
              ?.spec
              .appearance,
        ),
      );

  static Glyph glyphFor(String name) => switch (name.trim().toLowerCase()) {
    'download' || 'save' => HatuGlyphs.download,
    'export' => AppGlyphs.export,
    'copy' => AppGlyphs.copy,
    'share' => HatuGlyphs.share,
    'calendar' || 'timetable' => HatuGlyphs.calendarDays,
    'homework' || 'clipboard' => HatuGlyphs.clipboardCheck,
    'schedule' || 'check' => AppGlyphs.checkCircle,
    'web' || 'globe' => AppGlyphs.proxies,
    'link' => AppGlyphs.link,
    'bolt' || 'flash' => AppGlyphs.bolt,
    'speed' => AppGlyphs.speed,
    'grades' || 'chart' => HatuGlyphs.chartColumn,
    'plan' || 'book' => HatuGlyphs.bookOpen,
    'classroom' || 'door' => HatuGlyphs.doorOpen,
    'library' => HatuGlyphs.libraryBig,
    'seat' || 'armchair' => HatuGlyphs.armchair,
    'bell' || 'notice' => HatuGlyphs.bell,
    'graduation' || 'academic' => HatuGlyphs.graduationCap,
    'dingtalk' => AppGlyphs.devices,
    'info' => AppGlyphs.info,
    'dashboard' => AppGlyphs.dashboard,
    'ics' || 'file' => AppGlyphs.importFile,
    'file_text' || 'filetext' || 'doc' => HatuGlyphs.fileText,
    'location' || 'pin' => HatuGlyphs.mapPin,
    'open' || 'external' => AppGlyphs.openExternal,
    'phone' || 'call' || 'hotline' => AppGlyphs.devices,
    'puzzle' || 'plugin' => AppGlyphs.puzzle,
    'cloud' || 'repo' => AppGlyphs.cloudDownload,
    _ => AppGlyphs.sparkle,
  };

  /// 执行扩展动作。
  static Future<void> execute(
    BuildContext context,
    WidgetRef ref,
    ActiveExtensionItem item, {
    VoidCallback? onFailure,
  }) => _executeAction(context, ref, item, const {}, onFailure: onFailure);

  static Future<void> openTarget(
    BuildContext context,
    WidgetRef ref,
    String target, {
    Set<String> visited = const {},
    AiClassroomPrefill? classroom,
    DateTime? day,
    VoidCallback? onFailure,
    Future<void> Function()? openOriginal,
  }) async {
    if (visited.contains(target)) throw StateError('Hook cycle');
    final state = ref.read(installedPluginsProvider).value;
    final hook = state?.hookFor(target, HookChannel.click);
    if (hook != null) {
      final suite = hook.suite;
      final item = ActiveExtensionItem(
        suite: suite,
        spec: hook.spec.click!,
        suitePreferences: {
          for (final field in suite.preferences)
            if (field.defaultValue != null) field.key: field.defaultValue,
          ...state!.toggleFor(suite.id).preferences,
        },
      );
      await _executeAction(
        context,
        ref,
        item,
        {...visited, target},
        classroom: classroom,
        day: day,
        onFailure: onFailure,
      );
      return;
    }
    if (openOriginal != null) return openOriginal();
    if (target == 'host:schedule:add') {
      final rawDate = classroom?.date;
      final parsed = rawDate == null ? null : DateTime.tryParse(rawDate);
      final validDate = parsed != null && dayText(parsed) == rawDate;
      final pending = defaultScheduleAddOpener!(
        context,
        ref,
        day ?? (validDate ? calendarDay(parsed) : null),
      );
      if (classroom != null) {
        notifyManualInput(
          context,
          classroom: AiClassroomPrefill(
            date: validDate ? null : rawDate,
            startPeriod: classroom.startPeriod,
            endPeriod: classroom.endPeriod,
            buildingKeyword: classroom.buildingKeyword,
          ),
        );
      }
      return pending;
    }
    final node = ref
        .read(activeFeatureSectionsProvider)
        .expand((section) => section.nodes)
        .where(
          (item) =>
              item.node.openHook &&
              featureNodeHookTarget(item.suiteId, item.node.id) == target,
        )
        .firstOrNull;
    if (node == null) throw StateError('Unavailable target');
    final prefill =
        classroom ??
        (day == null ? null : AiClassroomPrefill(date: dayText(day)));
    await defaultFeatureOpener!(context, ref, node, prefill);
  }

  static void notifyManualInput(
    BuildContext context, {
    AiClassroomPrefill? classroom,
    DateTime? day,
  }) {
    final l10n = context.l10n;
    final fields = [
      if (classroom?.date != null || day != null)
        l10n.aiHubCardScheduleDateLabel,
      if (classroom?.startPeriod != null) l10n.classroomStartPeriod,
      if (classroom?.endPeriod != null) l10n.classroomEndPeriod,
      if (classroom?.buildingKeyword != null) l10n.classroomBuildingLabel,
    ];
    if (fields.isEmpty) return;
    showAppToast(context, [l10n.pluginHookManualInput, ...fields].join(' '));
  }

  static Future<void> _executeAction(
    BuildContext context,
    WidgetRef ref,
    ActiveExtensionItem item,
    Set<String> visited, {
    AiClassroomPrefill? classroom,
    DateTime? day,
    VoidCallback? onFailure,
  }) async {
    try {
      final spec = item.spec;
      final target = spec.target;
      if (spec.action == ExtensionActionType.quickJump &&
          target != null &&
          (hostHookTargets.contains(target) || target.startsWith('plugin:'))) {
        await openTarget(
          context,
          ref,
          target,
          visited: visited,
          classroom: classroom,
          day: day,
          onFailure: onFailure,
        );
        return;
      }
      final pending = _dispatch(
        context,
        ref,
        spec,
        item.allowedHosts,
        item.suitePreferences,
        item.suite.id,
      );
      if (classroom != null || day != null) {
        notifyManualInput(context, classroom: classroom, day: day);
      }
      await pending;
    } on Object {
      onFailure?.call();
      if (context.mounted) {
        showAppToast(
          context,
          context.l10n.pluginHookFailed(item.suite.name),
          level: BannerLevel.error,
        );
      }
    }
  }

  static String _resolvePrefix(
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> prefs, {
    required List<String> prefKeys,
    required String fallback,
  }) {
    for (final key in prefKeys) {
      final raw = prefs[key];
      if (raw is String) {
        final trimmed = raw.trim();
        if (trimmed.isNotEmpty && _filePrefixPattern.hasMatch(trimmed)) {
          return trimmed;
        }
      }
    }
    final specPrefix = spec.fileNamePrefix?.trim() ?? '';
    if (specPrefix.isNotEmpty && _filePrefixPattern.hasMatch(specPrefix)) {
      return specPrefix;
    }
    return fallback;
  }

  static Future<void> _dispatch(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    List<String> allowedHosts,
    Map<String, Object?> suitePreferences,
    String suiteId,
  ) async {
    switch (spec.action) {
      case ExtensionActionType.exportHomeworkTxt:
        await _exportHomeworkTxt(context, ref, spec, suitePreferences);
      case ExtensionActionType.exportTimetableTxt:
        await _exportTimetableTxt(context, ref, spec, suitePreferences);
      case ExtensionActionType.exportTimetableIcs:
        await _exportTimetableIcs(context, ref, spec, suitePreferences);
      case ExtensionActionType.exportScheduleIcs:
        await _exportScheduleIcs(context, ref, spec, suitePreferences);
      case ExtensionActionType.exportGradesCsv:
        await _exportGradesCsv(context, ref, spec, suitePreferences);
      case ExtensionActionType.quickJump:
        _quickJump(context, ref, spec);
      case ExtensionActionType.openWebPage:
        await _openWebPage(context, ref, spec, allowedHosts, suiteId);
    }
  }

  static String formatHomeworkTxt(
    List<AggregatedHomeworkTodo> todos,
    DateTime now,
  ) {
    final buf = StringBuffer()
      ..writeln(_l10n.exportHomeworkTxtTitle)
      ..writeln(_l10n.exportTxtExportedAt(_timeFmt.format(now)))
      ..writeln(_l10n.exportHomeworkTxtTotal(todos.length))
      ..writeln('=' * 32);
    if (todos.isEmpty) {
      buf.writeln(_l10n.exportHomeworkTxtEmpty);
    } else {
      for (var i = 0; i < todos.length; i++) {
        final item = todos[i];
        final task = item.task;
        final kind = task.kind == HomeworkTaskKind.exam
            ? _l10n.exportHomeworkKindExam
            : _l10n.exportHomeworkKindAssignment;
        final deadline = task.deadline != null
            ? _timeFmt.format(task.deadline!)
            : (task.deadlineText.isNotEmpty
                  ? task.deadlineText
                  : _l10n.exportHomeworkNoDeadline);
        buf
          ..writeln(
            '${i + 1}. [${item.session.manifest.shortName}/$kind] ${task.title}',
          )
          ..writeln('   ${_l10n.exportHomeworkCourseLine(item.course.title)}')
          ..writeln('   ${_l10n.exportHomeworkDeadlineLine(deadline)}');
      }
    }
    return buf.toString();
  }

  /// 将全部有完整日期与作息时刻的周课表生成 RFC 5545 标准 `.ics` 文本。
  static String formatTimetableIcs(
    Map<int, WeekTimetable> tables,
    DateTime now,
  ) {
    final stampUtc = _formatIcsUtc(shanghaiTime(now));
    final buf = StringBuffer()
      ..write('BEGIN:VCALENDAR\r\n')
      ..write('VERSION:2.0\r\n')
      ..write('PRODID:-//HatuCampusHub//Timetable//ZH\r\n')
      ..write('CALSCALE:GREGORIAN\r\n')
      ..write('METHOD:PUBLISH\r\n')
      ..write('X-WR-TIMEZONE:Asia/Shanghai\r\n');

    final sortedWeeks = tables.keys.toList()..sort();
    for (final weekNum in sortedWeeks) {
      final weekTable = tables[weekNum]!;
      final dateByDay = {
        for (final date in weekTable.dates) date.dayOfWeek: date,
      };
      for (final course in weekTable.courses) {
        final weekDate = dateByDay[course.dayOfWeek];
        final startMin = parseClockMinutes(course.startTime);
        final endMin = parseClockMinutes(course.endTime);
        if (weekDate == null ||
            startMin == null ||
            endMin == null ||
            startMin >= endMin) {
          continue;
        }
        final startWall = weekDate.atSchoolTime(startMin ~/ 60, startMin % 60);
        final endWall = weekDate.atSchoolTime(endMin ~/ 60, endMin % 60);
        final uidSeed =
            '${weekTable.semesterId}|w$weekNum|d${course.dayOfWeek}|'
            '${course.periods.join(',')}|${course.id}|${course.name}';
        final uid = '${sha256StringHex(uidSeed).substring(0, 24)}@hatu.local';
        final descParts = <String>[
          if (course.teacher.trim().isNotEmpty)
            _l10n.exportIcsTeacherLine(course.teacher.trim()),
          if (course.teachingWeeks.trim().isNotEmpty)
            _l10n.exportIcsWeeksLine(course.teachingWeeks.trim()),
          if (course.periods.isNotEmpty)
            _l10n.exportIcsPeriodsLine(course.periods.join(',')),
        ];
        buf
          ..write('BEGIN:VEVENT\r\n')
          ..write('UID:$uid\r\n')
          ..write('DTSTAMP:$stampUtc\r\n')
          ..write('DTSTART:${_formatIcsUtcFromWall(startWall)}\r\n')
          ..write('DTEND:${_formatIcsUtcFromWall(endWall)}\r\n')
          ..write('SUMMARY:${_escapeIcsText(course.name)}\r\n');
        if (course.location.trim().isNotEmpty) {
          buf.write('LOCATION:${_escapeIcsText(course.location.trim())}\r\n');
        }
        if (descParts.isNotEmpty) {
          buf.write('DESCRIPTION:${_escapeIcsText(descParts.join('\n'))}\r\n');
        }
        buf.write('END:VEVENT\r\n');
      }
    }
    buf.write('END:VCALENDAR\r\n');
    return buf.toString();
  }

  /// 将个人日程列表生成 RFC 5545 标准 `.ics` 文本。
  static String formatScheduleIcs(List<ScheduleTask> tasks, DateTime now) {
    final stampUtc = _formatIcsUtc(shanghaiTime(now));
    final buf = StringBuffer()
      ..write('BEGIN:VCALENDAR\r\n')
      ..write('VERSION:2.0\r\n')
      ..write('PRODID:-//HatuCampusHub//Schedule//ZH\r\n')
      ..write('CALSCALE:GREGORIAN\r\n')
      ..write('METHOD:PUBLISH\r\n')
      ..write('X-WR-TIMEZONE:Asia/Shanghai\r\n');

    for (final task in tasks) {
      if (task.when case ScheduleOnDay(:final date, :final time)) {
        final uid =
            '${sha256StringHex('${task.id}|${task.title}').substring(0, 24)}'
            '@hatu.local';
        buf
          ..write('BEGIN:VEVENT\r\n')
          ..write('UID:$uid\r\n')
          ..write('DTSTAMP:$stampUtc\r\n');
        final minutes = parseClockMinutes(time);
        if (minutes != null) {
          final startWall = DateTime.utc(
            date.year,
            date.month,
            date.day,
            minutes ~/ 60,
            minutes % 60,
          );
          final endWall = startWall.add(const Duration(minutes: 30));
          buf
            ..write('DTSTART:${_formatIcsUtcFromWall(startWall)}\r\n')
            ..write('DTEND:${_formatIcsUtcFromWall(endWall)}\r\n');
        } else {
          final dateDigits = _formatIcsDate(date);
          final nextDay = date.add(const Duration(days: 1));
          buf
            ..write('DTSTART;VALUE=DATE:$dateDigits\r\n')
            ..write('DTEND;VALUE=DATE:${_formatIcsDate(nextDay)}\r\n');
        }
        buf.write('SUMMARY:${_escapeIcsText(task.title)}\r\n');
        final descParts = <String>[
          _l10n.exportIcsScheduleCategoryLine(task.category),
          if (task.courseName.trim().isNotEmpty)
            _l10n.exportIcsScheduleCourseLine(task.courseName.trim()),
          if (task.note.trim().isNotEmpty) task.note.trim(),
        ];
        buf
          ..write('DESCRIPTION:${_escapeIcsText(descParts.join('\n'))}\r\n')
          ..write('STATUS:${task.done ? 'COMPLETED' : 'CONFIRMED'}\r\n')
          ..write('END:VEVENT\r\n');
      }
    }
    buf.write('END:VCALENDAR\r\n');
    return buf.toString();
  }

  /// 将成绩单生成 UTF-8 BOM CSV 文本（适配 Excel 直接双击打开不乱码）。
  static String formatGradesCsv(List<GradeCourse> courses) {
    final buf = StringBuffer('\uFEFF')..writeln(_l10n.exportGradesCsvHeader);
    for (final c in courses) {
      buf.writeln(
        [
          _escapeCsvField(c.name),
          _escapeCsvField(c.code),
          _escapeCsvField(c.semester),
          _escapeCsvField(c.credit),
          _escapeCsvField(c.score),
          _escapeCsvField(c.attribute),
          _escapeCsvField(c.nature),
          _escapeCsvField(c.examination),
        ].join(','),
      );
    }
    return buf.toString();
  }

  static Future<void> _exportHomeworkTxt(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> suitePreferences,
  ) async {
    final todos = ref.read(homeworkAggregatedTodosProvider);
    final now = shanghaiTime(DateTime.now());
    final text = formatHomeworkTxt(todos, now);
    final prefix = _resolvePrefix(
      spec,
      suitePreferences,
      prefKeys: const ['homeworkExportPrefix', 'exportPrefix'],
      fallback: 'homework',
    );
    final fileName = '${prefix}_${_fileStampFmt.format(now)}.txt';
    await _saveOrCopy(
      context,
      fileName: fileName,
      content: text,
      savedToast: _l10n.exportHomeworkSavedToast(todos.length, fileName),
      copiedToast: _l10n.exportHomeworkCopiedToast(todos.length),
    );
  }

  static Future<void> _exportTimetableTxt(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> suitePreferences,
  ) async {
    final week = ref.read(timetableWeekProvider);
    final now = shanghaiTime(DateTime.now());
    final buf = StringBuffer()
      ..writeln(_l10n.exportTimetableTxtTitle)
      ..writeln(_l10n.exportTxtExportedAt(_timeFmt.format(now)))
      ..writeln('=' * 32);
    if (week == null) {
      final pluginData = ref.read(pluginTimetableProvider).value;
      if (pluginData == null || pluginData.report.tables.isEmpty) {
        buf.writeln(_l10n.exportTimetableTxtEmpty);
      } else {
        final fallbackWeek =
            pluginData.report.tables[pluginData.report.currentWeek] ??
            pluginData.report.tables.values.first;
        _writeWeekTableTxt(buf, fallbackWeek);
      }
    } else {
      buf.writeln(_l10n.exportTimetableWeekTitle(week.snapshot.week));
      final weekdayNames = [
        _l10n.exportWeekdayMonday,
        _l10n.exportWeekdayTuesday,
        _l10n.exportWeekdayWednesday,
        _l10n.exportWeekdayThursday,
        _l10n.exportWeekdayFriday,
        _l10n.exportWeekdaySaturday,
        _l10n.exportWeekdaySunday,
      ];
      for (final day in week.days) {
        final label = weekdayNames[(day.dayOfWeek - 1).clamp(0, 6)];
        final dateText = day.date == null ? '' : ' ${day.date!.date}';
        buf.writeln('\n[$label$dateText]');
        if (day.timeline.isEmpty) {
          buf.writeln('  ${_l10n.exportTimetableNoCourse}');
        } else {
          for (final entry in day.timeline) {
            final c = entry.course;
            final periodText = entry.periods.isEmpty
                ? _l10n.exportTimetableNoPeriod
                : entry.periods.length == 1
                ? _l10n.exportTimetableSinglePeriod(entry.periods.first)
                : _l10n.exportTimetablePeriodRange(
                    entry.periods.first,
                    entry.periods.last,
                  );
            final room = c.location.trim().isEmpty ? '' : ' @ ${c.location}';
            buf.writeln('  $periodText ${c.name}$room');
          }
        }
      }
    }
    final prefix = _resolvePrefix(
      spec,
      suitePreferences,
      prefKeys: const ['exportPrefix'],
      fallback: 'timetable',
    );
    final fileName = '${prefix}_${_fileStampFmt.format(now)}.txt';
    await _saveOrCopy(
      context,
      fileName: fileName,
      content: buf.toString(),
      savedToast: _l10n.exportTimetableTxtSavedToast(fileName),
      copiedToast: _l10n.exportTimetableTxtCopiedToast,
    );
  }

  static void _writeWeekTableTxt(StringBuffer buf, WeekTimetable table) {
    buf.writeln(_l10n.exportTimetableWeekTitle(table.week));
    final weekdayNames = [
      _l10n.exportWeekdayMonday,
      _l10n.exportWeekdayTuesday,
      _l10n.exportWeekdayWednesday,
      _l10n.exportWeekdayThursday,
      _l10n.exportWeekdayFriday,
      _l10n.exportWeekdaySaturday,
      _l10n.exportWeekdaySunday,
    ];
    final dateByDay = {for (final d in table.dates) d.dayOfWeek: d};
    for (var dayOfWeek = 1; dayOfWeek <= 7; dayOfWeek++) {
      final date = dateByDay[dayOfWeek];
      final dateText = date == null ? '' : ' ${date.date}';
      buf.writeln('\n[${weekdayNames[dayOfWeek - 1]}$dateText]');
      final dayCourses = [
        for (final c in table.courses)
          if (c.dayOfWeek == dayOfWeek) c,
      ];
      if (dayCourses.isEmpty) {
        buf.writeln('  ${_l10n.exportTimetableNoCourse}');
      } else {
        for (final c in dayCourses) {
          final periodText = c.periods.isEmpty
              ? _l10n.exportTimetableNoPeriod
              : c.periods.length == 1
              ? _l10n.exportTimetableSinglePeriod(c.periods.first)
              : _l10n.exportTimetablePeriodRange(
                  c.periods.first,
                  c.periods.last,
                );
          final room = c.location.trim().isEmpty ? '' : ' @ ${c.location}';
          buf.writeln('  $periodText ${c.name}$room');
        }
      }
    }
  }

  static Future<void> _exportTimetableIcs(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> suitePreferences,
  ) async {
    final pluginData = ref.read(pluginTimetableProvider).value;
    final compliance = ref.read(activeTimetableComplianceProvider);
    final tables =
        pluginData?.report.tables ??
        ref.read(appStateProvider).value?.timetables ??
        const <int, WeekTimetable>{};

    final isExplicitStaticOnly =
        compliance != null && !compliance.canScheduleNotifications;
    final hasValidDatesAndTimes = _tablesReadyForIcs(tables);
    if (tables.isEmpty || isExplicitStaticOnly || !hasValidDatesAndTimes) {
      if (!context.mounted) return;
      showAppToast(
        context,
        _l10n.exportTimetableIcsUnavailable,
        level: BannerLevel.warning,
      );
      return;
    }

    final now = shanghaiTime(DateTime.now());
    final ics = formatTimetableIcs(tables, now);
    final prefix = _resolvePrefix(
      spec,
      suitePreferences,
      prefKeys: const ['exportPrefix'],
      fallback: 'timetable',
    );
    final fileName = '${prefix}_${_fileStampFmt.format(now)}.ics';
    await _saveOrCopy(
      context,
      fileName: fileName,
      content: ics,
      savedToast: _l10n.exportTimetableIcsSavedToast(fileName),
      copiedToast: _l10n.exportTimetableIcsCopiedToast,
    );
  }

  static bool _tablesReadyForIcs(Map<int, WeekTimetable> tables) {
    if (tables.isEmpty) return false;
    var hasAnyCourse = false;
    for (final table in tables.values) {
      if (table.courses.isEmpty) continue;
      hasAnyCourse = true;
      final dateDays = {for (final d in table.dates) d.dayOfWeek};
      for (final course in table.courses) {
        if (!dateDays.contains(course.dayOfWeek)) return false;
        final start = parseClockMinutes(course.startTime);
        final end = parseClockMinutes(course.endTime);
        if (start == null || end == null || start >= end) return false;
      }
    }
    return hasAnyCourse;
  }

  static Future<void> _exportScheduleIcs(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> suitePreferences,
  ) async {
    final controller =
        ref.read(scheduleControllerProvider).value ??
        await ref.read(scheduleControllerProvider.future);
    final tasks = controller?.data.tasks ?? const <ScheduleTask>[];
    final exportedCount = tasks.where((t) => t.when is ScheduleOnDay).length;
    if (exportedCount == 0) {
      if (!context.mounted) return;
      showAppToast(
        context,
        _l10n.exportScheduleIcsEmptyToast,
        level: BannerLevel.warning,
      );
      return;
    }
    final now = shanghaiTime(DateTime.now());
    final ics = formatScheduleIcs(tasks, now);
    final prefix = _resolvePrefix(
      spec,
      suitePreferences,
      prefKeys: const ['scheduleExportPrefix', 'exportPrefix'],
      fallback: 'schedule',
    );
    final fileName = '${prefix}_${_fileStampFmt.format(now)}.ics';
    if (!context.mounted) return;
    await _saveOrCopy(
      context,
      fileName: fileName,
      content: ics,
      savedToast: _l10n.exportScheduleIcsSavedToast(exportedCount, fileName),
      copiedToast: _l10n.exportScheduleIcsCopiedToast(exportedCount),
    );
  }

  static Future<void> _exportGradesCsv(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    Map<String, Object?> suitePreferences,
  ) async {
    final controller =
        ref.read(gradesControllerProvider).value ??
        await ref.read(gradesControllerProvider.future);
    final courses = controller?.result?.courses ?? const <GradeCourse>[];
    if (courses.isEmpty) {
      if (!context.mounted) return;
      showAppToast(
        context,
        _l10n.exportGradesCsvEmptyToast,
        level: BannerLevel.warning,
      );
      return;
    }
    final now = shanghaiTime(DateTime.now());
    final csv = formatGradesCsv(courses);
    final prefix = _resolvePrefix(
      spec,
      suitePreferences,
      prefKeys: const ['gradesExportPrefix'],
      fallback: 'grades',
    );
    final fileName = '${prefix}_${_fileStampFmt.format(now)}.csv';
    if (!context.mounted) return;
    await _saveOrCopy(
      context,
      fileName: fileName,
      content: csv,
      savedToast: _l10n.exportGradesCsvSavedToast(courses.length, fileName),
      copiedToast: _l10n.exportGradesCsvCopiedToast,
    );
  }

  static Future<void> _saveOrCopy(
    BuildContext context, {
    required String fileName,
    required String content,
    required String savedToast,
    required String copiedToast,
  }) async {
    final saved = await NativeBridge.saveTextFile(
      fileName: fileName,
      content: content,
    );
    if (!context.mounted) return;
    if (saved) {
      showAppToast(context, savedToast, level: BannerLevel.success);
      return;
    }
    await Clipboard.setData(ClipboardData(text: content));
    if (!context.mounted) return;
    showAppToast(context, copiedToast, level: BannerLevel.success);
  }

  static void _quickJump(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
  ) {
    final target = (spec.target ?? '').trim().toLowerCase();
    if (target == 'features') {
      ref.read(profileFeatureRequestProvider.notifier).open();
      return;
    }
    final destination = switch (target) {
      'timetable' || '课表' => AppDestination.timetable,
      'schedule' || '日程' => AppDestination.schedule,
      'homework' || '作业' => AppDestination.homework,
      'profile' || '我的' || 'settings' => AppDestination.profile,
      _ => null,
    };
    if (destination != null) {
      ref.read(currentDestinationProvider.notifier).select(destination);
      showAppToast(
        context,
        _l10n.exportQuickJumpSwitched(spec.label),
        level: BannerLevel.info,
      );
      return;
    }
    final state = ref.read(appStateProvider).value;
    showAppToast(
      context,
      state?.authenticated == true
          ? _l10n.exportQuickPluginTriggeredToast(spec.label)
          : _l10n.exportQuickJumpNeedLogin,
      level: BannerLevel.info,
    );
  }

  static Future<void> _openWebPage(
    BuildContext context,
    WidgetRef ref,
    FeatureExtensionPluginSpec spec,
    List<String> allowedHosts,
    String suiteId,
  ) async {
    final raw = spec.webUrl?.trim() ?? '';
    if (!isValidHttpsUrl(raw)) return;
    final uri = Uri.parse(raw);
    final opener =
        ref.read(pluginWebPageOpenerProvider) ?? defaultWebPageOpener;
    if (opener != null) {
      await opener(
        context,
        title: spec.title ?? spec.label,
        uri: uri,
        allowedHosts: allowedHosts,
        suiteId: suiteId,
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: raw));
    if (!context.mounted) return;
    showAppToast(
      context,
      _l10n.exportLinkCopiedToast(raw),
      level: BannerLevel.info,
    );
  }

  static String _formatIcsUtcFromWall(DateTime wallShTime) {
    final utc = DateTime.utc(
      wallShTime.year,
      wallShTime.month,
      wallShTime.day,
      wallShTime.hour,
      wallShTime.minute,
      wallShTime.second,
    ).subtract(const Duration(hours: 8));
    return _formatIcsUtc(utc);
  }

  static String _formatIcsUtc(DateTime utcOrShanghai) {
    final utc = utcOrShanghai.isUtc
        ? utcOrShanghai
        : DateTime.utc(
            utcOrShanghai.year,
            utcOrShanghai.month,
            utcOrShanghai.day,
            utcOrShanghai.hour,
            utcOrShanghai.minute,
            utcOrShanghai.second,
          ).subtract(const Duration(hours: 8));
    String p2(int v) => v.toString().padLeft(2, '0');
    return '${utc.year}${p2(utc.month)}${p2(utc.day)}T'
        '${p2(utc.hour)}${p2(utc.minute)}${p2(utc.second)}Z';
  }

  static String _formatIcsDate(DateTime date) {
    String p2(int v) => v.toString().padLeft(2, '0');
    return '${date.year}${p2(date.month)}${p2(date.day)}';
  }

  static String _escapeIcsText(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\n', r'\n')
      .replaceAll(',', r'\,')
      .replaceAll(';', r'\;');

  static bool _startsWithCsvFormulaTrigger(String raw) {
    if (raw.isEmpty) return false;
    final first = raw.codeUnitAt(0);
    return first == 0x3D || // '='
        first == 0x2B || // '+'
        first == 0x2D || // '-'
        first == 0x40 || // '@'
        first == 0x09 || // '\t'
        first == 0x0D; // '\r'
  }

  static String _escapeCsvField(String raw) {
    final formulaRisk = _startsWithCsvFormulaTrigger(raw);
    final safe = formulaRisk ? "'$raw" : raw;
    final needsQuote =
        formulaRisk ||
        safe.contains(',') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r');
    if (!needsQuote) return safe;
    return '"${safe.replaceAll('"', '""')}"';
  }
}

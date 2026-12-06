import '../core/school_clock.dart';
import '../core/week_date.dart';
import 'classroom_models.dart';

const classroomQuickModes = {
  'M': (start: 1, end: 4),
  'A': (start: 5, end: 8),
  'E': (start: 9, end: 99),
  'allday': (start: 1, end: 99),
};

String classroomNodeNumber(int start, int end) {
  if (start < 1 || end < start || end > 99) {
    throw ArgumentError('Invalid classroom period range');
  }
  return '$start$end';
}

class ClassroomQuerySnapshot {
  const ClassroomQuerySnapshot({
    required this.date,
    required this.start,
    required this.end,
    this.campus = ClassroomChoice.all,
    this.building = ClassroomChoice.all,
    this.roomType = ClassroomChoice.all,
    this.quickMode,
  });

  final WeekDate date;
  final int start;
  final int end;
  final ClassroomChoice campus;
  final ClassroomChoice building;
  final ClassroomChoice roomType;
  final String? quickMode;

  static const _unchanged = Object();

  ClassroomQuerySnapshot copyWith({
    WeekDate? date,
    int? start,
    int? end,
    ClassroomChoice? campus,
    ClassroomChoice? building,
    ClassroomChoice? roomType,
    Object? quickMode = _unchanged,
  }) => ClassroomQuerySnapshot(
    date: date ?? this.date,
    start: start ?? this.start,
    end: end ?? this.end,
    campus: campus ?? this.campus,
    building: building ?? this.building,
    roomType: roomType ?? this.roomType,
    quickMode: identical(quickMode, _unchanged)
        ? this.quickMode
        : quickMode as String?,
  );

  Map<String, String> parameters() {
    final mode = quickMode;
    if (mode != null && !classroomQuickModes.containsKey(mode)) {
      throw ArgumentError('Invalid classroom quick mode');
    }
    return {
      'date': date.date,
      'nodeId': mode ?? classroomNodeNumber(start, end),
      'campusId': campus.id,
      'buildingId': building.id,
      if (mode == null && roomType.id.trim().isNotEmpty) 'jslx': roomType.id,
    };
  }

  bool canBorrowOn(WeekDate today, {WeekDate? endDate}) =>
      date.compareTo(today) >= 0 &&
      (endDate == null || date.compareTo(endDate) <= 0);

  /// 已应用范围和草稿必须能区分；具体时段文案由界面本地化。
  String summary() {
    final span = quickMode ?? '$start-$end';
    final type = quickMode == null ? '|${roomType.id}' : '';
    return '${date.date}|$span|${campus.id}|${building.id}$type';
  }

  @override
  bool operator ==(Object other) =>
      other is ClassroomQuerySnapshot &&
      date == other.date &&
      start == other.start &&
      end == other.end &&
      campus == other.campus &&
      building == other.building &&
      roomType == other.roomType &&
      quickMode == other.quickMode;

  @override
  int get hashCode =>
      Object.hash(date, start, end, campus, building, roomType, quickMode);
}

String classroomReadingTime(int timestamp, {required String unreadLabel}) {
  if (timestamp <= 0) return unreadLabel;
  final time = shanghaiTime(
    DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true),
  );
  String two(int value) => value.toString().padLeft(2, '0');
  return '${time.year}/${two(time.month)}/${two(time.day)} '
      '${two(time.hour)}:${two(time.minute)}';
}

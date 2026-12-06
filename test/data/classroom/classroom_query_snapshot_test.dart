import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/classroom/classroom_models.dart';
import 'package:hatucampushub/data/classroom/classroom_query.dart';
import 'package:hatucampushub/data/core/week_date.dart';

void main() {
  const all = ClassroomChoice.all;

  test('draftEditCannotRelabelAppliedQueryOrBorrowDate', () {
    final applied = ClassroomQuerySnapshot(
      date: WeekDate.parse('2026-10-14'),
      start: 1,
      end: 1,
      campus: all,
      building: all,
      roomType: all,
    );
    final draft = applied.copyWith(
      date: applied.date.addDays(1),
      start: 3,
      end: 4,
    );
    expect(applied.parameters()['date'], '2026-10-14');
    expect(applied.parameters()['nodeId'], '11');
    expect(draft.parameters()['nodeId'], '34');
    expect(applied.summary(), isNot(draft.summary()));
  });

  test('quickScopeRemainsSchoolModeAndDoesNotSendType', () {
    final snapshot = ClassroomQuerySnapshot(
      date: WeekDate.parse('2026-10-14'),
      start: 1,
      end: 4,
      campus: all,
      building: all,
      roomType: const ClassroomChoice('type', '类型'),
      quickMode: 'M',
    );
    expect(snapshot.parameters()['nodeId'], 'M');
    expect(snapshot.parameters(), isNot(contains('jslx')));
  });

  test('readingTimeIsShanghaiFullDateAndNoInventedTime', () {
    final millis = DateTime.utc(2026, 10, 14).millisecondsSinceEpoch;
    expect(
      classroomReadingTime(millis, unreadLabel: '未读取'),
      '2026/10/14 08:00',
    );
    expect(classroomReadingTime(0, unreadLabel: '未读取'), '未读取');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/reminder/reminder_identity.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';

void main() {
  final hex64 = RegExp(r'^[0-9a-f]{64}$');

  test('scheduleReminderOwnerKey 为访客与登录账号派生非空 64 位隔离 key', () {
    final guestKey = scheduleReminderOwnerKey(const GuestScheduleOwner());
    final accountAKey = scheduleReminderOwnerKey(
      AccountScheduleOwner('2025001'),
    );
    final accountBKey = scheduleReminderOwnerKey(
      AccountScheduleOwner('2025002'),
    );

    expect(hex64.hasMatch(guestKey), isTrue);
    expect(guestKey, reminderAccountKey('schedule:guest:431'));

    expect(hex64.hasMatch(accountAKey), isTrue);
    expect(accountAKey, reminderAccountKey('2025001'));
    expect(hex64.hasMatch(accountBKey), isTrue);
    expect(accountBKey, reminderAccountKey('2025002'));

    expect({guestKey, accountAKey, accountBKey}, hasLength(3));
  });

  test('homeworkScheduleKey 使用无 NUL 字符的可逆编码并保留原始 ID', () {
    final simple = homeworkScheduleKey('chaoxing', 'course-1', 'hw-1');
    expect(simple, 'hw:chaoxing:course-1:hw-1');
    expect(parseHomeworkReminderTaskId(simple), (
      pluginId: 'chaoxing',
      courseId: 'course-1',
      taskId: 'hw-1',
    ));

    const urlTaskId = 'work::https://mooc1.chaoxing.com/work?id=1&a=2#top';
    final encoded = homeworkScheduleKey('chaoxing', 'course-1', urlTaskId);
    expect(encoded.startsWith('hw:'), isTrue);
    expect(encoded.contains('\u0000'), isFalse);
    expect(':'.allMatches(encoded), hasLength(3));
    expect(parseHomeworkReminderTaskId(encoded), (
      pluginId: 'chaoxing',
      courseId: 'course-1',
      taskId: urlTaskId,
    ));

    final withControlChars = homeworkScheduleKey('p:1', 'c:2', 'a\u0000b/c');
    expect(withControlChars.contains('\u0000'), isFalse);
    expect(parseHomeworkReminderTaskId(withControlChars), (
      pluginId: 'p:1',
      courseId: 'c:2',
      taskId: 'a\u0000b/c',
    ));

    expect(
      () => homeworkScheduleKey(' ', 'course', 'id'),
      throwsFormatException,
    );
    expect(
      () => homeworkScheduleKey('cx', 'course', '  '),
      throwsFormatException,
    );

    for (final invalid in [
      '',
      'task-1',
      'hw:',
      'hw:cx:',
      'hw::id',
      'hw:cx:course:id:extra',
      'hw:cx:course:%ZZ',
      'hw:cx::id',
    ]) {
      expect(parseHomeworkReminderTaskId(invalid), isNull, reason: invalid);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/school_parser.dart';
import 'package:hatucampushub/data/core/week_date.dart';

JsonObject synthetic([int week = 2]) => SchoolParser.envelope('''
{"code":"1","data":[{
  "week":"$week","topInfo":[{"semesterId":"2099-2100-1","week":"2","maxWeek":"18"}],
  "date":[{"mxrq":"2099-10-05","zc":"$week"},{"mxrq":"2099-10-06","zc":"$week"},{"mxrq":"2099-10-07","zc":"$week"},{"mxrq":"2099-10-08","zc":"$week"},{"mxrq":"2099-10-09","zc":"$week"},{"mxrq":"2099-10-10","zc":"$week"},{"mxrq":"2099-10-11","zc":"$week"}],
  "nodesLst":[{"nodeNumber":"03"},{"nodeNumber":"01"},{"nodeNumber":"02"}],
  "courses":[[{"courseName":"示例课程","teacherName":"示例老师","location":"示例教室","weekDay":"1","classTime":"10102","weekNoteDetail":"101,102","startTime":"08:00","endTIme":"09:40","classWeek":"2-18","classWeekDetails":",2,3,18,","jx0408id":"synthetic-arrangement"}],[],[],[],[],[],[]],"bz":"示例备注"
}]}''');

JsonObject dataRow(JsonObject envelope) =>
    (envelope['data']! as List<Object?>).first! as JsonObject;

void main() {
  final invalid = throwsA(isA<SchoolResponseException>());

  test('parsesNestedCoursesAndOddUpstreamEndTimeSpelling', () {
    final table = SchoolParser.timetable(synthetic(), requestedWeek: 2);
    expect(table.periods, [1, 2, 3]);
    expect(table.courses, hasLength(1));
    expect(table.courses.single.periods, [1, 2]);
    expect(table.courses.single.endTime, '09:40');
    expect(table.courses.single.weekNumbers, {2, 3, 18});
  });

  test('emptyCourseWeekRetainsSevenDatesAndNotes', () {
    final input = synthetic();
    dataRow(input)['courses'] = [];
    final table = SchoolParser.timetable(input, requestedWeek: 2);
    expect(table.courses, isEmpty);
    expect(table.dates, hasLength(7));
    expect(table.notes, '示例备注');
  });

  test('rejectsWrongWeekAndMalformedData', () {
    expect(
      () => SchoolParser.timetable(synthetic(), requestedWeek: 3),
      invalid,
    );
    expect(() => SchoolParser.envelope('<html>login</html>'), invalid);
    expect(
      () =>
          SchoolParser.timetable(SchoolParser.envelope('{"code":1,"data":[]}')),
      invalid,
    );
  });

  test('separatesExpiredSessionFromInvalidResponse', () {
    expect(
      () => SchoolParser.envelope('{"code":"0","Msg":"请重新登录"}'),
      throwsA(
        isA<SchoolAuthenticationException>().having(
          (e) => e.requiresSessionProbe,
          'requiresSessionProbe',
          isFalse,
        ),
      ),
    );
    expect(
      () => SchoolParser.envelope('{"code":"0","Msg":"未授权访问：/currentTerm"}'),
      throwsA(
        isA<SchoolAuthenticationException>().having(
          (e) => e.requiresSessionProbe,
          'requiresSessionProbe',
          isTrue,
        ),
      ),
    );
    expect(
      () => SchoolParser.envelope('{"code":"0","Msg":"未授权访问：/student/my"}'),
      throwsA(
        isA<SchoolAuthenticationException>().having(
          (e) => e.requiresSessionProbe,
          'requiresSessionProbe',
          isTrue,
        ),
      ),
    );
    expect(
      SchoolParser.isAuthenticationMessage(
        '未授权访问:/student/getAcademicProgress',
      ),
      isTrue,
    );
    expect(
      SchoolParser.isAuthenticationMessage(
        '未授权访问：/teacher/saveborrowingClassrooms',
        submission: true,
      ),
      isFalse,
    );
    expect(() => SchoolParser.envelope('{"code":"0","Msg":"查询失败"}'), invalid);
  });

  test('doesNotAcceptAnotherStudentsProfile', () {
    final input = SchoolParser.envelope(
      '{"code":1,"data":[{"studentID":"other"}]}',
    );
    expect(() => SchoolParser.profile(input, 'synthetic'), invalid);
  });

  test('parsesVerifiedProfileFieldNames', () {
    final input = SchoolParser.envelope(
      '{"code":1,"data":[{"studentID":"synthetic","name":"示例学生","school":"示例学校",'
      '"academy":"示例院系","majorName":"示例专业","className":"示例班级",'
      '"inGrade":"2099","dateBirth":"2099-01-01"}]}',
    );
    final profile = SchoolParser.profile(input, 'synthetic');
    expect(profile.major, '示例专业');
    expect(profile.enrollmentYear, '2099');
    expect(profile.department, '示例院系');
  });

  test('selectedWeekComesFromDatesEvenWhenServerWeekStaysCurrent', () {
    final input = synthetic(1);
    dataRow(input)['week'] = 2;
    final table = SchoolParser.timetable(input, requestedWeek: 1);
    expect(table.week, 1);
    expect(table.currentWeek, 2);
  });

  test('rejectsInconsistentDateWeeks', () {
    final input = synthetic(1);
    final dates = dataRow(input)['date']! as List<Object?>;
    (dates.last! as JsonObject)['zc'] = '2';
    expect(() => SchoolParser.timetable(input, requestedWeek: 1), invalid);
  });

  test('todayUsesShanghaiCalendarEvenAtUtcDateBoundary', () {
    expect(WeekDate.today(DateTime.utc(2099, 10, 4, 16)).date, '2099-10-05');
    expect(
      WeekDate.today(DateTime.utc(2099, 10, 4, 15, 59)).date,
      '2099-10-04',
    );
  });

  test('expandsTeachingWeekRangesAndIgnoresInvalidRanges', () {
    final input = synthetic();
    final rows = dataRow(input)['courses']! as List<Object?>;
    final course = (rows.first! as List<Object?>).single! as JsonObject;
    course['classWeekDetails'] = ',2-18,';
    final parsed = SchoolParser.timetable(input).courses.single;
    expect(parsed.teachingWeeks, '2-18');
    expect(parsed.weekNumbers, {for (var week = 2; week <= 18; week++) week});
    course['classWeekDetails'] = '1, 3 - 5 ,8,5,9-7,x-9,10-y,0-2,9-61,12-12';
    expect(SchoolParser.timetable(input).courses.single.weekNumbers, {
      1,
      3,
      4,
      5,
      8,
      12,
    });
    course['classWeekDetails'] = '4,61';
    expect(() => SchoolParser.timetable(input), invalid);
  });
}

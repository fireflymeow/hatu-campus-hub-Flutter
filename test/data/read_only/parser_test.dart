import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/execution/execution_plan.dart';

JsonObject envelope(Object? data) => {'code': 1, 'data': data};
JsonObject grades(List<Object?> rows, [Object? average]) => envelope([
  {'achievement': rows, 'pjxfjd': average},
]);
final invalid = isA<SchoolResponseException>();
void main() {
  group('成绩', () {
    test('保留文字成绩、学分和平均绩点原文', () {
      final r = parseGrades(
        grades([
          {'fraction': '优秀', 'credit': 2.5},
          {'fraction': '080.00', 'credit': 3},
        ], 0),
      );
      expect(r.courses.map((c) => c.score), ['优秀', '080.00']);
      expect(r.courses.map((c) => c.credit), ['2.5', '3']);
      expect(r.averageGpa, '0');
      expect(r.courses.first.semester, '');
      expect(r.courses.first.nature, '');
      expect(parseGrades(grades([], ' 3.00 ')).averageGpa, ' 3.00 ');
    });
    test('合法空成绩与缺失绩点', () {
      expect(parseGrades(grades([])).courses, isEmpty);
      for (final data in [
        grades([]),
        grades([], ' '),
        envelope([
          {'achievement': []},
        ]),
      ]) {
        expect(parseGrades(data).averageGpa, isNull);
      }
    });
    test('非法响应不能解析为空成绩', () {
      for (final body in <JsonObject>[
        <String, Object?>{},
        {...grades([]), 'code': '0'},
        envelope('bad'),
        envelope([]),
        envelope([null]),
        envelope([<String, Object?>{}]),
        envelope([
          {'achievement': null},
        ]),
        grades([null]),
        grades([
          {'fraction': {}},
        ]),
        grades([], []),
      ]) {
        expect(() => parseGrades(body), throwsA(invalid));
      }
      expect(
        () => parseGrades({'code': '0', 'Msg': '未授权访问'}),
        throwsA(isA<SchoolAuthenticationException>()),
      );
    });
    test('缺失和重复 ID 保留全部考试并稳定标识', () {
      final rows = [
        for (final score in ['55', '75'])
          {'cj0708id': 'dup', 'courseName': '同名课', 'fraction': score},
        {'courseName': '同名课'},
        {'courseName': '同名课'},
        {'cj0708id': 'unique', 'courseName': '同名课'},
      ];
      List<String> keys(List<Object?> rows) =>
          parseGrades(grades(rows)).courses.map((c) => c.key).toList();
      final original = keys(rows);
      expect(original.toSet(), hasLength(5));
      expect(keys(rows), original);
      expect(keys([rows[4], rows[1], rows[0]]), [
        original[4],
        original[1],
        original[0],
      ]);
    });
    test('学期降序，组内保持顺序，缺学期置末', () {
      final groups = groupGrades(
        parseGrades(
          grades([
            <String, Object?>{},
            {'curSemesterName': '2025-2026-2'},
            for (final n in ['甲', '乙'])
              {'curSemesterName': '2025-2026-10', 'courseName': n},
          ]),
        ).courses,
      );
      expect(groups.keys, ['2025-2026-10', '2025-2026-2', '']);
      expect(groups.values.first.map((c) => c.name), ['甲', '乙']);
    });
    test('搜索课程名称编号，保留学校绩点', () {
      final r = parseGrades(
        grades([
          {'courseName': '数学', 'kcbh': 'MATH01'},
          {'courseName': '语言', 'kcbh': 'LANG01'},
        ], '3.10'),
      );
      expect(searchGrades(r, ' math ').courses.single.name, '数学');
      expect(searchGrades(r, '语言').courses.single.code, 'LANG01');
      expect(searchGrades(r, '未知').courses, isEmpty);
      expect(searchGrades(r, '未知').averageGpa, '3.10');
      expect(searchGrades(r, ' '), r);
    });
    test('选择器使用 ID，首次成绩的空学期保持为空', () {
      final d = envelope([
        {'semesterId': '1', 'semesterName': '历史学期'},
        {'semesterId': '1'},
        {'semesterId': '2'},
      ]);
      expect(gradeSemesters(d), [
        (id: '1', name: '历史学期'),
        (id: '2', name: '2'),
      ]);
      expect(currentGradeTerm(d), '1');
      expect(currentGradeTerm(envelope([])), isNull);
      expect(
        () => gradeSemesters(envelope([<String, Object?>{}])),
        throwsA(invalid),
      );
      expect(
        parseGrades(grades([<String, Object?>{}])).courses.single.semester,
        '',
      );
    });
    test('两学期三口径生成六个查询键', () {
      final queries = [
        for (final s in ['', '2025-2026-1'])
          for (final mode in GradeMode.values) (semester: s, mode: mode),
      ];
      expect(queries.first.params, {'semester': '', 'type': '1'});
      expect(queries.take(3).map((q) => q.params['type']), ['1', '', '0']);
      expect(queries.map((q) => q.cacheKey).toSet(), hasLength(6));
    });
  });
  group('通知', () {
    test('保留 HTML 原文与数字 ID，本地展开不改已读状态', () {
      final row = {
        'msgId': 42,
        'msgTitle': '测试通知',
        'msgTime': '2099-01-01',
        'msgDes': '<p>正文 &amp; 内容</p><script>bad()</script><style>bad</style>',
      };
      final n = parseNotices(envelope([row])).single;
      expect(n.id, '42');
      expect(n.title, '测试通知');
      expect(n.time, '2099-01-01');
      expect(n.bodyHtml, row['msgDes']);
      expect(noticeBodyText(n.bodyHtml), '正文 & 内容');
      expect(row.containsKey('isRead'), isFalse);
    });
    test('合法空通知', () => expect(parseNotices(envelope([])), isEmpty));
    test('非法通知容器及行', () {
      for (final d in [
        <String, Object?>{},
        [null],
      ]) {
        expect(() => parseNotices(envelope(d)), throwsA(invalid));
      }
    });
    test('缺失或 null 使用缺省值', () {
      expect(
        parseNotices(
          envelope([
            {'msgTitle': null, 'msgDes': null, 'msgId': 'null'},
          ]),
        ).single,
        (id: '', title: '无标题通知', bodyHtml: '', time: ''),
      );
    });
  });
  group('执行计划', () {
    test('按大写原字段读取并保留数字文本', () {
      final courses = executionCourses(
        envelope([
          {
            'COURSENAME': ' 数据结构 ',
            'CREDIT': 3.5,
            'TOTALHOURS': 48,
            'EVALUATIONMODE': '考试',
            'WHETHERTOTEST': '是',
            'COURSEATTRIBUTE': '必修',
            'COURSECODE': 'CS001',
            'COURSEUNITS': null,
          },
        ]),
      );
      expect(courses.single, (
        name: '数据结构',
        credit: '3.5',
        hours: '48',
        evaluation: '考试',
        examination: '是',
        attribute: '必修',
        code: 'CS001',
        department: '',
      ));
      expect(searchExecution(courses, ' cs '), courses);
    });
    test(
      '执行计划用名称去重',
      () => expect(
        executionSemesters(
          envelope([
            {'semesterId': 'id', 'semesterName': ' 学期 '},
            {'semesterName': '学期'},
            null,
            <String, Object?>{},
          ]),
        ),
        ['学期'],
      ),
    );
    test('空结果和非法结构分别处理', () {
      expect(executionCourses(envelope([])), isEmpty);
      for (final d in [
        <String, Object?>{},
        [null],
      ]) {
        expect(() => executionCourses(envelope(d)), throwsA(invalid));
      }
    });
  });
}

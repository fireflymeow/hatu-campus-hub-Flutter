import 'dart:async';

import 'package:hatucampushub/l10n/generated/app_localizations_zh.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/feature_query.dart';
import 'package:hatucampushub/data/app/feature_reader.dart';
import 'package:hatucampushub/data/core/feature_cache.dart';
import 'package:hatucampushub/data/core/feature_response.dart';
import 'package:hatucampushub/data/core/response_meta.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/grade/grades.dart';
import 'package:hatucampushub/data/grade/grades_controller.dart';
import 'package:hatucampushub/data/notice/notices.dart';
import 'package:hatucampushub/data/notice/notice_controller.dart';
import 'package:hatucampushub/data/execution/execution_controller.dart';

typedef Call = ({
  String path,
  Map<String, String> params,
  CancelToken token,
  Completer<FeatureResponse> answer,
});

class Reader implements FeatureReader {
  @override
  int featureGeneration = 0;
  final calls = <Call>[];
  FeatureResponse? saved;
  @override
  Future<FeatureResponse?> cachedFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
  }) async => saved;
  @override
  Future<FeatureResponse> requestFeature(
    String path,
    Map<String, String> params, {
    required ValidateFeature validate,
    bool allowFallback = true,
    CancelToken? cancelToken,
  }) async {
    final c = (
      path: path,
      params: params,
      token: cancelToken!,
      answer: Completer<FeatureResponse>(),
    );
    calls.add(c);
    final r = await c.answer.future;
    validate(r.body);
    return r;
  }

  Iterable<Call> get primary => calls.where((c) => c.path != '/semesterList');
  Iterable<Call> get pickers => calls.where((c) => c.path == '/semesterList');
  void answerPickers() {
    for (final p in pickers.where((c) => !c.answer.isCompleted)) {
      p.answer.complete(
        FeatureResponse({
          'code': 1,
          'data': [
            {'semesterId': 'ID', 'semesterName': '学期'},
          ],
        }),
      );
    }
  }
}

enum Module { grade, notice, execution }

FeatureResponse response(Module m, List<String> names, {int cachedAt = 0}) {
  final rows = [
    for (final n in names)
      {
        switch (m) {
          Module.grade => 'courseName',
          Module.notice => 'msgTitle',
          Module.execution => 'COURSENAME',
        }: n,
      },
  ];
  return FeatureResponse({
    'code': 1,
    'data': m == Module.grade
        ? [
            {'achievement': rows, 'pjxfjd': '3.5'},
          ]
        : rows,
  }, meta: ResponseMeta(cachedAt: cachedAt, refreshFailed: cachedAt > 0));
}

Future<void> tick() => Future.delayed(Duration.zero);
void main() {
  test('执行计划使用现有教务异常文案', () async {
    final strings = AppLocalizationsZh();
    final reader = Reader();
    final controller = ExecutionController(reader);
    addTearDown(controller.dispose);
    final cases = <(Exception, String)>[
      (const SchoolNetworkException(), strings.schoolErrorNetwork),
      (const SchoolRateLimitException(1000), strings.schoolErrorRateLimited),
      (
        const SchoolResponseException.incomplete(),
        strings.coreSchoolErrorIncomplete,
      ),
      (
        const SchoolResponseException.unavailable(),
        strings.coreSchoolErrorUnavailable,
      ),
      (
        const SchoolLoginException(needsCaptcha: true),
        strings.schoolErrorLoginCaptcha,
      ),
      (Exception(), strings.planReadFailed),
    ];
    for (final (error, message) in cases) {
      reader.answerPickers();
      reader.primary.last.answer.completeError(error);
      await controller.pending;
      expect(controller.errorMessage(strings), message);
      if (error != cases.last.$1) controller.refresh();
    }
  });

  for (final m in Module.values) {
    group(m.name, () {
      late Reader reader;
      late FeatureQuery controller;
      void start({bool restored = false}) {
        controller = switch (m) {
          Module.grade => GradesController(
            reader,
            initialQuery: (
              semester: restored ? '历史' : '',
              mode: GradeMode.best,
            ),
          ),
          Module.notice => NoticeController(
            reader,
            initialQuery: restored
                ? NoticeCategory.read
                : NoticeCategory.unread,
          ),
          Module.execution => ExecutionController(reader),
        };
        addTearDown(controller.dispose);
      }

      setUp(() {
        reader = Reader();
      });
      List<String> names() => switch (controller) {
        GradesController c => c.result!.courses.map((r) => r.name).toList(),
        NoticeController c => c.result!.map((r) => r.title).toList(),
        ExecutionController c => c.result!.map((r) => r.name).toList(),
        _ => throw StateError('controller'),
      };
      Map<String, String> params(bool selected) => switch (m) {
        Module.grade => {'semester': selected ? '历史' : '', 'type': '1'},
        Module.notice => {'msgType': selected ? '2' : '1'},
        Module.execution => {'semester': selected ? '历史' : ''},
      };
      test('首次加载默认查询并保留顺序和来源', () async {
        start();
        await tick();
        expect(reader.primary.single.params, params(false));
        reader.answerPickers();
        reader.primary.single.answer.complete(response(m, ['数学', '英语']));
        await controller.pending;
        expect(names(), ['数学', '英语']);
        expect(controller.issue, isNull);
        expect(controller.loading, isFalse);
        expect(controller.fromCache, isFalse);
        expect(controller.timestamp, m == Module.grade ? greaterThan(0) : 0);
        if (m == Module.grade) {
          expect((controller as GradesController).result!.averageGpa, '3.5');
          expect((controller as GradesController).semesters.single.id, 'ID');
        }
        if (m == Module.execution) {
          expect(controller.semesters, ['学期']);
        }
      });
      test('回退保留旧数据和缓存时间并报告失败', () async {
        start();
        await tick();
        reader.answerPickers();
        reader.primary.single.answer.complete(
          response(m, ['旧数据'], cachedAt: 1700000000),
        );
        await controller.pending;
        expect(names(), ['旧数据']);
        expect(controller.timestamp, 1700000000);
        expect(controller.fromCache, isTrue);
        expect(
          controller.issue,
          m == Module.grade ? ReadIssue.cachedOnly : ReadIssue.refreshFailed,
        );
      });
      test('认证失败进入重登', () async {
        start();
        await tick();
        reader.answerPickers();
        reader.primary.single.answer.completeError(
          const SchoolAuthenticationException(),
        );
        await controller.pending;
        expect(controller.issue, ReadIssue.authentication);
        expect(
          controller.errorMessage(AppLocalizationsZh()),
          AppLocalizationsZh().schoolErrorSessionExpired,
        );
        expect(controller.result, isNull);
      });
      test('意外错误保留原因与模块提示状态', () async {
        final error = Exception(
          m == Module.execution ? '教务系统超时' : 'socket closed',
        );
        start();
        await tick();
        reader.answerPickers();
        reader.primary.single.answer.completeError(error);
        await controller.pending;
        expect(controller.issue, ReadIssue.refreshFailed);
        expect(controller.cause, same(error));
        expect(controller.errorMessage(AppLocalizationsZh()), switch (m) {
          Module.grade => '成绩没同步上',
          Module.notice => '通知没同步上',
          Module.execution => '教务系统超时',
        });
      });
      test('切换后丢弃迟到结果并取消底层请求', () async {
        start();
        await tick();
        final old = reader.primary.single;
        final previous = controller.pending;
        switch (controller) {
          case final GradesController c:
            c.select((semester: '历史', mode: GradeMode.best));
          case final NoticeController c:
            c.select(NoticeCategory.read);
          case final ExecutionController c:
            c.select('历史');
        }
        expect(old.token.isCancelled, isTrue);
        expect(controller.result, isNull);
        await tick();
        expect(reader.primary.map((c) => c.params), [
          params(false),
          params(true),
        ]);
        reader.answerPickers();
        reader.primary.last.answer.complete(response(m, ['新课']));
        await controller.pending;
        old.answer.complete(response(m, ['旧课']));
        await previous;
        expect(names(), ['新课']);
        expect(controller.issue, isNull);
      });
      test('手动刷新保留已有结果，收到新结果后替换', () async {
        start();
        await tick();
        reader.answerPickers();
        reader.primary.single.answer.complete(response(m, ['旧']));
        await controller.pending;
        controller.refresh();
        expect(controller.loading, isTrue);
        expect(names(), ['旧']);
        await tick();
        expect(reader.primary.length, 2);
        reader.answerPickers();
        reader.primary.last.answer.complete(response(m, ['新']));
        await controller.pending;
        expect(names(), ['新']);
      });
      if (m != Module.execution) {
        test('恢复的筛选用于第一条请求', () async {
          start(restored: true);
          await tick();
          expect(reader.primary.single.params, params(true));
          reader.answerPickers();
          reader.primary.single.answer.complete(response(m, ['恢复']));
          await controller.pending;
          expect(names(), ['恢复']);
        });
        test('重选不重新请求，手动刷新重新请求', () async {
          start();
          await tick();
          reader.answerPickers();
          reader.primary.single.answer.complete(response(m, []));
          await controller.pending;
          controller.select(controller.query);
          expect(reader.primary.length, 1);
          controller.refresh();
          await tick();
          reader.answerPickers();
          expect(reader.primary.length, 2);
          expect(reader.pickers.length, m == Module.grade ? 2 : 0);
          reader.primary.last.answer.complete(response(m, []));
          await controller.pending;
        });
      }
      if (m != Module.notice) {
        test('学期列表失败不遮挡课程', () async {
          start();
          await tick();
          reader.pickers.single.answer.completeError(Exception());
          reader.primary.single.answer.complete(response(m, ['数学']));
          await controller.pending;
          expect(controller.semesterError, isTrue);
          expect(controller.issue, isNull);
          expect(names(), ['数学']);
        });
      }
      if (m == Module.grade) {
        test('先展示本地成绩，再报告学校读取失败', () async {
          reader.saved = response(m, ['旧成绩'], cachedAt: 42);
          start();
          await tick();
          expect(names(), ['旧成绩']);
          expect(controller.loading, isTrue);
          reader.answerPickers();
          reader.primary.single.answer.completeError(
            const SchoolNetworkException(),
          );
          await controller.pending;
          expect(names(), ['旧成绩']);
          expect(controller.timestamp, 42);
          expect(controller.issue, ReadIssue.refreshFailed);
        });
      }
      if (m == Module.execution) {
        test('交替调整返回顺序，选择器和课程互不覆盖', () async {
          start();
          for (var i = 0; i < 10; i++) {
            if (i > 0) controller.refresh();
            await tick();
            if (i.isEven) {
              reader.answerPickers();
              await tick();
            }
            reader.primary.last.answer.complete(response(m, ['课程$i']));
            await tick();
            reader.answerPickers();
            await controller.pending;
            expect(names(), ['课程$i']);
            expect(controller.semesters, ['学期']);
          }
        });
      }
    });
  }
}

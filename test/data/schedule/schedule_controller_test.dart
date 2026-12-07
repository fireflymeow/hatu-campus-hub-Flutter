import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/homework/homework_aggregator.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/schedule/schedule_controller.dart';
import 'package:hatucampushub/data/schedule/schedule_import_api.dart';
import 'package:hatucampushub/data/schedule/schedule_models.dart';
import 'package:hatucampushub/data/schedule/schedule_store.dart';

final day = DateTime.utc(2026, 9, 28);

ScheduleTask task(
  String id, {
  String? title,
  String category = '其他',
  DateTime? date,
  String? time,
  bool unscheduled = false,
  RepeatRule? repeat,
  bool done = false,
  List<ScheduleSubtask> subtasks = const [],
}) => ScheduleTask(
  id: id,
  title: title ?? id,
  when: unscheduled
      ? const ScheduleUnscheduled()
      : ScheduleOnDay(date ?? day, time: time),
  category: category,
  repeat: repeat,
  done: done,
  subtasks: subtasks,
);

class Store implements ScheduleStore {
  final Map<ScheduleOwner, ScheduleData> storeData = {};
  final Map<ScheduleOwner, int> revisions = {};
  ScheduleData get data =>
      storeData[AccountScheduleOwner('a')] ?? ScheduleData();
  set data(ScheduleData value) {
    storeData[AccountScheduleOwner('a')] = value;
  }

  int get writes => revisions[AccountScheduleOwner('a')] ?? 0;
  set writes(int value) {
    revisions[AccountScheduleOwner('a')] = value;
  }

  int reads = 0;
  Completer<void>? gate;
  bool failNext = false;

  @override
  Future<ScheduleSnapshot> read(ScheduleOwner owner) async {
    reads++;
    return (
      revision: revisions[owner] ?? 0,
      data: storeData[owner] ?? ScheduleData(),
    );
  }

  @override
  Future<int> save(
    ScheduleOwner owner,
    int revision,
    ScheduleData next,
    bool Function() current,
  ) async {
    final gate = this.gate;
    if (gate != null) await gate.future;
    expect(current(), true);
    expect(revision, revisions[owner] ?? 0);
    if (failNext) {
      failNext = false;
      throw StateError('write failed');
    }
    storeData[owner] = next;
    final nextRev = revision + 1;
    revisions[owner] = nextRev;
    return nextRev;
  }

  @override
  Future<int> guestContentCount() async {
    final guest = storeData[const GuestScheduleOwner()];
    if (guest == null) return 0;
    return guest.tasks.length + guest.homeworkOverlays.length;
  }

  @override
  Future<ScheduleSnapshot> mergeGuestIntoAccount(
    String account, {
    required bool discardOnly,
    required bool Function() current,
  }) async {
    final owner = AccountScheduleOwner(account);
    final accData = storeData[owner] ?? ScheduleData();
    final accRev = revisions[owner] ?? 0;
    final guestData = storeData[const GuestScheduleOwner()] ?? ScheduleData();
    storeData.remove(const GuestScheduleOwner());
    revisions.remove(const GuestScheduleOwner());
    if (discardOnly ||
        (guestData.tasks.isEmpty && guestData.homeworkOverlays.isEmpty)) {
      return (revision: accRev, data: accData);
    }
    final merged = ScheduleData(
      [...accData.tasks, ...guestData.tasks],
      [...accData.customCategories, ...guestData.customCategories],
      {...accData.homeworkOverlays, ...guestData.homeworkOverlays}.values,
    );
    final nextRev = accRev + 1;
    storeData[owner] = merged;
    revisions[owner] = nextRev;
    return (revision: nextRev, data: merged);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSession extends Fake implements HomeworkPlatformSession {
  _FakeSession(this.manifest);

  @override
  final HomeworkPluginManifest manifest;
}

AggregatedHomeworkTodo _todo(
  String pluginId,
  String taskId, {
  DateTime? deadline,
}) {
  final session = _FakeSession(
    HomeworkPluginManifest(
      id: pluginId,
      name: pluginId,
      shortName: pluginId,
      loginUrl: 'https://example.invalid',
      loginTitle: 'login',
      loginHint: 'hint',
    ),
  );
  final course = UnifiedHomeworkCourse(
    pluginId: pluginId,
    courseId: 'c1',
    title: '高数',
  );
  final hwTask = UnifiedHomeworkTask(
    pluginId: pluginId,
    courseId: 'c1',
    courseTitle: '高数',
    taskId: taskId,
    title: '作业$taskId',
    kind: HomeworkTaskKind.assignment,
    status: HomeworkTaskStatus.pending,
    deadline: deadline,
  );
  return AggregatedHomeworkTodo(session: session, course: course, task: hwTask);
}

class Speech implements ScheduleSpeechInput {
  final result = Completer<String?>();
  bool cancelled = false;
  @override
  Future<String?> finalTranscript({required String locale}) {
    expect(locale, 'zh-CN');
    return result.future;
  }

  @override
  void cancel() {
    cancelled = true;
  }
}

void main() {
  late Store store;
  late ScheduleController h;
  var calls = 0, active = true;
  late ScheduleImporter importer;
  final savedNotifications = <String>[];

  Future<void> start({String account = 'a'}) async {
    h = ScheduleController(
      ScheduleOwner.fromAccount(account),
      store,
      (s, t) {
        calls++;
        return importer(s, t);
      },
      current: () => active,
      onSaved: (acc) async => savedNotifications.add(acc),
    );
    addTearDown(h.dispose);
    await h.load();
  }

  setUp(() {
    calls = 0;
    active = true;
    savedNotifications.clear();
    store = Store();
    importer = (s, t) async => (
      tasks: [
        task('a', category: '社团'),
        task('b'),
      ],
      raw: 'raw',
    );
  });

  test('迟到旧序号跳过，失败不推进序号', () async {
    final w = ScheduleWriteState();
    final old = w.issue(), newer = w.issue();
    final saves = <int>[];
    await expectLater(
      w.write(newer, () async => throw StateError('fail')),
      throwsStateError,
    );
    await w.write(old, () async {
      saves.add(old);
    });
    await w.write(newer, () async {
      saves.add(newer);
    });
    await w.write(old, () async {
      saves.add(old);
    });
    expect(saves, [old, newer]);
  });

  test('五次交叠提交串行', () async {
    final w = ScheduleWriteState();
    var concurrent = 0, total = 0;
    await Future.wait(
      List.generate(
        5,
        (_) => w.write(w.issue(), () async {
          expect(++concurrent, 1);
          await Future<void>.delayed(Duration.zero);
          concurrent--;
          total++;
        }),
      ),
    );
    expect(total, 5);
    expect(concurrent, 0);
  });

  test('加载任务和类别', () async {
    store.data = ScheduleData([task('x')], ['社团']);
    await start();
    expect(h.loaded, true);
    expect(h.data.tasks.single.id, 'x');
    expect(h.data.customCategories, ['社团']);
  });

  test('访客编辑直接持久化到访客槽', () async {
    await start(account: '');
    expect(h.isGuest, isTrue);
    expect(h.data.tasks, isEmpty);
    await h.saveTask(task('g'));
    expect(h.data.tasks.single.id, 'g');
    expect(store.revisions[const GuestScheduleOwner()], 1);
    expect(store.storeData[const GuestScheduleOwner()]!.tasks.single.id, 'g');
    expect(savedNotifications, ['']);
  });

  test('登录后探测待合并访客数据并支持合并与放弃', () async {
    store.storeData[const GuestScheduleOwner()] = ScheduleData([
      task('g1', unscheduled: true),
    ]);
    await start(account: 'a');
    expect(h.pendingGuestCount, 1);
    await h.resolveGuestMerge(merge: true);
    expect(h.pendingGuestCount, 0);
    expect(h.data.tasks.single.id, 'g1');
    expect(savedNotifications, ['a']);

    savedNotifications.clear();
    store.storeData[const GuestScheduleOwner()] = ScheduleData([
      task('g2', unscheduled: true),
    ]);
    await h.reload();
    expect(h.pendingGuestCount, 1);
    await h.resolveGuestMerge(merge: false);
    expect(h.pendingGuestCount, 0);
    expect(h.data.tasks.map((t) => t.id), ['g1']);
    expect(savedNotifications, isEmpty);
  });

  test('合并访客数据时排队的新任务和完成操作保留合并后的任务', () async {
    store.data = ScheduleData([task('account')]);
    store.storeData[const GuestScheduleOwner()] = ScheduleData([task('guest')]);
    await start(account: 'a');

    final merge = h.resolveGuestMerge(merge: true);
    final added = h.saveTask(task('new'));
    final changed = h.toggle('account', day);
    await Future.wait([merge, added, changed]);

    expect(store.storeData[const GuestScheduleOwner()], isNull);
    expect(store.data.tasks.map((t) => t.id), ['account', 'guest', 'new']);
    expect(store.data.tasks.first.done, isTrue);
    expect(h.data.tasks, store.data.tasks);
  });

  test('完成恰写一次，幂等完成与子任务、改期、作业覆盖层操作保持互不覆盖', () async {
    final overlay = HomeworkScheduleOverlay(
      pluginId: 'cx',
      courseId: 'c1',
      taskId: 'hw1',
      plannedDate: day.subtract(const Duration(days: 1)),
      plannedTime: '18:00',
    );
    store.data = ScheduleData(
      [
        task('x', subtasks: [(id: 's1', title: '一', done: false)]),
      ],
      const [],
      [overlay],
    );
    await start();
    await h.markDone('x', day);
    expect(store.writes, 1);
    expect(h.data.tasks.single.done, isTrue);
    await h.markDone('x', day);
    expect(store.writes, 1);

    await h.toggleSubtask('x', 's1');
    expect(h.data.tasks.single.subtasks.single.done, isTrue);
    expect(h.data.homeworkOverlays.length, 1);

    await h.rescheduleTask('x', const ScheduleUnscheduled());
    expect(h.data.tasks.single.isUnscheduled, isTrue);

    final nextOverlay = overlay.copyWith(plannedDate: day);
    await h.upsertHomeworkOverlay(nextOverlay);
    expect(h.data.homeworkOverlays[overlay.key]?.plannedDate, day);
    await h.removeHomeworkOverlay(overlay.key);
    expect(h.data.homeworkOverlays, isEmpty);
  });

  test('顺延逾期个人日程与已排期作业到今天仅提交一次', () async {
    final yesterday = day.subtract(const Duration(days: 2));
    final overduePersonal = task('p1', date: yesterday, time: '14:00');
    final repeatingOld = task(
      'pRep',
      date: yesterday,
      repeat: RepeatRule(RepeatKind.daily),
    );
    final doneOld = task('pDone', date: yesterday, done: true);
    final overdueOverlay = HomeworkScheduleOverlay(
      pluginId: 'cx',
      courseId: 'c1',
      taskId: 'hw1',
      plannedDate: yesterday,
      plannedTime: '20:00',
    );
    store.data = ScheduleData(
      [overduePersonal, repeatingOld, doneOld],
      const [],
      [overdueOverlay],
    );
    await start();
    final writesBefore = store.writes;
    final moved = await h.rolloverOverdueToToday(day, [
      _todo('cx', 'hw1'),
    ], DateTime.utc(2026, 9, 28, 2));
    expect(moved, 2);
    expect(store.writes, writesBefore + 1);
    final updatedPersonal = h.data.tasks.firstWhere((t) => t.id == 'p1');
    expect(updatedPersonal.date, day);
    expect(updatedPersonal.time, '14:00');
    expect(h.data.homeworkOverlays['hw:cx:c1:hw1']?.plannedDate, day);

    final movedAgain = await h.rolloverOverdueToToday(day, [
      _todo('cx', 'hw1'),
    ], DateTime.utc(2026, 9, 28, 2));
    expect(movedAgain, 0);
    expect(store.writes, writesBefore + 1);
  });

  test('快速更改保存最终顺序', () async {
    store.data = ScheduleData([task('x')]);
    await start();
    await Future.wait([for (var i = 0; i < 3; i++) h.toggle('x', day)]);
    expect(store.data.tasks.single.done, true);
    expect(store.writes, 3);
  });

  testWidgets('4999 毫秒撤销恢复原索引', (tester) async {
    store.data = ScheduleData([task('a'), task('b'), task('c')]);
    await start();
    await h.delete('b', allowUndo: true);
    expect(store.data.tasks.map((t) => t.id), ['a', 'c']);
    await tester.pump(const Duration(milliseconds: 4999));
    await h.undo();
    expect(store.data.tasks.map((t) => t.id), ['a', 'b', 'c']);
    expect(store.writes, 2);
    await tester.pump(const Duration(milliseconds: 2));
    expect(h.undoTask, isNull);
  });

  testWidgets('同一 ID 不延长窗口', (tester) async {
    store.data = ScheduleData([task('x')]);
    await start();
    await h.delete('x', allowUndo: true);
    await tester.pump(const Duration(seconds: 4));
    await h.delete('x', allowUndo: true);
    await tester.pump(const Duration(seconds: 1));
    expect(h.undoTask, isNull);
  });

  testWidgets('五秒过期只保留最近删除', (tester) async {
    store.data = ScheduleData([task('x'), task('y')]);
    await start();
    await h.delete('x', allowUndo: true);
    await h.delete('y', allowUndo: true);
    expect(h.undoTask!.id, 'y');
    await tester.pump(const Duration(milliseconds: 5001));
    await h.undo();
    expect(store.data.tasks, isEmpty);
  });

  test('新增、编辑与登记分类', () async {
    await start();
    await h.saveTask(task('a', category: '社团'));
    await h.saveTask(task('b', category: '作业'));
    await h.saveTask(task('a', title: '修改', category: '社团'));
    expect(store.data.tasks.map((t) => t.title), ['修改', 'b']);
    expect(store.data.customCategories, ['社团']);
  });

  test('编辑器直接删除', () async {
    store.data = ScheduleData([task('x')]);
    await start();
    await h.delete('x');
    expect(store.writes, 1);
    expect(store.data.tasks, isEmpty);
    expect(h.undoTask, isNull);
  });

  test('导入透传课程列表到支持课程提示的 importer', () async {
    List<String>? capturedCourses;
    final richController = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      (
        String text,
        CancelToken token, {
        List<String> courseNames = const [],
      }) async {
        capturedCourses = courseNames;
        return (tasks: [task('c')], raw: 'raw');
      },
      current: () => true,
    );
    addTearDown(richController.dispose);
    await richController.load();
    await richController.runImport('交作业', courseNames: const ['高等数学', '数据结构']);
    expect(capturedCourses, ['高等数学', '数据结构']);
  });

  test('导入失败无回调或写入', () async {
    importer = (_, _) async =>
        throw const ImportFailure(ImportIssue.missingKey);
    await start();
    await h.runImport('导入', onReady: () => fail('unexpected'));
    expect(h.importError!.issue, ImportIssue.missingKey);
    expect(h.importing, false);
    expect(h.preview, isNull);
    expect(store.writes, 0);
  });

  test('预览确认才一次写入', () async {
    await start();
    var ready = 0;
    await h.runImport(' 导入 ', onReady: () => ready++);
    expect(ready, 1);
    expect(h.summary, '导入');
    expect(h.preview, hasLength(2));
    expect(store.writes, 0);
    await h.confirmImport();
    expect(store.writes, 1);
    expect(store.data.customCategories, ['社团']);
    expect(h.preview, isNull);
    expect(h.summary, isEmpty);
  });

  test('确认跳过已有 ID', () async {
    store.data = ScheduleData([task('a', title: '原有')]);
    await start();
    await h.runImport('x');
    await h.confirmImport();
    expect(store.data.tasks.map((t) => t.title), ['原有', 'b']);
  });

  test('预览增删仅影响待确认内容', () async {
    await start();
    await h.runImport('x');
    h.editPreview(task('a', title: '修改'));
    h.deletePreview('b');
    expect(store.writes, 0);
    await h.confirmImport();
    expect(store.data.tasks.single.title, '修改');
    expect(store.writes, 1);
  });

  test('删除预览任务不写入已保存日程', () async {
    await start();
    await h.runImport('x');
    h.deletePreview('a');
    expect(h.preview!.single.id, 'b');
    expect(store.writes, 0);
  });

  test('关闭清空原句、预览与错误', () async {
    await start();
    await h.runImport('x');
    h.dismissPreview();
    expect(h.preview, isNull);
    expect(h.summary, '');
    expect(h.importError, isNull);
  });

  test('配置引导', () async {
    await start();
    expect(h.ensureImportReady(false), false);
    expect(h.guideOpen, true);
    h.closeGuide();
    expect(h.guideOpen, false);
    expect(h.ensureImportReady(true), true);
  });

  test('空输入与并发重入', () async {
    final result = Completer<ImportResult>();
    importer = (_, _) => result.future;
    await start();
    await h.runImport(' ');
    expect(calls, 0);
    expect(h.importing, false);
    final request = h.runImport('x');
    await h.runImport('y');
    expect(calls, 1);
    result.complete((tasks: [task('x')], raw: ''));
    await request;
  });

  test('释放后异步加载不能发布结果', () async {
    final holder = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      importer,
      current: () => true,
    );
    final loading = holder.load();
    holder.dispose();
    await loading;
    expect(holder.loaded, false);
  });

  test('语音空结果或权限拒绝保留文字入口', () async {
    await start();
    await h.listen(Speech()..result.complete('  '), configured: true);
    expect(h.speechError, ScheduleSpeechIssue.noMatch);
    final denied = Speech();
    final listening = h.listen(denied, configured: true);
    denied.result.completeError(
      const ScheduleSpeechFailure(ScheduleSpeechIssue.permission),
    );
    await listening;
    expect(h.speechError, ScheduleSpeechIssue.permission);
    expect(calls, 0);
    await h.runImport('文字');
    expect(h.summary, '文字');
  });

  test('换号过滤迟到导入', () async {
    final result = Completer<ImportResult>();
    importer = (_, _) => result.future;
    await start();
    final request = h.runImport('x');
    active = false;
    result.complete((tasks: [task('x')], raw: ''));
    await request;
    expect(h.preview, isNull);
    expect(store.writes, 0);
  });

  test('语音转写走相同预览，取消后忽略迟到结果', () async {
    await start();
    final first = Speech();
    final listening = h.listen(first, configured: true);
    h.cancelSpeech();
    expect(first.cancelled, true);
    first.result.complete('晚到');
    await listening;
    expect(calls, 0);
    final second = Speech()..result.complete(' 语音 ');
    await h.listen(second, configured: true);
    expect(h.summary, '语音');
    expect(store.writes, 0);
  });

  testWidgets('释放后划删不建计时器也不留撤销项', (tester) async {
    store.data = ScheduleData([task('x')]);
    final holder = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      importer,
      current: () => true,
    );
    await holder.load();
    holder.dispose();
    expect(() => holder.delete('x', allowUndo: true), throwsStateError);
    expect(holder.undoTask, isNull);
    expect(holder.data.tasks, hasLength(1));
    expect(store.writes, 0);
  });

  test('失效后确认导入不清预览也不写盘', () async {
    await start();
    await h.runImport('x');
    active = false;
    expect(() => h.confirmImport(), throwsStateError);
    expect(h.preview, hasLength(2));
    expect(store.writes, 0);
  });

  test('失效后预览与引导操作不改状态也不通知', () async {
    await start();
    await h.runImport('x');
    var notes = 0;
    h.addListener(() => notes++);
    active = false;
    h.editPreview(task('a', title: '修改'));
    h.deletePreview('a');
    h.dismissPreview();
    h.closeGuide();
    expect(h.ensureImportReady(false), false);
    expect(notes, 0);
    expect(h.guideOpen, false);
    expect(h.preview!.map((t) => t.title), ['a', 'b']);
  });

  test('未加载完成时不启动语音识别', () async {
    final holder = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      importer,
      current: () => true,
    );
    addTearDown(holder.dispose);
    final speech = Speech();
    await holder.listen(speech, configured: true);
    expect(holder.listening, isFalse);
    expect(speech.result.isCompleted, isFalse);
  });

  test('语音状态可观察，导入前释放识别器并透传就绪回调', () async {
    final result = Completer<ImportResult>();
    importer = (_, _) => result.future;
    await start();
    var ready = 0, notes = 0;
    h.addListener(() => notes++);
    final speech = Speech();
    final listening = h.listen(
      speech,
      configured: true,
      onReady: () => ready++,
    );
    expect(h.listening, isTrue);
    notes = 0;
    speech.result.complete('语音');
    await Future<void>.delayed(Duration.zero);
    expect(h.listening, isFalse);
    expect(notes, greaterThan(0));
    expect(calls, 1);
    result.complete((tasks: [task('a')], raw: ''));
    await listening;
    expect(ready, 1);
    expect(h.summary, '语音');
  });

  test('取消语音立即清除监听态并通知', () async {
    await start();
    var notes = 0;
    h.addListener(() => notes++);
    final speech = Speech();
    final listening = h.listen(speech, configured: true);
    expect(h.listening, isTrue);
    notes = 0;
    h.cancelSpeech();
    expect(speech.cancelled, isTrue);
    expect(h.listening, isFalse);
    expect(notes, greaterThan(0));
    speech.result.complete('晚到');
    await listening;
    expect(calls, 0);
  });

  test('取消在飞导入复位加载态，迟到结果与错误都不落地', () async {
    final result = Completer<ImportResult>();
    CancelToken? token;
    importer = (_, t) {
      token = t;
      return result.future;
    };
    await start();
    final request = h.runImport('x');
    await Future<void>.delayed(Duration.zero);
    expect(h.importing, isTrue);

    h.cancelImport();
    expect(token!.isCancelled, isTrue);
    expect(h.importing, isFalse);
    expect(h.preview, isNull);

    result.complete((tasks: [task('a')], raw: ''));
    await request;
    expect(h.preview, isNull);
    expect(h.importError, isNull);
    expect(h.importing, isFalse);

    // 取消后按钮恢复可用，可再次发起导入。
    importer = (_, _) async => (tasks: [task('b')], raw: '');
    await h.runImport('y');
    expect(h.summary, 'y');
    expect(h.preview!.single.id, 'b');
  });

  test('取消后再发起导入，旧请求收尾不覆盖新请求加载态', () async {
    final first = Completer<ImportResult>(), second = Completer<ImportResult>();
    var round = 0;
    importer = (_, _) => round++ == 0 ? first.future : second.future;
    await start();
    final a = h.runImport('a');
    await Future<void>.delayed(Duration.zero);
    h.cancelImport();
    final b = h.runImport('b');
    await Future<void>.delayed(Duration.zero);
    expect(h.importing, isTrue);
    first.complete((tasks: [task('a')], raw: ''));
    await a;
    expect(h.importing, isTrue);
    second.complete((tasks: [task('b')], raw: ''));
    await b;
    expect(h.importing, isFalse);
    expect(h.preview!.single.id, 'b');
  });

  test('确认导入写入失败保留预览并回滚内存，重试成功后落盘', () async {
    store.data = ScheduleData([task('keep')]);
    await start();
    await h.runImport('x');
    expect(h.preview, hasLength(2));

    store.failNext = true;
    await expectLater(h.confirmImport(), throwsStateError);
    expect(h.preview, hasLength(2));
    expect(h.summary, 'x');
    expect(h.data.tasks.map((t) => t.id), ['keep']);
    expect(store.writes, 0);

    await h.confirmImport();
    expect(store.data.tasks.map((t) => t.id), ['keep', 'a', 'b']);
    expect(h.preview, isNull);
    expect(store.writes, 1);
  });

  test('清理残留导入错误，无错误时不通知', () async {
    importer = (_, _) async => throw const ImportFailure(ImportIssue.noTasks);
    await start();
    await h.runImport('x');
    expect(h.importError!.issue, ImportIssue.noTasks);
    var notes = 0;
    h.addListener(() => notes++);
    h.clearImportError();
    expect(h.importError, isNull);
    expect(notes, 1);
    h.clearImportError();
    expect(notes, 1);
  });

  test('释放时取消在飞导入请求', () async {
    final result = Completer<ImportResult>();
    CancelToken? token;
    final holder = ScheduleController(AccountScheduleOwner('a'), store, (_, t) {
      token = t;
      return result.future;
    }, current: () => true);
    await holder.load();
    final request = holder.runImport('x');
    await Future<void>.delayed(Duration.zero);
    holder.dispose();
    expect(token!.isCancelled, isTrue);
    result.complete((tasks: [task('a')], raw: ''));
    await request;
    expect(holder.preview, isNull);
  });

  test('失效后取消与清理错误不改状态也不通知', () async {
    await start();
    await h.runImport('x');
    var notes = 0;
    h.addListener(() => notes++);
    active = false;
    h.cancelImport();
    h.clearImportError();
    h.dismissPreview();
    expect(notes, 0);
    expect(h.preview, hasLength(2));
  });

  test('失效后 load 与 reload 不读库', () async {
    store.data = ScheduleData([task('x')]);
    final holder = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      importer,
      current: () => active,
    );
    addTearDown(holder.dispose);
    await holder.load();
    expect(store.reads, 1);
    active = false;
    await holder.load();
    await holder.reload();
    expect(store.reads, 1);
    expect(holder.loaded, isTrue);
    final late = ScheduleController(
      AccountScheduleOwner('a'),
      store,
      importer,
      current: () => active,
    );
    addTearDown(late.dispose);
    await late.load();
    expect(store.reads, 1);
    expect(late.loaded, isFalse);
  });

  test('reload 排在在途写之后读取，不覆盖已重载结果', () async {
    store.data = ScheduleData([task('x')]);
    await start();
    final gate = store.gate = Completer<void>();
    final saving = h.saveTask(task('y'));
    await Future<void>.delayed(Duration.zero);
    final reloading = h.reload();
    await Future<void>.delayed(Duration.zero);
    expect(store.reads, 1);
    gate.complete();
    await saving;
    await reloading;
    expect(store.reads, 2);
    expect(h.data.tasks.map((t) => t.id), ['x', 'y']);
  });

  test('reload 保留仍在倒计时的撤销，任务重新出现才清除', () async {
    store.data = ScheduleData([task('x'), task('y')]);
    await start();
    await h.delete('x', allowUndo: true);
    expect(h.undoTask?.id, 'x');
    // 无关的写入失败触发 reload：被删任务仍未出现，撤销条保留。
    await h.reload();
    expect(h.undoTask?.id, 'x');
    await h.undo();
    expect(h.data.tasks.map((t) => t.id), ['x', 'y']);
    // 外部把任务写回后 reload：撤销已失去意义。
    await h.delete('x', allowUndo: true);
    store.data = ScheduleData([task('x'), task('y')]);
    await h.reload();
    expect(h.undoTask, isNull);
  });

  test('写冲突后重载同步已提交的 revision', () async {
    store.data = ScheduleData([task('x')]);
    await start();
    store.writes = 3;
    store.data = ScheduleData([task('y')]);
    await h.reload();
    expect(h.data.tasks.single.id, 'y');
    await h.saveTask(task('z'));
    expect(store.data.tasks.map((t) => t.id), ['y', 'z']);
    expect(store.writes, 4);
  });

  test('不存在的 ID 切换不抛也不写', () async {
    store.data = ScheduleData([task('x')]);
    await start();
    await h.toggle('missing', day);
    expect(store.writes, 0);
    expect(h.data.tasks.single.done, isFalse);
  });
}

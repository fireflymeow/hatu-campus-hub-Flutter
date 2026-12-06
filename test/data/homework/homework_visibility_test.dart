import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_visibility.dart';

class _MemoryAppStore implements AppStore {
  final preferences = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => preferences[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    preferences[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    preferences.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UnifiedHomeworkTask _task(String id) => UnifiedHomeworkTask(
  pluginId: 'plugin/a',
  courseId: 'course/1',
  courseTitle: '课程',
  taskId: id,
  title: '作业 $id',
  kind: HomeworkTaskKind.assignment,
  status: HomeworkTaskStatus.pending,
);

UnifiedHomeworkCourse _course() => UnifiedHomeworkCourse(
  pluginId: 'plugin/a',
  courseId: 'course/1',
  title: '课程',
  tasks: [_task('task/1'), _task('task/2')],
);

void main() {
  test('隐藏 key 使用稳定编码身份并可无损读写', () {
    final taskKey = homeworkHiddenTaskKey(
      pluginId: 'plugin/a',
      courseId: 'course/1',
      taskId: 'task/1',
    );
    final courseKey = homeworkHiddenCourseKey(
      pluginId: 'plugin/a',
      courseId: 'course/1',
    );
    expect(taskKey, 'task.cGx1Z2luL2E.Y291cnNlLzE.dGFzay8x');
    expect(courseKey, 'course.cGx1Z2luL2E.Y291cnNlLzE');
    expect(taskKey, isNot(contains('/')));
    expect(courseKey, isNot(contains('/')));

    const entry = HomeworkHiddenTaskEntry(
      pluginId: 'plugin/a',
      courseId: 'course/1',
      taskId: 'task/1',
      platformName: '平台',
      courseTitle: '课程',
      taskTitle: '作业',
      hiddenAt: 1,
    );
    final stored = jsonEncode(
      HomeworkVisibilityState.empty.hideTask(entry).toJson(),
    );
    final restored = HomeworkVisibilityState.fromStored(stored);
    expect(restored.tasks.keys, [taskKey]);
    expect(restored.hidesTask(_task('task/1')), isTrue);
    expect(restored.entries.single.title, '作业');
  });

  test('单任务隐藏只影响该任务，课程隐藏过滤全部待办并支持恢复', () {
    final course = _course();
    final taskHidden = HomeworkVisibilityState.empty.hideTask(
      HomeworkHiddenTaskEntry(
        pluginId: course.pluginId,
        courseId: course.courseId,
        taskId: 'task/1',
        platformName: '平台',
        courseTitle: course.title,
        taskTitle: '作业 task/1',
        hiddenAt: 1,
      ),
    );
    expect(taskHidden.hidesTask(_task('task/1')), isTrue);
    expect(taskHidden.hidesTask(_task('task/2')), isFalse);
    expect(taskHidden.visiblePendingCount(course), 1);

    final courseHidden = taskHidden.hideCourse(
      HomeworkHiddenCourseEntry(
        pluginId: course.pluginId,
        courseId: course.courseId,
        platformName: '平台',
        courseTitle: course.title,
        hiddenAt: 2,
      ),
    );
    expect(courseHidden.hidesCourse(course), isTrue);
    expect(courseHidden.visiblePendingCount(course), 0);
    expect(courseHidden.entries, hasLength(2));

    final restoredCourse = courseHidden.unhideCourse(
      homeworkHiddenCourseKey(
        pluginId: course.pluginId,
        courseId: course.courseId,
      ),
    );
    expect(restoredCourse.hidesCourse(course), isFalse);
    expect(restoredCourse.hidesTask(_task('task/1')), isTrue);
  });

  test('隐藏状态经设备偏好持久化并可在新容器中恢复', () async {
    final store = _MemoryAppStore();
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) async => store)],
    );
    addTearDown(container.dispose);

    await container.read(homeworkVisibilityProvider.future);
    await container
        .read(homeworkVisibilityProvider.notifier)
        .hideTask(_task('task/1'), platformName: '平台', courseTitle: '课程');
    await container
        .read(homeworkVisibilityProvider.notifier)
        .hideCourse(_course(), platformName: '平台', courseTitle: '课程');

    final raw = store.preferences[homeworkVisibilityPreferenceKey];
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, Object?>;
    expect(decoded['schema'], 1);
    expect((decoded['tasks']! as Map<String, Object?>).keys, [
      'task.cGx1Z2luL2E.Y291cnNlLzE.dGFzay8x',
    ]);
    expect((decoded['courses']! as Map<String, Object?>).keys, [
      'course.cGx1Z2luL2E.Y291cnNlLzE',
    ]);

    final reloaded = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) async => store)],
    );
    addTearDown(reloaded.dispose);
    final state = await reloaded.read(homeworkVisibilityProvider.future);
    expect(state.hidesTask(_task('task/1')), isTrue);
    expect(state.hidesCourse(_course()), isTrue);
    expect(state.entries, hasLength(2));
  });
}

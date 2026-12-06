import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import 'homework_plugin.dart';

const homeworkVisibilityPreferenceKey = 'homework-hidden-items';
const _schemaVersion = 1;

String _keyPart(String value) =>
    base64UrlEncode(utf8.encode(value)).replaceAll('=', '');

String homeworkHiddenCourseKey({
  required String pluginId,
  required String courseId,
}) => 'course.${_keyPart(pluginId)}.${_keyPart(courseId)}';

String homeworkHiddenTaskKey({
  required String pluginId,
  required String courseId,
  required String taskId,
}) => 'task.${_keyPart(pluginId)}.${_keyPart(courseId)}.${_keyPart(taskId)}';

class HomeworkHiddenCourseEntry {
  const HomeworkHiddenCourseEntry({
    required this.pluginId,
    required this.courseId,
    required this.platformName,
    required this.courseTitle,
    required this.hiddenAt,
  });

  final String pluginId;
  final String courseId;
  final String platformName;
  final String courseTitle;
  final int hiddenAt;

  String get key =>
      homeworkHiddenCourseKey(pluginId: pluginId, courseId: courseId);

  Map<String, Object?> toJson() => {
    'pluginId': pluginId,
    'courseId': courseId,
    'platformName': platformName,
    'courseTitle': courseTitle,
    'hiddenAt': hiddenAt,
  };

  static HomeworkHiddenCourseEntry? fromJson(String key, Object? raw) {
    if (raw is! Map) return null;
    final pluginId = raw['pluginId'];
    final courseId = raw['courseId'];
    final platformName = raw['platformName'];
    final courseTitle = raw['courseTitle'];
    final hiddenAt = raw['hiddenAt'];
    if (pluginId is! String || courseId is! String) return null;
    final entry = HomeworkHiddenCourseEntry(
      pluginId: pluginId,
      courseId: courseId,
      platformName: platformName is String ? platformName : '',
      courseTitle: courseTitle is String ? courseTitle : '',
      hiddenAt: hiddenAt is int ? hiddenAt : 0,
    );
    return entry.key == key ? entry : null;
  }
}

class HomeworkHiddenTaskEntry {
  const HomeworkHiddenTaskEntry({
    required this.pluginId,
    required this.courseId,
    required this.taskId,
    required this.platformName,
    required this.courseTitle,
    required this.taskTitle,
    required this.hiddenAt,
  });

  final String pluginId;
  final String courseId;
  final String taskId;
  final String platformName;
  final String courseTitle;
  final String taskTitle;
  final int hiddenAt;

  String get key => homeworkHiddenTaskKey(
    pluginId: pluginId,
    courseId: courseId,
    taskId: taskId,
  );

  Map<String, Object?> toJson() => {
    'pluginId': pluginId,
    'courseId': courseId,
    'taskId': taskId,
    'platformName': platformName,
    'courseTitle': courseTitle,
    'taskTitle': taskTitle,
    'hiddenAt': hiddenAt,
  };

  static HomeworkHiddenTaskEntry? fromJson(String key, Object? raw) {
    if (raw is! Map) return null;
    final pluginId = raw['pluginId'];
    final courseId = raw['courseId'];
    final taskId = raw['taskId'];
    final platformName = raw['platformName'];
    final courseTitle = raw['courseTitle'];
    final taskTitle = raw['taskTitle'];
    final hiddenAt = raw['hiddenAt'];
    if (pluginId is! String || courseId is! String || taskId is! String) {
      return null;
    }
    final entry = HomeworkHiddenTaskEntry(
      pluginId: pluginId,
      courseId: courseId,
      taskId: taskId,
      platformName: platformName is String ? platformName : '',
      courseTitle: courseTitle is String ? courseTitle : '',
      taskTitle: taskTitle is String ? taskTitle : '',
      hiddenAt: hiddenAt is int ? hiddenAt : 0,
    );
    return entry.key == key ? entry : null;
  }
}

class HiddenHomeworkEntry {
  const HiddenHomeworkEntry._({
    required this.key,
    required this.isCourse,
    required this.platformName,
    required this.courseTitle,
    required this.title,
    required this.hiddenAt,
  });

  factory HiddenHomeworkEntry.task(HomeworkHiddenTaskEntry entry) =>
      HiddenHomeworkEntry._(
        key: entry.key,
        isCourse: false,
        platformName: entry.platformName,
        courseTitle: entry.courseTitle,
        title: entry.taskTitle,
        hiddenAt: entry.hiddenAt,
      );

  factory HiddenHomeworkEntry.course(HomeworkHiddenCourseEntry entry) =>
      HiddenHomeworkEntry._(
        key: entry.key,
        isCourse: true,
        platformName: entry.platformName,
        courseTitle: entry.courseTitle,
        title: entry.courseTitle,
        hiddenAt: entry.hiddenAt,
      );

  final String key;
  final bool isCourse;
  final String platformName;
  final String courseTitle;
  final String title;
  final int hiddenAt;
}

class HomeworkVisibilityState {
  const HomeworkVisibilityState({
    this.tasks = const {},
    this.courses = const {},
  });

  static const empty = HomeworkVisibilityState();

  final Map<String, HomeworkHiddenTaskEntry> tasks;
  final Map<String, HomeworkHiddenCourseEntry> courses;

  bool get isEmpty => tasks.isEmpty && courses.isEmpty;

  List<HiddenHomeworkEntry> get entries {
    final entries = [
      ...tasks.values.map(HiddenHomeworkEntry.task),
      ...courses.values.map(HiddenHomeworkEntry.course),
    ];
    entries.sort((a, b) => b.hiddenAt.compareTo(a.hiddenAt));
    return List.unmodifiable(entries);
  }

  bool hidesCourse(UnifiedHomeworkCourse course) => courses.containsKey(
    homeworkHiddenCourseKey(
      pluginId: course.pluginId,
      courseId: course.courseId,
    ),
  );

  bool hidesTask(UnifiedHomeworkTask task) =>
      courses.containsKey(
        homeworkHiddenCourseKey(
          pluginId: task.pluginId,
          courseId: task.courseId,
        ),
      ) ||
      tasks.containsKey(
        homeworkHiddenTaskKey(
          pluginId: task.pluginId,
          courseId: task.courseId,
          taskId: task.taskId,
        ),
      );

  List<UnifiedHomeworkTask> visibleTasks(
    UnifiedHomeworkCourse course, {
    bool pendingOnly = false,
  }) => List.unmodifiable([
    for (final task in course.tasks)
      if ((!pendingOnly || task.isPending) && !hidesTask(task)) task,
  ]);

  int visiblePendingCount(UnifiedHomeworkCourse course) =>
      visibleTasks(course, pendingOnly: true).length;

  HomeworkVisibilityState hideCourse(HomeworkHiddenCourseEntry entry) {
    if (courses.containsKey(entry.key)) return this;
    return HomeworkVisibilityState(
      tasks: tasks,
      courses: Map.unmodifiable({...courses, entry.key: entry}),
    );
  }

  HomeworkVisibilityState hideTask(HomeworkHiddenTaskEntry entry) {
    if (tasks.containsKey(entry.key)) return this;
    return HomeworkVisibilityState(
      tasks: Map.unmodifiable({...tasks, entry.key: entry}),
      courses: courses,
    );
  }

  HomeworkVisibilityState unhideCourse(String key) {
    if (!courses.containsKey(key)) return this;
    return HomeworkVisibilityState(
      tasks: tasks,
      courses: Map.unmodifiable({...courses}..remove(key)),
    );
  }

  HomeworkVisibilityState unhideTask(String key) {
    if (!tasks.containsKey(key)) return this;
    return HomeworkVisibilityState(
      tasks: Map.unmodifiable({...tasks}..remove(key)),
      courses: courses,
    );
  }

  Map<String, Object?> toJson() => {
    'schema': _schemaVersion,
    'tasks': {
      for (final entry in tasks.entries) entry.key: entry.value.toJson(),
    },
    'courses': {
      for (final entry in courses.entries) entry.key: entry.value.toJson(),
    },
  };

  static HomeworkVisibilityState fromStored(String? raw) {
    if (raw == null || raw.trim().isEmpty) return empty;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['schema'] != _schemaVersion) {
        return empty;
      }
      final tasks = <String, HomeworkHiddenTaskEntry>{};
      final rawTasks = decoded['tasks'];
      if (rawTasks is Map) {
        for (final entry in rawTasks.entries) {
          final key = entry.key;
          if (key is! String) continue;
          final parsed = HomeworkHiddenTaskEntry.fromJson(key, entry.value);
          if (parsed != null) tasks[key] = parsed;
        }
      }
      final courses = <String, HomeworkHiddenCourseEntry>{};
      final rawCourses = decoded['courses'];
      if (rawCourses is Map) {
        for (final entry in rawCourses.entries) {
          final key = entry.key;
          if (key is! String) continue;
          final parsed = HomeworkHiddenCourseEntry.fromJson(key, entry.value);
          if (parsed != null) courses[key] = parsed;
        }
      }
      if (tasks.isEmpty && courses.isEmpty) return empty;
      return HomeworkVisibilityState(
        tasks: Map.unmodifiable(tasks),
        courses: Map.unmodifiable(courses),
      );
    } on Object {
      return empty;
    }
  }
}

final homeworkVisibilityProvider =
    AsyncNotifierProvider<HomeworkVisibilityNotifier, HomeworkVisibilityState>(
      HomeworkVisibilityNotifier.new,
      retry: (_, _) => null,
    );

class HomeworkVisibilityNotifier
    extends AsyncNotifier<HomeworkVisibilityState> {
  Future<void> _pendingWrite = Future.value();

  @override
  Future<HomeworkVisibilityState> build() async {
    final store = await ref.watch(appStoreProvider.future);
    return HomeworkVisibilityState.fromStored(
      await store.readDevicePreference(homeworkVisibilityPreferenceKey),
    );
  }

  Future<void> hideTask(
    UnifiedHomeworkTask task, {
    required String platformName,
    required String courseTitle,
  }) {
    final entry = HomeworkHiddenTaskEntry(
      pluginId: task.pluginId,
      courseId: task.courseId,
      taskId: task.taskId,
      platformName: platformName,
      courseTitle: courseTitle,
      taskTitle: task.title,
      hiddenAt: DateTime.now().millisecondsSinceEpoch,
    );
    return _update((state) => state.hideTask(entry));
  }

  Future<void> hideCourse(
    UnifiedHomeworkCourse course, {
    required String platformName,
    String? courseTitle,
  }) {
    final entry = HomeworkHiddenCourseEntry(
      pluginId: course.pluginId,
      courseId: course.courseId,
      platformName: platformName,
      courseTitle: courseTitle ?? course.title,
      hiddenAt: DateTime.now().millisecondsSinceEpoch,
    );
    return _update((state) => state.hideCourse(entry));
  }

  Future<void> unhideTask(String key) =>
      _update((state) => state.unhideTask(key));

  Future<void> unhideCourse(String key) =>
      _update((state) => state.unhideCourse(key));

  Future<void> restore(HiddenHomeworkEntry entry) =>
      entry.isCourse ? unhideCourse(entry.key) : unhideTask(entry.key);

  Future<void> _update(
    HomeworkVisibilityState Function(HomeworkVisibilityState) update,
  ) {
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      final current = await future;
      if (!ref.mounted) return;
      final next = update(current);
      if (identical(next, current)) return;
      final store = await ref.read(appStoreProvider.future);
      if (!ref.mounted) return;
      await store.writeDevicePreference(
        homeworkVisibilityPreferenceKey,
        jsonEncode(next.toJson()),
      );
      if (ref.mounted) state = AsyncData(next);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}

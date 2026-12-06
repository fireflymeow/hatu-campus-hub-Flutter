import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'homework_platform_runner.dart';
import 'homework_plugin.dart';
import 'homework_registry.dart';
import 'homework_time.dart';
import 'homework_visibility.dart';

/// 跨平台汇总待办项：携带来源会话、所属课程与统一任务模型。
class AggregatedHomeworkTodo {
  const AggregatedHomeworkTodo({
    required this.session,
    required this.course,
    required this.task,
  });

  final HomeworkPlatformSession session;
  final UnifiedHomeworkCourse course;
  final UnifiedHomeworkTask task;
}

/// 合并所有已启用平台会话中的待办任务，并按截止时间 -> 课程名 -> 任务标题稳定排序。
List<AggregatedHomeworkTodo> aggregateHomeworkTodos(
  List<HomeworkPlatformSession> sessions,
  DateTime now,
) {
  final items = <AggregatedHomeworkTodo>[];
  for (final session in sessions) {
    if (session.needLogin) continue;
    for (final course in session.courses) {
      for (final task in course.tasks) {
        if (!task.isPending) continue;
        items.add(
          AggregatedHomeworkTodo(session: session, course: course, task: task),
        );
      }
    }
  }
  items.sort((a, b) {
    final deadlineCmp = compareDeadline(a.task.deadline, b.task.deadline);
    if (deadlineCmp != 0) return deadlineCmp;
    final courseCmp = a.course.title.compareTo(b.course.title);
    if (courseCmp != 0) return courseCmp;
    final taskCmp = a.task.title.compareTo(b.task.title);
    if (taskCmp != 0) return taskCmp;
    final pluginCmp = a.task.pluginId.compareTo(b.task.pluginId);
    if (pluginCmp != 0) return pluginCmp;
    return a.task.taskId.compareTo(b.task.taskId);
  });
  return List.unmodifiable(items);
}

void _subscribeSessions(Ref ref, List<HomeworkPlatformSession> sessions) {
  if (sessions.isEmpty) return;
  var invalidated = false;
  void onSessionChanged() {
    if (invalidated || !ref.mounted) return;
    invalidated = true;
    ref.invalidateSelf();
  }

  for (final session in sessions) {
    session.addListener(onSessionChanged);
  }
  ref.onDispose(() {
    for (final session in sessions) {
      session.removeListener(onSessionChanged);
    }
  });
}

final homeworkAggregatedTodosProvider = Provider<List<AggregatedHomeworkTodo>>((
  ref,
) {
  final sessions = ref.watch(homeworkEnabledSessionsProvider);
  final clock = ref.watch(homeworkClockProvider);
  final visibility =
      ref.watch(homeworkVisibilityProvider).value ??
      HomeworkVisibilityState.empty;
  _subscribeSessions(ref, sessions);
  return List.unmodifiable([
    for (final todo in aggregateHomeworkTodos(
      sessions,
      schoolWallTime(clock()),
    ))
      if (!visibility.hidesTask(todo.task)) todo,
  ]);
});

final homeworkAnyDueSoonProvider = Provider<bool>((ref) {
  final todos = ref.watch(homeworkAggregatedTodosProvider);
  return todos.any(
    (todo) => todo.task.isDueSoon(schoolWallTime(todo.session.wallClock())),
  );
});

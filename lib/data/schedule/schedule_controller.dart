import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../homework/homework_aggregator.dart';
import 'schedule_homework_projection.dart';
import 'schedule_import_api.dart';
import 'schedule_models.dart';
import 'schedule_store.dart';

class ScheduleWriteState {
  var _issued = 0, _applied = 0;
  Future<void> _tail = Future.value();
  int issue() => ++_issued;
  Future<void> write(int sequence, Future<void> Function() save) {
    final result = _tail.then((_) async {
      if (sequence <= _applied) return;
      await save();
      _applied = sequence;
    });
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}

enum ScheduleSpeechIssue {
  noService,
  audio,
  permission,
  network,
  timeout,
  noMatch,
  busy,
}

class ScheduleSpeechFailure implements Exception {
  const ScheduleSpeechFailure(this.issue);
  final ScheduleSpeechIssue issue;
}

abstract interface class ScheduleSpeechInput {
  Future<String?> finalTranscript({required String locale});
  void cancel();
}

class ScheduleController extends ChangeNotifier {
  ScheduleController(
    this.owner,
    this.store,
    this.importer, {
    required this.current,
    this.onSaved,
  });

  final ScheduleOwner owner;
  final ScheduleStore store;
  final ScheduleImporter importer;
  final bool Function() current;
  final Future<void> Function(String account)? onSaved;

  String get account => owner.storageAccount;
  bool get isGuest => owner.isGuest;

  final _writes = ScheduleWriteState();
  Future<void>? _guestMerge;
  var _revision = 0, _disposed = false;
  int _pendingGuestCount = 0;
  int get pendingGuestCount => _pendingGuestCount;

  bool get _active => !_disposed && current();
  ScheduleData _data = ScheduleData();
  ScheduleData get data => _data;
  bool loaded = false, importing = false, guideOpen = false;
  ImportFailure? importError;
  String summary = '';
  List<ScheduleTask>? _preview;
  List<ScheduleTask>? get preview => _preview;
  ({ScheduleTask task, int index})? _undo;
  ScheduleTask? get undoTask => _undo?.task;
  Timer? _timer;
  CancelToken? _token;
  ScheduleSpeechInput? _speech;
  int _speechGeneration = 0;
  ScheduleSpeechIssue? speechError;

  Future<void> load() async {
    if (!_active || loaded) return;
    final snapshot = await store.read(owner);
    final guestCount = owner.isGuest ? 0 : await store.guestContentCount();
    if (!_active || loaded) return;
    _data = snapshot.data;
    _revision = snapshot.revision;
    _pendingGuestCount = guestCount;
    loaded = true;
    notifyListeners();
  }

  /// 写冲突或外部改动后，用已提交版本重建内存快照与 revision。
  ///
  /// 排在队列里执行，避免在途旧写用重载后的 revision 覆盖重载结果。
  Future<void> reload() async {
    if (!_active) return;
    await _writes.write(_writes.issue(), () async {
      final snapshot = await store.read(owner);
      final guestCount = owner.isGuest ? 0 : await store.guestContentCount();
      if (!_active) return;
      _data = snapshot.data;
      _revision = snapshot.revision;
      _pendingGuestCount = guestCount;
      loaded = true;
      // 只有被删任务重新出现才失去撤销意义；无关的写入失败不该清掉仍在倒计时的撤销条。
      final undo = _undo;
      if (undo != null &&
          snapshot.data.tasks.any((t) => t.id == undo.task.id)) {
        _undo = null;
        _timer?.cancel();
        _timer = null;
      }
      notifyListeners();
    });
  }

  Future<void> _commit(ScheduleData next) {
    if (!_active || !loaded) {
      throw StateError('Schedule session is unavailable');
    }
    _data = next;
    final seq = _writes.issue();
    final saved = _writes.write(seq, () async {
      if (!current()) throw StateError('Stale schedule session');
      _revision = await store.save(owner, _revision, next, current);
      if (current()) await onSaved?.call(owner.storageAccount);
    });
    notifyListeners();
    return saved;
  }

  Future<void> saveTask(ScheduleTask task) => saveTasks([task]);

  // 合并会替换整份快照。排队操作须等它结束才读数据，而不是仅推迟落盘。
  Future<T> _afterGuestMerge<T>(Future<T> Function() action) {
    final pending = _guestMerge;
    if (pending == null) return action();
    return pending.then(
      (_) => action(),
      onError: (Object _, StackTrace _) => action(),
    );
  }

  Future<void> saveTasks(List<ScheduleTask> tasks) => _afterGuestMerge(() {
    if (tasks.isEmpty) return Future.value();
    final byId = {for (final task in data.tasks) task.id: task};
    for (final task in tasks) {
      byId[task.id] = task;
    }
    return _commit(
      ScheduleData(byId.values, [
        ...data.customCategories,
        for (final task in tasks) task.category,
      ], data.homeworkOverlays.values),
    );
  });

  Future<void> toggle(String id, DateTime day) => _afterGuestMerge(() {
    final index = data.tasks.indexWhere((t) => t.id == id);
    if (index < 0) return Future.value();
    return saveTask(
      data.tasks[index].toggle(day, DateTime.now().millisecondsSinceEpoch),
    );
  });

  Future<void> markDone(String id, DateTime day) => _afterGuestMerge(() {
    final index = data.tasks.indexWhere((t) => t.id == id);
    if (index < 0) return Future.value();
    final currentTask = data.tasks[index];
    final nextTask = currentTask.markDoneOn(
      day,
      DateTime.now().millisecondsSinceEpoch,
    );
    if (identical(nextTask, currentTask)) return Future.value();
    return saveTask(nextTask);
  });

  Future<void> toggleSubtask(String taskId, String subtaskId) =>
      _afterGuestMerge(() {
        final index = data.tasks.indexWhere((t) => t.id == taskId);
        if (index < 0) return Future.value();
        final currentTask = data.tasks[index];
        final nextTask = currentTask.toggleSubtask(subtaskId);
        if (identical(nextTask, currentTask)) return Future.value();
        return saveTask(nextTask);
      });

  Future<void> rescheduleTask(String taskId, ScheduleWhen nextWhen) =>
      _afterGuestMerge(() {
        final index = data.tasks.indexWhere((t) => t.id == taskId);
        if (index < 0) return Future.value();
        return saveTask(data.tasks[index].rescheduleTo(nextWhen));
      });

  Future<void> upsertHomeworkOverlay(HomeworkScheduleOverlay overlay) =>
      _afterGuestMerge(() {
        final nextOverlays = <String, HomeworkScheduleOverlay>{
          ...data.homeworkOverlays,
          overlay.key: overlay,
        };
        return _commit(
          ScheduleData(data.tasks, data.customCategories, nextOverlays.values),
        );
      });

  Future<void> removeHomeworkOverlay(String key) => _afterGuestMerge(() {
    if (!data.homeworkOverlays.containsKey(key)) return Future.value();
    final nextOverlays = <String, HomeworkScheduleOverlay>{
      ...data.homeworkOverlays,
    }..remove(key);
    return _commit(
      ScheduleData(data.tasks, data.customCategories, nextOverlays.values),
    );
  });

  Future<int> rolloverOverdueToToday(
    DateTime today,
    List<AggregatedHomeworkTodo> todos,
    DateTime now,
  ) => _afterGuestMerge(() async {
    if (!_active || !loaded) {
      throw StateError('Schedule session is unavailable');
    }
    final targetDay = calendarDay(today);
    final overduePersonalIds = {
      for (final occ in data.overdueBefore(targetDay)) occ.task.id,
    };
    var moved = 0;
    final nextTasks = [
      for (final task in data.tasks)
        if (overduePersonalIds.contains(task.id))
          () {
            moved++;
            return task.rescheduleTo(ScheduleOnDay(targetDay, time: task.time));
          }()
        else
          task,
    ];

    final nextOverlays = <String, HomeworkScheduleOverlay>{
      ...data.homeworkOverlays,
    };
    final overdueHomeworks = projectTodayHomeworks(
      todos: todos,
      overlays: data.homeworkOverlays,
      now: now,
      today: targetDay,
    ).overdue;
    final updatedAt = now.millisecondsSinceEpoch;
    for (final item in overdueHomeworks) {
      final overlay = item.overlay;
      if (overlay == null) continue;
      nextOverlays[overlay.key] = overlay.copyWith(
        plannedDate: targetDay,
        updatedAt: updatedAt,
      );
      moved++;
    }

    if (moved == 0) return 0;
    await _commit(
      ScheduleData(nextTasks, data.customCategories, nextOverlays.values),
    );
    return moved;
  });

  Future<void> resolveGuestMerge({required bool merge}) async {
    if (!_active || !loaded) {
      throw StateError('Schedule session is unavailable');
    }
    if (_guestMerge case final pending?) return pending;
    if (owner.isGuest || _pendingGuestCount <= 0) return;
    final mergeResult = _writes
        .write(_writes.issue(), () async {
          if (!current()) throw StateError('Stale schedule session');
          final snapshot = await store.mergeGuestIntoAccount(
            owner.storageAccount,
            discardOnly: !merge,
            current: current,
          );
          if (!_active) return;
          _data = snapshot.data;
          _revision = snapshot.revision;
          _pendingGuestCount = 0;
          if (merge && current()) {
            await onSaved?.call(owner.storageAccount);
          }
          notifyListeners();
        })
        .whenComplete(() => _guestMerge = null);
    _guestMerge = mergeResult;
    await mergeResult;
  }

  Future<void> delete(String id, {bool allowUndo = false}) =>
      _afterGuestMerge(() {
        if (!_active || !loaded) {
          throw StateError('Schedule session is unavailable');
        }
        final index = data.tasks.indexWhere((t) => t.id == id);
        if (index < 0) return Future.value();
        if (allowUndo) {
          _undo = (task: data.tasks[index], index: index);
          _timer?.cancel();
          _timer = Timer(const Duration(seconds: 5), () {
            _timer = null;
            _undo = null;
            if (_active) notifyListeners();
          });
        }
        return _commit(
          ScheduleData(
            [...data.tasks]..removeAt(index),
            data.customCategories,
            data.homeworkOverlays.values,
          ),
        );
      });

  Future<void> undo() => _afterGuestMerge(() {
    if (!_active || !loaded) {
      throw StateError('Schedule session is unavailable');
    }
    final item = _undo;
    if (item == null) return Future.value();
    _undo = null;
    _timer?.cancel();
    _timer = null;
    if (data.tasks.any((t) => t.id == item.task.id)) {
      notifyListeners();
      return Future.value();
    }
    return _commit(
      ScheduleData(
        [...data.tasks]
          ..insert(item.index.clamp(0, data.tasks.length), item.task),
        data.customCategories,
        data.homeworkOverlays.values,
      ),
    );
  });

  bool ensureImportReady(bool configured) {
    if (!_active) return false;
    guideOpen = !configured;
    notifyListeners();
    return configured;
  }

  void closeGuide() {
    if (!_active) return;
    guideOpen = false;
    notifyListeners();
  }

  bool get listening => _speech != null;

  Future<void> listen(
    ScheduleSpeechInput speech, {
    required bool configured,
    VoidCallback? onReady,
  }) async {
    if (!_active ||
        !loaded ||
        importing ||
        _speech != null ||
        !ensureImportReady(configured)) {
      return;
    }
    _speech = speech;
    final generation = ++_speechGeneration;
    speechError = null;
    notifyListeners();
    try {
      final text = await speech.finalTranscript(locale: 'zh-CN');
      if (!_active || generation != _speechGeneration) return;
      if (text == null || text.trim().isEmpty) {
        throw const ScheduleSpeechFailure(ScheduleSpeechIssue.noMatch);
      }
      // 转写结束即释放识别器，导入期间不再占用。
      _speech = null;
      notifyListeners();
      await runImport(text, onReady: onReady);
    } on ScheduleSpeechFailure catch (error) {
      if (_active && generation == _speechGeneration) {
        speechError = error.issue;
        notifyListeners();
      }
    } finally {
      if (generation == _speechGeneration) {
        _speech = null;
        if (_active) notifyListeners();
      }
    }
  }

  void cancelSpeech() {
    _speechGeneration++;
    final speech = _speech;
    _speech = null;
    speech?.cancel();
    if (_active) notifyListeners();
  }

  Future<void> runImport(
    String input, {
    List<String> courseNames = const [],
    VoidCallback? onReady,
  }) async {
    final text = input.trim();
    if (!_active || !loaded || importing || text.isEmpty) return;
    final token = _token = CancelToken();
    importing = true;
    importError = null;
    notifyListeners();
    try {
      final ImportResult result;
      if (importer case final ScheduleCourseImporter courseImporter) {
        result = await courseImporter(text, token, courseNames: courseNames);
      } else {
        result = await importer(text, token);
      }
      if (!_active || token.isCancelled) return;
      _preview = List.unmodifiable(result.tasks);
      summary = text;
      onReady?.call();
    } on ImportFailure catch (error) {
      if (_active && !token.isCancelled) importError = error;
    } on Object {
      // 取消不算失败，其余意外异常按网络错误回报，不向界面抛出。
      if (_active && !token.isCancelled) {
        importError = const ImportFailure(ImportIssue.network);
      }
    } finally {
      // 已被取消或被新请求取代时，当前状态归新请求所有。
      if (_active && identical(_token, token)) {
        _token = null;
        importing = false;
        notifyListeners();
      }
    }
  }

  /// 取消在飞的导入请求：复位加载态，不生成也不清空预览。
  void cancelImport() {
    final token = _token;
    if (token == null) return;
    _token = null;
    token.cancel();
    if (!importing) return;
    importing = false;
    if (!_active) return;
    // 导入 sheet 可能在自身 dispose 阶段调用，推迟到帧后再通知，避免锁定期重建。
    scheduleMicrotask(() {
      if (_active) notifyListeners();
    });
  }

  /// 清理上一次导入残留的错误提示。
  void clearImportError() {
    if (!_active || importError == null) return;
    importError = null;
    notifyListeners();
  }

  void editPreview(ScheduleTask task) {
    if (!_active || _preview == null) return;
    _preview = List.unmodifiable([
      for (final t in _preview!)
        if (t.id == task.id) task else t,
    ]);
    notifyListeners();
  }

  void deletePreview(String id) {
    if (!_active || _preview == null) return;
    _preview = List.unmodifiable(_preview!.where((t) => t.id != id));
    notifyListeners();
  }

  void _clearPreview() {
    _preview = null;
    summary = '';
    importError = null;
  }

  void dismissPreview() {
    if (!_active) return;
    _clearPreview();
    notifyListeners();
  }

  Future<void> confirmImport({Set<String>? selectedIds}) {
    if (!_active || !loaded) {
      throw StateError('Schedule session is unavailable');
    }
    final preview = _preview;
    if (preview == null) return Future.value();
    return _afterGuestMerge(() {
      final previous = _data;
      final known = previous.tasks.map((t) => t.id).toSet();
      final added = preview
          .where(
            (t) => (selectedIds?.contains(t.id) ?? true) && known.add(t.id),
          )
          .toList();
      if (added.isEmpty) return Future.value();
      return _applyImport(previous, added);
    });
  }

  Future<void> _applyImport(
    ScheduleData previous,
    List<ScheduleTask> added,
  ) async {
    try {
      await _commit(
        ScheduleData(
          [...previous.tasks, ...added],
          [...previous.customCategories, ...added.map((t) => t.category)],
          previous.homeworkOverlays.values,
        ),
      );
    } on Object {
      // 写入失败：回滚内存列表并保留预览，让用户就地重试。
      if (_active) {
        _data = previous;
        notifyListeners();
      }
      rethrow;
    }
    if (_active) _clearPreview();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _token?.cancel();
    cancelSpeech();
    super.dispose();
  }
}

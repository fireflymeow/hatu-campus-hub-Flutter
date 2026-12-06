import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../app/app_store.dart';
import '../app/feature_query_provider.dart';
import '../reminder/reminder_identity.dart';
import 'notice_controller.dart';
import 'notices.dart';

const _maxPersistedSeenNoticeIds = 500;

String noticeSeenPreferenceKey(String account) =>
    'notice-seen-${reminderAccountKey(account)}';

@immutable
class NoticeUnreadBadgeState {
  const NoticeUnreadBadgeState({this.unseenCount = 0});

  final int unseenCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NoticeUnreadBadgeState && unseenCount == other.unseenCount;

  @override
  int get hashCode => unseenCount.hashCode;
}

final noticeControllerProvider = FutureProvider.autoDispose<NoticeController?>((
  ref,
) async {
  final app = await ref.watch(appControllerProvider.future);
  final reader = watchFeatureReader(ref, app);
  if (reader == null) {
    return null;
  }
  final controller = NoticeController(reader);
  ref.onDispose(controller.dispose);
  return controller;
});

final noticeUnreadBadgeProvider =
    NotifierProvider<NoticeUnreadBadgeNotifier, NoticeUnreadBadgeState>(
      NoticeUnreadBadgeNotifier.new,
    );

class NoticeUnreadBadgeNotifier extends Notifier<NoticeUnreadBadgeState> {
  String? _activeAccount;
  AppStore? _boundStore;
  final Set<String> _seenIds = <String>{};
  final Set<String> _unreadIds = <String>{};
  int _requestSerial = 0;
  CancelToken? _activeToken;
  Future<void> _pendingWrite = Future.value();

  @override
  NoticeUnreadBadgeState build() {
    ref.onDispose(() {
      _activeToken?.cancel();
      _activeToken = null;
      _requestSerial++;
    });

    final auth = ref.watch(
      appStateProvider.select(
        (s) => (
          authenticated: s.asData?.value.authenticated ?? false,
          account: s.asData?.value.account ?? '',
        ),
      ),
    );
    final store = ref.watch(
      academicStoreProvider.select((value) => value.asData?.value),
    );
    if (!identical(_boundStore, store)) {
      _boundStore = store;
      _activeAccount = null;
    }
    final account = auth.account.trim();
    if (store == null || !auth.authenticated || account.isEmpty) {
      _activeToken?.cancel();
      _activeToken = null;
      _activeAccount = null;
      _seenIds.clear();
      _unreadIds.clear();
      _requestSerial++;
      return const NoticeUnreadBadgeState();
    }

    if (_activeAccount != account) {
      _activeToken?.cancel();
      _activeToken = null;
      _activeAccount = account;
      _seenIds.clear();
      _unreadIds.clear();
      final serial = ++_requestSerial;
      unawaited(Future.microtask(() => _loadAndFetch(account, serial)));
      return const NoticeUnreadBadgeState();
    }

    return NoticeUnreadBadgeState(unseenCount: _computeUnseenCount());
  }

  int _computeUnseenCount() {
    var count = 0;
    for (final id in _unreadIds) {
      if (!_seenIds.contains(id)) {
        count++;
      }
    }
    return count;
  }

  void _publishCount() {
    if (!ref.mounted) {
      return;
    }
    final next = NoticeUnreadBadgeState(unseenCount: _computeUnseenCount());
    if (state != next) {
      state = next;
    }
  }

  Future<void> refresh() async {
    final account = _activeAccount;
    if (account == null || account.isEmpty || !ref.mounted) {
      return;
    }
    final serial = ++_requestSerial;
    await _loadAndFetch(account, serial);
  }

  Future<void> markUnreadSeen(Iterable<SchoolNotice> notices) async {
    final account = _activeAccount;
    if (account == null || account.isEmpty || !ref.mounted) {
      return;
    }
    final ids = <String>[for (final notice in notices) noticeStableId(notice)];
    var changed = false;
    for (final id in ids) {
      if (_seenIds.add(id)) {
        changed = true;
      }
    }
    _unreadIds
      ..clear()
      ..addAll(ids);
    _trimSeenIds();
    _publishCount();
    if (!changed) {
      return;
    }
    final snapshot = _seenIds.toList(growable: false);
    final key = noticeSeenPreferenceKey(account);
    final storeFuture = ref.read(academicStoreProvider.future);
    final serial = _requestSerial;
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) {
        return;
      }
      try {
        final store = await storeFuture;
        if (!ref.mounted ||
            serial != _requestSerial ||
            account != _activeAccount) {
          return;
        }
        await store.writeAcademicPreference(key, jsonEncode(snapshot));
      } on Object {
        // 持久化失败不阻断页面交互，内存已清除角标。
      }
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    await write;
  }

  Future<void> _loadAndFetch(String account, int serial) async {
    if (!ref.mounted || serial != _requestSerial) {
      return;
    }
    _activeToken?.cancel();
    final token = _activeToken = CancelToken();
    try {
      final store = await ref.read(academicStoreProvider.future);
      if (!_isCurrent(account, serial, token)) {
        return;
      }
      final raw = await store.readAcademicPreference(
        noticeSeenPreferenceKey(account),
      );
      if (!_isCurrent(account, serial, token)) {
        return;
      }
      _seenIds.addAll(_decodeSeenIds(raw));
      _trimSeenIds();

      final app = await ref.read(appControllerProvider.future);
      if (!_isCurrent(account, serial, token)) {
        return;
      }
      if (app.accountTransitioning ||
          app.state.restoring ||
          !app.state.authenticated ||
          app.state.account.trim() != account) {
        return;
      }

      final response = await app.requestFeature(
        '/noticeList',
        {'msgType': NoticeCategory.unread.value},
        validate: parseNotices,
        allowFallback: true,
        cancelToken: token,
      );
      if (!_isCurrent(account, serial, token)) {
        return;
      }
      final notices = parseNotices(response.body);
      _unreadIds
        ..clear()
        ..addAll(notices.map(noticeStableId));
      _publishCount();
    } on Object {
      // 启动后台拉取失败静默降级，不干扰首帧或主流程。
    }
  }

  bool _isCurrent(String account, int serial, CancelToken token) =>
      ref.mounted &&
      serial == _requestSerial &&
      _activeAccount == account &&
      !token.isCancelled;

  void _trimSeenIds() {
    while (_seenIds.length > _maxPersistedSeenNoticeIds) {
      _seenIds.remove(_seenIds.first);
    }
  }

  static Iterable<String> _decodeSeenIds(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return const [];
      }
      return decoded.whereType<String>().where((id) => id.isNotEmpty);
    } on FormatException {
      return const [];
    }
  }
}

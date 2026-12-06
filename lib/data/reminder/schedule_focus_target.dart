import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../schedule/schedule_models.dart';
import 'reminder_identity.dart';

/// 点击日程提醒通知后由外部注入的目标日程聚焦信标。
@immutable
class ScheduleFocusTarget {
  const ScheduleFocusTarget({
    required this.accountKey,
    required this.itemId,
    this.dateText,
    this.serial = 0,
  });

  static const action = 'com.fireflyneko.hatucampushub.OPEN_SCHEDULE_REMINDER';
  static final _accountPattern = RegExp(r'^[0-9a-f]{64}$');

  final String accountKey;
  final String itemId;
  final String? dateText;
  final int serial;

  static ScheduleFocusTarget? parse(
    Map<Object?, Object?> payload, {
    int serial = 0,
  }) {
    if (payload
        case {
          'action': action,
          'schedule_account_key': final String accountKey,
          'schedule_task_id': final String itemId,
        }
        when accountKey.length == 64 &&
            _accountPattern.hasMatch(accountKey) &&
            itemId.trim().isNotEmpty) {
      final rawDate = payload['schedule_date'];
      if (rawDate != null && rawDate is! String) {
        return null;
      }
      final trimmedDate = rawDate is String ? rawDate.trim() : null;
      return ScheduleFocusTarget(
        accountKey: accountKey,
        itemId: itemId,
        dateText: trimmedDate == null || trimmedDate.isEmpty
            ? null
            : trimmedDate,
        serial: serial,
      );
    }
    return null;
  }

  bool matchesOwner(ScheduleOwner owner) =>
      scheduleReminderOwnerKey(owner) == accountKey;

  bool matchesAccount(String account) =>
      matchesOwner(ScheduleOwner.fromAccount(account));

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleFocusTarget &&
          runtimeType == other.runtimeType &&
          accountKey == other.accountKey &&
          itemId == other.itemId &&
          dateText == other.dateText &&
          serial == other.serial;

  @override
  int get hashCode => Object.hash(accountKey, itemId, dateText, serial);
}

class ScheduleFocusTargetNotifier extends Notifier<ScheduleFocusTarget?> {
  int _serial = 0;

  @override
  ScheduleFocusTarget? build() => null;

  void focus({
    required String accountKey,
    required String itemId,
    String? dateText,
  }) {
    state = ScheduleFocusTarget(
      accountKey: accountKey,
      itemId: itemId,
      dateText: dateText,
      serial: ++_serial,
    );
  }

  bool focusFromPayload(Map<Object?, Object?> payload) {
    final target = ScheduleFocusTarget.parse(payload, serial: _serial + 1);
    if (target == null) return false;
    _serial = target.serial;
    state = target;
    return true;
  }

  void clear({int? serial}) {
    if (serial == null || state?.serial == serial) {
      state = null;
    }
  }
}

final scheduleFocusTargetProvider =
    NotifierProvider<ScheduleFocusTargetNotifier, ScheduleFocusTarget?>(
      ScheduleFocusTargetNotifier.new,
    );

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/views/profile_detail_view.dart';
import 'package:hatucampushub/views/settings/about_view.dart';
import 'package:hatucampushub/views/settings/account_view.dart';
import 'package:hatucampushub/views/settings/appearance_view.dart';
import 'package:hatucampushub/views/settings/reminder_settings_view.dart';
import 'package:hatucampushub/views/settings/settings_view.dart';

/// 解析宿主常驻页面。插件节点在调用方复用宿主的启用和授权校验。
Widget? aiHarnessDestination(String target) => switch (target) {
  'settings' => const SettingsView(),
  'account' => const AccountView(),
  'profileDetail' => const ProfileDetailView(),
  'appearance' => const AppearanceView(),
  'reminders' => const ReminderSettingsView(),
  'sync' => const AccountView(),
  'about' => const AboutView(),
  _ => null,
};

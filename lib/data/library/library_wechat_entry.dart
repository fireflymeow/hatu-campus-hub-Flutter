import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/services.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';

const libraryNickname = '湖南应用技术学院图书馆';
const _weChatPackage = 'com.tencent.mm';
const _weChatLauncherIntentUri =
    'intent:#Intent;action=android.intent.action.MAIN;category=android.intent.category.LAUNCHER;package=com.tencent.mm;component=com.tencent.mm/.ui.LauncherUI;end';

Future<void> copyLibraryNickname() =>
    Clipboard.setData(const ClipboardData(text: libraryNickname));

/// 启动微信：优先通过原生 PackageManager 拉起主入口，失败后回退 `weixin://` scheme。
/// 保留可选的 [launch] 供既有单测注入。
Future<bool> requestWeChat({Future<void> Function(String)? launch}) async {
  if (launch != null) {
    try {
      await launch(_weChatLauncherIntentUri);
      return true;
    } on Object {
      return false;
    }
  }
  try {
    if (await NativeBridge.launchAndroidPackage(_weChatPackage)) {
      return true;
    }
  } on Object {
    // 原生通道不可用时继续尝试 scheme 回退。
  }
  try {
    await const AndroidIntent(
      action: 'android.intent.action.VIEW',
      data: 'weixin://',
    ).launch();
    return true;
  } on Object {
    return false;
  }
}

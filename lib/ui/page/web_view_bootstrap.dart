import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:prism_ui/prism_ui.dart';

Object? _configuredPlatform;

/// 等待当前路由入场动画结束后，再关闭 WebView 调试开关。
///
/// Android 首次初始化 Chromium 与 Hybrid Composition 平台视图会占用主线程；
/// 等页面滑入完成再挂载可避免转场掉帧，并对同一平台实例在进程内只配置一次。
Future<void> prepareWebView(BuildContext context) async {
  PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
  await whenRouteSettled(context);
  if (!context.mounted) return;
  await WidgetsBinding.instance.endOfFrame;
  if (!context.mounted) return;
  final platform = InAppWebViewPlatform.instance;
  if (identical(_configuredPlatform, platform)) return;
  await InAppWebViewController.setWebContentsDebuggingEnabled(false);
  _configuredPlatform = platform;
}

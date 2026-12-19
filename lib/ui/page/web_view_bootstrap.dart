import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:prism_ui/prism_ui.dart';

// 只按平台实例共享关闭调试的结果，不缓存页面、控制器或会话数据。
final _configured = Expando<bool>();
final _configuring = Expando<Future<void>>();

Future<void> _disableDebugging(InAppWebViewPlatform platform) async {
  try {
    await Future<void>.sync(
      () => InAppWebViewController.setWebContentsDebuggingEnabled(false),
    );
    _configured[platform] = true;
  } finally {
    // 完成后释放 Future，避免保留首次调用的异步执行环境。
    _configuring[platform] = null;
  }
}

/// 路由稳定后才挂载。首次初始化 Chromium 前保留一帧，已配置的平台无需再等。
Future<void> prepareWebView(BuildContext context) async {
  PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
  await whenRouteSettled(context);
  while (context.mounted) {
    final platform = InAppWebViewPlatform.instance;
    if (platform == null) return;
    if (_configured[platform] == true) return;
    if (_configuring[platform] == null) {
      await WidgetsBinding.instance.endOfFrame;
      if (!context.mounted) return;
      if (!identical(platform, InAppWebViewPlatform.instance)) continue;
      if (_configured[platform] == true) return;
    }
    await (_configuring[platform] ??= _disableDebugging(platform));
    if (identical(platform, InAppWebViewPlatform.instance)) return;
  }
}

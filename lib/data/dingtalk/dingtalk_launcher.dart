import 'package:android_intent_plus/android_intent.dart';

enum DingTalkService {
  nightCheckIn('https://zhxg.hatu.edu.cn/wise/pages/ssgl/wqqd'),
  studentAffairs('https://zhxg.hatu.edu.cn/wise/pages/index/index');

  const DingTalkService(this.url);
  final String url;

  // android_intent_plus 6.1.0 的 launch 在解析失败时会 setPackage(null)。
  // parseAndLaunch 仅传 URI，IntentSender 直接 startActivity，无 Activity 时加 NEW_TASK。
  // AOSP Intent.parseUriInternal 在 URI_INTENT_SCHEME 下遇到 dingtalk: 会提前返回。
  // intent: 前缀使框架消费片段、设置包名，并以 scheme=dingtalk 重建无片段的 data。
  String get intentUri =>
      'intent://dingtalkclient/page/link?url=${Uri.encodeComponent(url)}'
      '#Intent;scheme=dingtalk;package=com.alibaba.android.rimet;end';
}

enum DingTalkOpenResult { requested, suppressed, failed }

class DingTalkLauncher {
  DingTalkLauncher({
    this.launch = AndroidIntent.parseAndLaunch,
    int Function()? now,
  }) : _now = now ?? (() => _clock.elapsedMilliseconds);

  static final _clock = Stopwatch()..start();
  final Future<void> Function(String) launch;
  final int Function() _now;
  int? _last;
  int _generation = 0;

  void onResume() {
    _generation++;
    _last = null;
  }

  Future<DingTalkOpenResult> open(DingTalkService service) async {
    final now = _now();
    final last = _last;
    if (last != null && now - last < 800) return DingTalkOpenResult.suppressed;
    _last = now;
    final generation = ++_generation;
    try {
      await launch(service.intentUri);
      return DingTalkOpenResult.requested;
    } on Object {
      // ActivityNotFound、SecurityException 以及通道故障统一报告失败。
      if (_generation == generation) _last = null;
      return DingTalkOpenResult.failed;
    }
  }
}

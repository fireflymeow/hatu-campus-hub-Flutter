import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_launcher.dart';

void main() {
  test('servicesContainOnlyFixedPublicAddressesInDisplayOrder', () {
    expect(DingTalkService.values.map((s) => s.url), [
      'https://zhxg.hatu.edu.cn/wise/pages/ssgl/wqqd',
      'https://zhxg.hatu.edu.cn/wise/pages/index/index',
    ]);
  });
  test('repeatedClickExpiresAndForegroundResets across services', () async {
    var now = 0;
    final sent = <String>[];
    final gate = DingTalkLauncher(
      now: () => now,
      launch: (uri) async => sent.add(uri),
    );
    Future<DingTalkOpenResult> open() =>
        gate.open(DingTalkService.nightCheckIn);
    expect(await open(), DingTalkOpenResult.requested);
    expect(
      await gate.open(DingTalkService.studentAffairs),
      DingTalkOpenResult.suppressed,
    );
    now = 799;
    expect(await open(), DingTalkOpenResult.suppressed);
    now = 800;
    expect(await open(), DingTalkOpenResult.requested);
    gate.onResume();
    expect(await open(), DingTalkOpenResult.requested);
    expect(sent.length, 3);
  });
  test('intent scheme locks package and restores exact once-encoded data', () {
    for (final service in DingTalkService.values) {
      final encoded = service.url.replaceAll(':', '%3A').replaceAll('/', '%2F');
      expect(
        service.intentUri,
        'intent://dingtalkclient/page/link?url=$encoded#Intent;scheme=dingtalk;package=com.alibaba.android.rimet;end',
      );
      final parts = service.intentUri.split('#Intent;');
      final scheme = parts.last.split(';').first.substring('scheme='.length);
      final data = Uri.parse(parts.first.replaceFirst('intent:', '$scheme:'));
      expect(
        data.toString(),
        'dingtalk://dingtalkclient/page/link?url=$encoded',
      );
      expect(data.hasFragment, isFalse);
      expect(data.queryParameters['url'], service.url);
    }
  });
  test('channel failures reset gate immediately', () async {
    var attempts = 0;
    final gate = DingTalkLauncher(
      now: () => 0,
      launch: (_) async {
        if (++attempts == 1) throw PlatformException(code: 'ActivityNotFound');
        if (attempts == 2) throw PlatformException(code: 'Security');
        if (attempts == 3) throw MissingPluginException();
      },
    );
    for (var i = 0; i < 3; i++) {
      expect(
        await gate.open(DingTalkService.studentAffairs),
        DingTalkOpenResult.failed,
      );
    }
    expect(
      await gate.open(DingTalkService.studentAffairs),
      DingTalkOpenResult.requested,
    );
  });
}

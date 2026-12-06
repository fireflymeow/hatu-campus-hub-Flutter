import '../app/app_store.dart';

enum WebLoginUserAgent {
  system('系统默认'),
  androidChrome(
    'Android Chrome',
    'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
  ),
  iphoneSafari(
    'iPhone Safari',
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 '
        '(KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1',
  ),
  dingTalk(
    '钉钉',
    'Mozilla/5.0 (Linux; Android 15) AppleWebKit/537.36 Chrome/131.0 '
        'Mobile Safari/537.36 DingTalk/7.6.0',
  ),
  custom('自定义');

  const WebLoginUserAgent(this.storedName, [this.value]);

  final String storedName;
  final String? value;

  String? resolve(String customValue) {
    if (this != custom) return value;
    return customValue.trim().isEmpty ? null : customValue;
  }

  static WebLoginUserAgent fromStored(String? name) =>
      values.where((preset) => preset.storedName == name).firstOrNull ?? system;
}

class WebLoginUserAgentStore {
  const WebLoginUserAgentStore(this._store);

  final AppStore _store;
  static const _presetKey = 'web-login-ua-preset';
  static const _customKey = 'web-login-ua-custom';

  Future<({WebLoginUserAgent preset, String custom})> read() async {
    final values = await Future.wait([
      _store.readDevicePreference(_presetKey),
      _store.readDevicePreference(_customKey),
    ]);
    return (
      preset: WebLoginUserAgent.fromStored(values[0]),
      custom: values[1] ?? '',
    );
  }

  Future<void> savePreset(WebLoginUserAgent preset) =>
      _store.writeDevicePreference(_presetKey, preset.storedName);

  Future<void> saveCustom(String custom) =>
      _store.writeDevicePreference(_customKey, custom);
}

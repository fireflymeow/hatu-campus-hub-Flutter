import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';

Map<String, Object?> _extension({
  required String mount,
  required String action,
  String? id = 'com.test.ext.entry',
  String? target,
  String? webUrl,
}) => {
  'id': ?id,
  'mount': mount,
  'action': action,
  'label': '打开入口',
  'target': ?target,
  'webUrl': ?webUrl,
};

void main() {
  test('缺失 id 的拓展项被 Schema 门禁拒绝', () {
    for (final raw in [
      _extension(mount: 'manualOnly', action: 'exportScheduleIcs', id: null),
      _extension(mount: 'manualOnly', action: 'exportScheduleIcs', id: '  '),
    ]) {
      expect(
        () => FeatureExtensionPluginSpec.fromMap(raw),
        throwsFormatException,
        reason: 'id=${raw['id']}',
      );
    }
  });

  test('quickJump 接受页面 ID 与 Hook 稳定目标并保留序列化值', () {
    for (final target in [
      'schedule',
      'host:schedule:add',
      'plugin:School.v2-01:node:_guide-1',
    ]) {
      final spec = FeatureExtensionPluginSpec.fromMap(
        _extension(mount: 'scheduleMenu', action: 'quickJump', target: target),
      );
      expect(spec.mount, ExtensionMountPoint.scheduleMenu);
      expect(spec.target, target);
      expect(spec.toJson()['target'], target);
      expect(FeatureExtensionPluginSpec.fromMap(spec.toJson()), spec);
    }
  });

  test('quickJump 稳定目标复用 Hook 语法并裁剪首尾空白', () {
    final spec = FeatureExtensionPluginSpec.fromMap(
      _extension(
        mount: 'manualOnly',
        action: 'quickJump',
        target: ' host:schedule:add ',
      ),
    );
    expect(spec.target, 'host:schedule:add');

    for (final target in ['host:schedule:add', 'plugin:school:node:guide']) {
      expect(
        () => PluginHookSpec.fromMap({
          'target': target,
          'appearance': {'label': '入口'},
        }),
        returnsNormally,
      );
    }
  });

  test('quickJump 拒绝未知宿主目标与不合法的节点目标', () {
    for (final target in [
      'host:schedule:edit',
      'plugin:a:node:guide',
      'plugin:${List.filled(65, 'a').join()}:node:guide',
      'plugin:school:node:',
      'plugin:school:node:guide:extra',
      'plugin:school:node:guide/page',
    ]) {
      expect(
        () => FeatureExtensionPluginSpec.fromMap(
          _extension(mount: 'manualOnly', action: 'quickJump', target: target),
        ),
        throwsFormatException,
        reason: target,
      );
    }
    expect(
      () => FeatureExtensionPluginSpec.fromMap(
        _extension(mount: 'manualOnly', action: 'quickJump'),
      ),
      throwsFormatException,
    );
  });

  test('scheduleMenu 与 scheduleAction 沿用同一套动作校验', () {
    for (final mount in ['scheduleAction', 'scheduleMenu']) {
      final export = FeatureExtensionPluginSpec.fromMap(
        _extension(mount: mount, action: 'exportScheduleIcs'),
      );
      expect(export.mount.name, mount);
      expect(export.action, ExtensionActionType.exportScheduleIcs);
      expect(export.toJson()['mount'], mount);

      final jump = FeatureExtensionPluginSpec.fromMap(
        _extension(mount: mount, action: 'quickJump', target: 'schedule'),
      );
      expect(jump.mount.name, mount);

      expect(
        () => FeatureExtensionPluginSpec.fromMap(
          _extension(
            mount: mount,
            action: 'openWebPage',
            webUrl: 'http://example.com',
          ),
        ),
        throwsFormatException,
      );
    }
  });
}

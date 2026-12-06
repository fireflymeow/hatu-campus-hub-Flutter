import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_repository.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/homework/homework_registry.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';

import '../../helpers/official_plugin_suites.dart';
import 'homework_fakes.dart';

class _MemoryAppStore implements AppStore {
  final preferences = <String, String>{};

  @override
  Future<String?> readDevicePreference(String key) async => preferences[key];

  @override
  Future<void> writeDevicePreference(String key, String value) async {
    preferences[key] = value;
  }

  @override
  Future<void> deleteDevicePreference(String key) async {
    preferences.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('切换来源保留两个独立快照和红点', () async {
    final appStore = _MemoryAppStore();
    await seedOfficialSuites(appStore, hatuCampus: false, homework: true);

    final cx = ChaoxingController(
      storage: MemorySecrets(),
      repository: ChaoxingRepository(
        dio: FixtureAdapter((_) => body('')).client(),
      ),
    );
    final fixture = FixtureAdapter(
      (r) => r.uri.path.endsWith('getHaveList')
          ? body('{"resultObject":{"items":[{"id":"1"}]}}')
          : body(
              '{"resultObject":{"items":[{"status":1,"end_time":"2026-01-02 00:00:00"}]}}',
            ),
    );
    final it = ItyxbController(
      storage: MemorySecrets(),
      clock: () => DateTime(2026),
      repository: ItyxbRepository(dio: fixture.client()),
    );
    final container = ProviderContainer(
      overrides: [
        appStoreProvider.overrideWith((_) async => appStore),
        chaoxingControllerProvider.overrideWith((_) => cx),
        ityxbControllerProvider.overrideWith((_) => it),
      ],
    );
    addTearDown(container.dispose);

    await container.read(installedPluginsProvider.future);
    await container.read(homeworkEnabledPluginIdsProvider.future);

    final subscription = container.listen(homeworkDueSoonProvider, (_, _) {});
    await cx.refresh(replacement: '_uid=1; UID=a');
    await it.refresh(replacement: 'ityxb_sss=b');
    expect(subscription.read(), isTrue);
    final courses = it.courses;
    container.read(homeworkSelectedSourceIdProvider.notifier).state =
        ityxbPluginId;
    container.read(homeworkSelectedSourceIdProvider.notifier).state =
        chaoxingPluginId;
    expect(it.courses, same(courses));
    expect(cx.loaded, isTrue);
    expect(fixture.requests.length, 2);
    await it.logout();
    expect(subscription.read(), isFalse);
    expect(cx.loaded, isTrue);
  });
}

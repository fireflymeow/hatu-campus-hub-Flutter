import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/app/automatic_refresh_policy.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_parser.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_repository.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_repository.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/data/security/password_protection.dart';

import 'data/homework/homework_fakes.dart';

void main() {
  test('LocalProfile 序列化、默认值和账号清理后持久化', () async {
    expect(LocalProfile.fromStored(null), const LocalProfile());
    expect(LocalProfile.fromStored('broken'), const LocalProfile());

    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    final container = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(container.dispose);

    expect(
      await container.read(localProfileProvider.future),
      const LocalProfile(),
    );
    await container.read(localProfileProvider.notifier).updateNickname('小湖同学');
    await container
        .read(localProfileProvider.notifier)
        .updateAvatarPath('/tmp/avatar.png');

    await store.setActiveAccount('20250001');
    await store.clearAccount('20250001');
    await store.setActiveAccount('');

    final reopened = ProviderContainer(
      overrides: [appStoreProvider.overrideWith((_) => store)],
    );
    addTearDown(reopened.dispose);
    final loaded = await reopened.read(localProfileProvider.future);
    expect(loaded.nickname, '小湖同学');
    expect(loaded.avatarPath, '/tmp/avatar.png');
  });

  test('AutomaticRefreshPolicy 支持 7 档课表自动更新间隔', () async {
    const base = 1000000;
    expect(
      AutomaticRefreshPolicy.isDue(
        base + 29000,
        base,
        intervalMinutes: AutomaticRefreshPolicy.everyOpenMinutes,
      ),
      isFalse,
    );
    expect(
      AutomaticRefreshPolicy.isDue(
        base + 30000,
        base,
        intervalMinutes: AutomaticRefreshPolicy.everyOpenMinutes,
      ),
      isTrue,
    );
    expect(
      AutomaticRefreshPolicy.isDue(
        base + 59 * 60 * 1000,
        base,
        intervalMinutes: 60,
      ),
      isFalse,
    );
    expect(
      AutomaticRefreshPolicy.isDue(
        base + 60 * 60 * 1000,
        base,
        intervalMinutes: 60,
      ),
      isTrue,
    );
    expect(
      AutomaticRefreshPolicy.isDue(
        base + 24 * 60 * 60 * 1000,
        base,
        intervalMinutes: AutomaticRefreshPolicy.manualOnlyMinutes,
      ),
      isFalse,
    );

    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    expect(await store.timetableSyncIntervalMinutes(), 180);
    await store.setTimetableSyncIntervalMinutes(720);
    expect(await store.timetableSyncIntervalMinutes(), 720);
    await store.setTimetableSyncIntervalMinutes(-1);
    expect(await store.timetableSyncIntervalMinutes(), -1);
  });

  test('ChaoxingController 提取 UID/姓名、保存凭据并支持独立退出', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    final secrets = MemorySecrets();
    final fixture = FixtureAdapter(
      (_) => body('<input id="userName" value="张三">'),
    );
    final controller = ChaoxingController(
      storage: secrets,
      probe: Hardware(),
      repository: ChaoxingRepository(dio: fixture.client()),
      metaStore: store,
    );
    addTearDown(controller.dispose);

    expect(parseCxCookieUid('_uid=123456; UID=fallback'), '123456');
    await controller.refresh(replacement: '_uid=123456; UID=abc');
    expect(controller.uid, '123456');
    expect(controller.displayName, '张三');
    expect(controller.isLoggedIn, isTrue);

    expect(await controller.saveCredentials('13800138000', 'secret'), isTrue);
    expect(controller.hasSavedCredentials, isTrue);
    expect(secrets.values.containsKey(SecretPurpose.homeworkVault), isTrue);

    await controller.logout();
    expect(controller.isLoggedIn, isFalse);
    expect(controller.uid, isNull);
    expect(controller.displayName, isNull);
    expect(controller.hasSavedCredentials, isFalse);
    expect(secrets.values, isEmpty);
  });

  test('ItyxbController 登录记录姓名并支持清除已保存凭据', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    final secrets = MemorySecrets();
    final fixture = FixtureAdapter((r) {
      if (r.uri.path.endsWith('/login')) {
        return body(
          '',
          headers: {
            'set-cookie': ['ityxb_sss=ok'],
          },
        );
      }
      if (r.uri.path.endsWith('loginInfo')) {
        return body('{"resultObject":{"name":"李四"}}');
      }
      return body('{"resultObject":{"items":[]}}');
    });
    final controller = ItyxbController(
      storage: secrets,
      probe: Hardware(),
      repository: ItyxbRepository(dio: fixture.client()),
      metaStore: store,
    );
    addTearDown(controller.dispose);

    expect(await controller.saveCredentials('13900139000', 'pass'), isTrue);
    expect(controller.displayName, '李四');
    expect(controller.username, '13900139000');
    expect(controller.canRelogin, isTrue);

    await controller.clearSavedCredentials();
    expect(controller.canRelogin, isFalse);
    expect(controller.isLoggedIn, isTrue);
    expect(
      (await controller.vault.readBucket('ityxb'))?.hasCredentials ?? false,
      isFalse,
    );
  });
}

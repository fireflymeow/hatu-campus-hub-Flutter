import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_controller.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';
import 'package:hatucampushub/data/core/school_session.dart';
import 'package:hatucampushub/data/core/student_profile.dart';
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/data/login/school_browser_cleaner.dart';
import 'package:hatucampushub/data/security/credential_vault.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';
import 'package:hatucampushub/data/security/session_vault.dart';

class _MemorySecretStorage implements SecretStorage {
  final values = <SecretPurpose, String>{};

  @override
  Future<String?> read(SecretPurpose purpose) async => values[purpose];

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    values[purpose] = value;
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    values.remove(purpose);
  }
}

class _FakeSchoolCleaner implements SchoolBrowserOriginCleaner {
  final calls = <List<String>>[];

  @override
  Future<void> clearSchoolOrigins({
    Iterable<String> extraOrigins = const [],
  }) async {
    calls.add(extraOrigins.toList());
  }
}

class _FakeLibraryCleaner implements LibraryBrowserOriginCleaner {
  var clearOriginCalls = 0;

  @override
  void markUsed() {}

  @override
  Future<void> clearLibraryOrigin() async {
    clearOriginCalls++;
  }

  @override
  Future<void> clearIfUsed() async {}
}

class _TimeoutSchoolCleaner implements SchoolBrowserOriginCleaner {
  var calls = 0;

  @override
  Future<void> clearSchoolOrigins({
    Iterable<String> extraOrigins = const [],
  }) async {
    calls++;
    throw TimeoutException('school webview cleanup timed out');
  }
}

class _TrackingWalDatabase extends SchoolCacheDatabase {
  _TrackingWalDatabase(super.executor);

  var truncateWalCalls = 0;

  @override
  Future<void> truncateWal() async {
    truncateWalCalls++;
    await super.truncateWal();
  }
}

void main() {
  test('登出触发教务 Origin 清理、图书馆强制按源清理以及 SQLite WAL 截断', () async {
    final database = _TrackingWalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    await store.setActiveAccount('20250001');
    await store.recordAttempt('20250001', 100);

    final secrets = _MemorySecretStorage();
    final schoolCleaner = _FakeSchoolCleaner();
    final libraryCleaner = _FakeLibraryCleaner();

    final controller = AppController(
      store: store,
      sessions: SessionVault(storage: secrets),
      credentials: CredentialVault(storage: secrets),
      schoolBrowserCleaner: schoolCleaner,
      schoolBrowserOrigins: const ['https://jw.demo.edu.cn/login'],
      onClearAccount: (_) => libraryCleaner.clearOnLogout(),
      resumedSession: const SchoolSession(
        account: '20250001',
        token: 'tok',
        profile: StudentProfile(account: '20250001'),
      ),
    );
    addTearDown(controller.dispose);

    await controller.logout();

    expect(schoolCleaner.calls, [
      ['https://jw.demo.edu.cn/login'],
    ]);
    expect(libraryCleaner.clearOriginCalls, 1);
    expect(database.truncateWalCalls, 1);
    expect(await store.activeAccount(), isEmpty);
  });

  test('教务与图书馆 WebView 清理均超时时，登出仍清空 activeAccount 并完成状态切换', () async {
    final database = _TrackingWalDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = AppStore(database);
    await store.setActiveAccount('20250002');
    await store.recordAttempt('20250002', 200);

    final secrets = _MemorySecretStorage();
    final sessions = SessionVault(storage: secrets);
    final credentials = CredentialVault(storage: secrets);
    await sessions.save('20250002', 'saved-tok');

    final schoolCleaner = _TimeoutSchoolCleaner();
    var onClearCalls = 0;

    final controller = AppController(
      store: store,
      sessions: sessions,
      credentials: credentials,
      now: () => DateTime.fromMillisecondsSinceEpoch(200),
      schoolBrowserCleaner: schoolCleaner,
      schoolBrowserOrigins: const ['https://jw.demo.edu.cn/login'],
      onClearAccount: (_) async {
        onClearCalls++;
        throw TimeoutException('library webview cleanup timed out');
      },
      resumedSession: const SchoolSession(
        account: '20250002',
        token: 'saved-tok',
        profile: StudentProfile(account: '20250002'),
      ),
    );
    addTearDown(controller.dispose);
    await controller.initialize();
    expect(controller.state.account, '20250002');
    expect(controller.state.authenticated, isTrue);

    await controller.logout();

    expect(schoolCleaner.calls, 1);
    expect(onClearCalls, 1);
    expect(database.truncateWalCalls, 1);
    expect(await store.activeAccount(), isEmpty);
    expect(await sessions.load('20250002'), isNull);
    expect(controller.state.account, isEmpty);
    expect(controller.state.authenticated, isFalse);
    expect(controller.state.requiresLogin, isFalse);
    expect(controller.state.syncing, isFalse);
    expect(controller.state.issue, isNull);
  });
}

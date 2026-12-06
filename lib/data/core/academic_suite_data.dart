import '../security/credential_vault.dart';
import '../security/secure_secret_store.dart';
import '../security/session_vault.dart';
import 'school_cache_database.dart';
import 'school_session.dart';

/// 暂停教务时保留仅内存会话，卸载前等待控制器结束在途写入。
class AcademicSuiteRuntime {
  static final _suites = <String, AcademicSuiteRuntime>{};
  static AcademicSuiteRuntime forSuite(String id) =>
      _suites.putIfAbsent(id, AcademicSuiteRuntime.new);

  SchoolSession? session;
  Future<void> Function()? stop;
  Future<void>? draining;
}

Future<void> clearAcademicSuiteData(
  String suiteId, {
  SchoolCacheDatabase? database,
  SecretStorage? storage,
  Future<void> Function()? retireCourses,
}) async {
  if (suiteId.isEmpty) throw ArgumentError.value(suiteId);
  final runtime = AcademicSuiteRuntime._suites.remove(suiteId);
  await runtime?.stop?.call();
  await runtime?.draining;
  await retireCourses?.call();
  final secrets = storage ?? FlutterSecretStorage.academicSuite(suiteId);
  final db = database ?? await SchoolCacheDatabase.open();
  try {
    await Future.wait([
      CredentialVault(storage: secrets).clear(),
      SessionVault(storage: secrets).clear(),
      db.clearAcademicSuite(suiteId),
    ]);
  } finally {
    if (database == null) await db.close();
  }
}

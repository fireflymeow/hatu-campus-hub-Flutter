import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/feature_read_metadata.dart';
import 'package:hatucampushub/data/app/sync_status.dart';
import 'package:hatucampushub/data/core/response_meta.dart';

void main() {
  test('loadingAndActualErrorTakePrecedenceOverWarnings', () {
    final warnings = syncWarnings(
      const AppState(authenticated: true, requiresLogin: true),
    );
    expect(
      syncStatus(loading: true, error: '网络不可用', warnings: warnings),
      SyncStatus.loading,
    );
    expect(
      syncStatus(loading: false, error: '网络不可用', warnings: warnings),
      SyncStatus.error,
    );
    expect(
      syncStatus(loading: false, error: null, warnings: warnings),
      SyncStatus.warning,
    );
  });

  test('expiredSessionWarnsOnlyOnce', () {
    expect(syncWarnings(const AppState(authenticated: true)), isEmpty);
    expect(
      syncWarnings(const AppState(authenticated: true, requiresLogin: true)),
      [SyncWarning.sessionExpired],
    );
    expect(syncWarnings(const AppState(account: 'synthetic-account')), [
      SyncWarning.sessionExpired,
    ]);
    expect(syncWarnings(const AppState()), isEmpty);
    expect(syncWarnings(const AppState(requiresLogin: true)), isEmpty);
  });

  test('storageFailureDoesNotMasqueradeAsUnsupportedDevice', () {
    expect(
      syncWarnings(
        const AppState(
          account: 'synthetic-account',
          issue: AppIssue.storageFailed,
        ),
      ),
      hasLength(1),
    );
    expect(
      syncStatus(loading: false, error: null, warnings: []),
      SyncStatus.normal,
    );
  });

  test('borrowMetadataKeepsSourceAndShanghaiTime', () {
    final instant = DateTime.parse('2026-10-14T06:51:00Z');
    final online = FeatureReadMetadata(const ResponseMeta(), readAt: instant);
    final cached = FeatureReadMetadata(
      ResponseMeta(cachedAt: instant.millisecondsSinceEpoch),
      readAt: instant.add(const Duration(days: 1)),
    );
    expect(online.cached, isFalse);
    expect(cached.cached, isTrue);
    expect(
      online.label(onlineLabel: '最近读取', cacheLabel: '离线缓存'),
      '最近读取 · 2026/10/14 14:51',
    );
    expect(cached.timestamp, '2026/10/14 14:51');
    expect(
      cached.label(onlineLabel: '最近读取', cacheLabel: '离线缓存'),
      '离线缓存 · 2026/10/14 14:51',
    );
  });
}

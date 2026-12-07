import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/app/app_state.dart';
import 'package:hatucampushub/data/app/sync_status.dart';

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
}

import 'app_state.dart';

enum SyncStatus { loading, error, warning, normal }

enum SyncWarning { sessionExpired }

List<SyncWarning> syncWarnings(AppState state) => [
  if ((state.account.isNotEmpty || state.authenticated) &&
      (state.requiresLogin || !state.authenticated))
    SyncWarning.sessionExpired,
];

SyncStatus syncStatus({
  required bool loading,
  required Object? error,
  required Iterable<SyncWarning> warnings,
}) {
  if (loading) return SyncStatus.loading;
  if (error != null) return SyncStatus.error;
  return warnings.isNotEmpty ? SyncStatus.warning : SyncStatus.normal;
}

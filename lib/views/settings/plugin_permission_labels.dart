import 'package:hatucampushub/l10n/l10n.dart';

String pluginPermissionLabel(AppLocalizations l10n, String permission) {
  if (permission.startsWith('network:')) {
    return l10n.pluginPermissionNetworkTemplate(
      permission.substring('network:'.length),
    );
  }
  return switch (permission) {
    'webview:login' => l10n.pluginPermissionWebviewLogin,
    'script:sandbox_js' => l10n.pluginPermissionSandboxJs,
    'timetable:read_write' => l10n.pluginPermissionTimetableReadWrite,
    'feature:mount' => l10n.pluginPermissionFeatureMount,
    'homework:read' => l10n.pluginPermissionHomeworkRead,
    'homework:read_write' => l10n.pluginPermissionHomeworkReadWrite,
    'storage:export' => l10n.pluginPermissionStorageExport,
    'clipboard:write' => l10n.pluginPermissionClipboardWrite,
    'navigation:jump' => l10n.pluginPermissionNavigationJump,
    _ => l10n.pluginPermissionUnknownTemplate(permission),
  };
}

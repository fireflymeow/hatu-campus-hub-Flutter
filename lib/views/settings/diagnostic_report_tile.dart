import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/diagnostics/diagnostic_report_builder.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:share_plus/share_plus.dart';

typedef DiagnosticShareHandler = Future<ShareResult> Function(
  ShareParams params,
);

/// 设置页诊断报告导出入口；报告字节只经内存文件交给系统分享面板。
class DiagnosticReportTile extends ConsumerStatefulWidget {
  const DiagnosticReportTile({super.key, this.shareHandler});

  @visibleForTesting
  final DiagnosticShareHandler? shareHandler;

  @override
  ConsumerState<DiagnosticReportTile> createState() =>
      _DiagnosticReportTileState();
}

class _DiagnosticReportTileState extends ConsumerState<DiagnosticReportTile> {
  var _exporting = false;

  Future<void> _exportReport() async {
    if (_exporting) return;
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: dialogContext.l10n.settingsDiagnosticReportConfirmTitle,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.uiCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(dialogContext.l10n.settingsDiagnosticReportExport),
            ),
          ],
          child: Text(dialogContext.l10n.settingsDiagnosticReportConfirmBody),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _exporting = true);
    try {
      final bytes = await ref
          .read(diagnosticReportBuilderProvider)
          .buildJsonBytes();
      const fileName = 'hatu-diagnostic-report.json';
      final share = widget.shareHandler ?? SharePlus.instance.share;
      await share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/json')],
          fileNameOverrides: const [fileName],
        ),
      );
    } on Object {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.settingsDiagnosticReportFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecorationListItem(
      leading: const GlyphIcon(HatuGlyphs.fileText),
      title: Text(context.l10n.settingsDiagnosticReportTitle),
      trailing: _exporting ? const ActivityIndicator(size: 16) : null,
      onPressed: _exporting ? null : () => unawaited(_exportReport()),
    );
  }
}

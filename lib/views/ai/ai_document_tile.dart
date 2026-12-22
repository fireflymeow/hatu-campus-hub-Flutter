import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

class AiDocumentTile extends StatelessWidget {
  const AiDocumentTile({
    super.key,
    required this.attachment,
    this.onRemove,
    this.uploadProgress,
    this.failed = false,
    this.onRetry,
  });

  final AiImageAttachment attachment;
  final VoidCallback? onRemove;

  /// `0.0..1.0` 时显示解析进度条；为 `null` 表示已完成。
  final double? uploadProgress;

  /// 解析失败态，支持点击重试。
  final bool failed;
  final VoidCallback? onRetry;

  (String label, Color accent) _badgeFor(String name, ColorScheme colorScheme) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) {
      return ('PDF', colorScheme.error);
    }
    if (lower.endsWith('.xlsx') ||
        lower.endsWith('.xls') ||
        lower.endsWith('.csv')) {
      return ('XLS', colorScheme.success);
    }
    if (lower.endsWith('.docx') || lower.endsWith('.doc')) {
      return ('DOC', colorScheme.primary);
    }
    if (lower.endsWith('.pptx') || lower.endsWith('.ppt')) {
      return ('PPT', colorScheme.warning);
    }
    if (lower.endsWith('.dart') ||
        lower.endsWith('.py') ||
        lower.endsWith('.js') ||
        lower.endsWith('.ts') ||
        lower.endsWith('.json') ||
        lower.endsWith('.yaml') ||
        lower.endsWith('.yml') ||
        lower.endsWith('.md')) {
      return ('CODE', colorScheme.tertiary);
    }
    return ('FILE', colorScheme.primary);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final bytes = attachment.sizeBytes;
    final size = switch (bytes) {
      < 1024 => '$bytes B',
      < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(1)} KB',
      _ => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
    };
    final isUploading = uploadProgress != null && uploadProgress! < 1.0;
    final metadata = failed
        ? l10n.aiFileUploadFailed
        : isUploading
        ? '$size · ${l10n.aiFileUploading}'
        : [
            size,
            if (attachment.documentUnits > 0)
              attachment.name.toLowerCase().endsWith('.xlsx')
                  ? l10n.aiFileSheets(attachment.documentUnits)
                  : l10n.aiFilePages(attachment.documentUnits),
          ].join(' · ');

    final (badgeLabel, badgeAccent) = _badgeFor(attachment.name, colorScheme);
    final effectiveAccent = failed ? colorScheme.error : badgeAccent;

    return SizedBox(
      width: onRemove == null ? 230 : 200,
      child: Card(
        onPressed: failed ? onRetry : null,
        padding: EdgeInsets.zero,
        child: ClipPath.shape(
          shape: AppShape.md,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: effectiveAccent.withValues(alpha: 0.14),
                        shape: AppShape.sm,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 1,
                          children: [
                            GlyphIcon(
                              failed ? AppGlyphs.warning : HatuGlyphs.fileText,
                              size: 14,
                              color: effectiveAccent,
                            ),
                            Text(
                              badgeLabel,
                              style: AppTextStyle.caption2
                                  .of(context, emphasized: true)
                                  .copyWith(color: effectiveAccent),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            attachment.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.footnote.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                          Text(
                            metadata,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyle.caption1
                                .of(context)
                                .copyWith(
                                  color: failed
                                      ? colorScheme.error
                                      : colorScheme.onSurfaceVariant,
                                ),
                          ),
                          if (!failed && !isUploading) ...[
                            if (attachment.omittedCharacters > 0)
                              Text(
                                l10n.aiFileTruncated(
                                  attachment.omittedCharacters,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.caption1.of(context),
                              )
                            else if (attachment.scannedPages.isNotEmpty)
                              Text(
                                l10n.aiFileRendered(
                                  attachment.scannedPages.length,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.caption1.of(context),
                              ),
                          ],
                        ],
                      ),
                    ),
                    if (onRemove case final remove?)
                      Tooltip(
                        message: l10n.aiFileRemove,
                        child: GestureDetector(
                          onTap: remove,
                          behavior: HitTestBehavior.opaque,
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: GlyphIcon(AppGlyphs.close, size: 14),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (isUploading)
                SizedBox(
                  height: 2.5,
                  child: ColoredBox(
                    color: colorScheme.onSurface.withValues(alpha: 0.08),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: uploadProgress!.clamp(0.05, 1.0),
                        child: ColoredBox(color: effectiveAccent),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

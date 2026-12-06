import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

class AiDocumentTile extends StatelessWidget {
  const AiDocumentTile({super.key, required this.attachment, this.onRemove});

  final AiImageAttachment attachment;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bytes = attachment.sizeBytes;
    final size = switch (bytes) {
      < 1024 => '$bytes B',
      < 1024 * 1024 => '${(bytes / 1024).toStringAsFixed(1)} KB',
      _ => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
    };
    final metadata = [
      size,
      if (attachment.documentUnits > 0)
        attachment.name.toLowerCase().endsWith('.xlsx')
            ? l10n.aiFileSheets(attachment.documentUnits)
            : l10n.aiFilePages(attachment.documentUnits),
    ].join(' · ');
    return SizedBox(
      width: onRemove == null ? 230 : 200,
      child: Card(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          spacing: 8,
          children: [
            const GlyphIcon(HatuGlyphs.fileText),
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
                    style: AppTextStyle.footnote.of(context, emphasized: true),
                  ),
                  Text(metadata, style: AppTextStyle.caption1.of(context)),
                  if (attachment.omittedCharacters > 0)
                    Text(
                      l10n.aiFileTruncated(attachment.omittedCharacters),
                      style: AppTextStyle.caption1.of(context),
                    )
                  else if (attachment.scannedPages.isNotEmpty)
                    Text(
                      l10n.aiFileRendered(attachment.scannedPages.length),
                      style: AppTextStyle.caption1.of(context),
                    ),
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
    );
  }
}

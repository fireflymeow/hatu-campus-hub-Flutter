import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/library/library_providers.dart';
import 'package:hatucampushub/data/library/library_qr_export.dart';
import 'package:hatucampushub/data/library/library_wechat_entry.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/library/library_image_viewer.dart';
import 'package:prism_ui/prism_ui.dart';

enum _SeatFeedbackTone { info, success, warning, error }

class _SeatFeedback {
  const _SeatFeedback(this.tone, this.message);

  final _SeatFeedbackTone tone;
  final String Function(AppLocalizations l10n) message;
}

class LibrarySeatView extends ConsumerStatefulWidget {
  const LibrarySeatView({super.key});

  // 官方二维码原图 1080 × 720。
  static const _qrAspectRatio = 1080 / 720;

  @override
  ConsumerState<LibrarySeatView> createState() => _LibrarySeatViewState();
}

class _LibrarySeatViewState extends ConsumerState<LibrarySeatView> {
  var _saving = false;
  var _guideOpen = false;
  _SeatFeedback? _feedback;

  Future<void> _saveQr() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _feedback = null;
    });
    LibraryQrSaveResult result;
    try {
      result = await ref.read(libraryQrSaveProvider)();
    } on Object {
      result = LibraryQrSaveResult.failed;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _feedback = switch (result) {
        LibraryQrSaveResult.saved => _SeatFeedback(
          _SeatFeedbackTone.success,
          (l10n) => l10n.librarySeatSaveSuccess,
        ),
        LibraryQrSaveResult.permissionDenied => _SeatFeedback(
          _SeatFeedbackTone.warning,
          (l10n) => l10n.librarySeatSavePermissionDenied,
        ),
        LibraryQrSaveResult.failed => _SeatFeedback(
          _SeatFeedbackTone.error,
          (l10n) => l10n.librarySeatSaveFailed,
        ),
      };
    });
  }

  Future<void> _copyNickname() async {
    try {
      await copyLibraryNickname();
      if (!mounted) return;
      setState(() {
        _feedback = _SeatFeedback(
          _SeatFeedbackTone.info,
          (l10n) => l10n.librarySeatNicknameCopiedTemplate(libraryNickname),
        );
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _feedback = _SeatFeedback(
          _SeatFeedbackTone.error,
          (l10n) => l10n.librarySeatNicknameCopyFailed,
        );
      });
    }
  }

  Future<void> _openWeChat() async {
    var copied = false;
    try {
      await copyLibraryNickname();
      copied = true;
    } on Object {
      copied = false;
    }
    var opened = false;
    try {
      opened = await ref.read(libraryWeChatOpenerProvider)();
    } on Object {
      opened = false;
    }
    if (!mounted) return;
    if (!opened) {
      setState(() {
        _feedback = _SeatFeedback(
          _SeatFeedbackTone.error,
          (l10n) => l10n.librarySeatOpenWeChatFailed,
        );
      });
    } else {
      if (_feedback != null) {
        setState(() => _feedback = null);
      }
      showAppToast(
        context,
        copied
            ? context.l10n.librarySeatCopiedOpeningWeChatTemplate(
                libraryNickname,
              )
            : context.l10n.librarySeatOpeningWeChat,
        level: BannerLevel.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    const qrImage = AssetImage(libraryQrAsset);

    return PageScaffold(
      title: l10n.featureEntryLibrarySeats,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            ListHeader(title: l10n.librarySeatQrTitle, atTop: true),
            Semantics(
              button: true,
              image: true,
              label: l10n.librarySeatQrSemantics,
              child: Card(
                radius: AppCorner.lg,
                padding: figureCardPadding,
                onPressed: () => unawaited(
                  openLibraryImageViewer(
                    context,
                    title: l10n.librarySeatQrViewerTitle,
                    image: qrImage,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    // 保持扫码静区与高对比度，暗色模式下不反转二维码底色。
                    Surface(
                      color: Colors.white,
                      shape: AppShape.md,
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: AspectRatio(
                          aspectRatio: LibrarySeatView._qrAspectRatio,
                          child: Image(
                            image: qrImage,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                            frameBuilder:
                                (_, child, frame, wasSynchronouslyLoaded) {
                                  if (wasSynchronouslyLoaded || frame != null) {
                                    return child;
                                  }
                                  return const Center(
                                    child: ActivityIndicator(),
                                  );
                                },
                          ),
                        ),
                      ),
                    ),
                    Text(
                      l10n.librarySeatQrTapHint,
                      textAlign: TextAlign.center,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final stacked = constraints.maxWidth < 340 || textScale > 1.25;
                final saveButton = TonalButton(
                  glyph: HatuGlyphs.download,
                  label: _saving
                      ? l10n.librarySeatSavingQr
                      : l10n.librarySeatSaveQr,
                  onPressed: _saving ? null : () => unawaited(_saveQr()),
                );
                final copyButton = TonalButton(
                  glyph: AppGlyphs.copy,
                  label: l10n.librarySeatCopyNickname,
                  onPressed: () => unawaited(_copyNickname()),
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [saveButton, copyButton],
                  );
                }
                return Row(
                  spacing: 10,
                  children: [
                    Expanded(child: saveButton),
                    Expanded(child: copyButton),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => unawaited(_openWeChat()),
              icon: const GlyphIcon(AppGlyphs.openExternal),
              label: Text(l10n.librarySeatOpenWeChat),
            ),
            if (_feedback case final feedback?) ...[
              const SizedBox(height: 12),
              _SeatFeedbackCard(feedback: feedback),
            ],
            const SizedBox(height: 16),
            generateGroup([
              Semantics(
                button: true,
                expanded: _guideOpen,
                label: _guideOpen
                    ? l10n.librarySeatCollapseGuideSemantics
                    : l10n.librarySeatExpandGuideSemantics,
                child: DecorationListItem(
                  alignment: _guideOpen
                      ? ListRowAlignment.top
                      : ListRowAlignment.center,
                  leading: const GlyphIcon(AppGlyphs.info),
                  title: Text(l10n.librarySeatHowToTitle),
                  subtitle: ReducibleAnimatedSize(
                    duration: midDuration,
                    child: !_guideOpen
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              l10n.librarySeatHowToBody,
                              style: AppTextStyle.subheadline
                                  .of(context)
                                  .copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                  ),
                  trailing: GlyphIcon(
                    _guideOpen ? AppGlyphs.chevronUp : AppGlyphs.chevronDown,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _guideOpen = !_guideOpen),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _SeatFeedbackCard extends StatelessWidget {
  const _SeatFeedbackCard({required this.feedback});

  final _SeatFeedback feedback;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (toneColor, glyph) = switch (feedback.tone) {
      _SeatFeedbackTone.info => (colorScheme.onSurfaceVariant, AppGlyphs.info),
      _SeatFeedbackTone.success => (colorScheme.success, AppGlyphs.checkCircle),
      _SeatFeedbackTone.warning => (colorScheme.warning, AppGlyphs.warning),
      _SeatFeedbackTone.error => (colorScheme.error, AppGlyphs.error),
    };

    return Semantics(
      liveRegion: true,
      child: Card(
        radius: AppCorner.lg,
        inert: true,
        padding: figureCardPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: GlyphIcon(glyph, size: 18, color: toneColor),
            ),
            Expanded(
              child: Text(
                feedback.message(l10n),
                style: AppTextStyle.subheadline
                    .of(context)
                    .copyWith(color: toneColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

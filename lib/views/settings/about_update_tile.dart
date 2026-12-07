import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/app_update.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

enum _AboutUpdatePhase { idle, checking, upToDate, updateAvailable, failed }

class AboutUpdateTile extends ConsumerStatefulWidget {
  const AboutUpdateTile({
    super.key,
    required this.currentVersion,
    this.urlLauncher = launchWebViewInBrowser,
  });

  final String? currentVersion;
  final WebViewExternalLauncher urlLauncher;

  @override
  ConsumerState<AboutUpdateTile> createState() => _AboutUpdateTileState();
}

class _AboutUpdateTileState extends ConsumerState<AboutUpdateTile> {
  _AboutUpdatePhase _phase = _AboutUpdatePhase.idle;
  AppUpdateCheckResult? _result;
  var _requestSerial = 0;

  Future<void> _checkForUpdate() async {
    final currentVersion = widget.currentVersion?.trim() ?? '';
    if (currentVersion.isEmpty) return;
    final serial = ++_requestSerial;
    setState(() {
      _phase = _AboutUpdatePhase.checking;
    });
    try {
      final checker = ref.read(appUpdateCheckerProvider);
      final result = await checker(currentVersion);
      if (!mounted || serial != _requestSerial) return;
      setState(() {
        _result = result;
        _phase = result.updateAvailable
            ? _AboutUpdatePhase.updateAvailable
            : _AboutUpdatePhase.upToDate;
      });
    } on Object {
      if (!mounted || serial != _requestSerial) return;
      setState(() {
        _result = null;
        _phase = _AboutUpdatePhase.failed;
      });
    }
  }

  Future<void> _openDownload(AppUpdateCheckResult result) async {
    final download = result.download;
    var url = download.url;
    final acceleratedUrl = download.preferredAcceleratedUrl;
    if (download.kind == AppUpdateDownloadKind.apk && acceleratedUrl != null) {
      final selected = await showSheet<String>(
        context: context,
        builder: (_) => _AboutUpdateDownloadSheet(
          version: result.release.version.toString(),
          download: download,
        ),
      );
      if (!mounted || selected == null) return;
      url = selected;
    }
    try {
      await widget.urlLauncher(url);
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.settingsAboutOpenLinkFailed,
        level: BannerLevel.warning,
      );
    }
  }

  void _handlePressed() {
    if (_phase == _AboutUpdatePhase.checking) return;
    final result = _result;
    if (_phase == _AboutUpdatePhase.updateAvailable && result != null) {
      unawaited(_openDownload(result));
      return;
    }
    unawaited(_checkForUpdate());
  }

  String _subtitle(AppLocalizations l10n) {
    final result = _result;
    return switch (_phase) {
      _AboutUpdatePhase.idle => l10n.settingsAboutUpdateIdleBody,
      _AboutUpdatePhase.checking => l10n.settingsAboutUpdateCheckingBody,
      _AboutUpdatePhase.upToDate => l10n.settingsAboutUpdateLatestBody(
        result?.currentVersion.toString() ?? widget.currentVersion ?? '',
      ),
      _AboutUpdatePhase.updateAvailable =>
        result?.download.kind == AppUpdateDownloadKind.apk &&
                result?.download.abi != null
            ? l10n.settingsAboutUpdateAvailableBody(
                result!.release.version.toString(),
                result.download.abi!,
              )
            : l10n.settingsAboutUpdateAvailablePageBody(
                result?.release.version.toString() ?? '',
              ),
      _AboutUpdatePhase.failed => l10n.settingsAboutUpdateErrorBody,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final leading = switch (_phase) {
      _AboutUpdatePhase.idle => GlyphIcon(
        AppGlyphs.cloudSync,
        color: colorScheme.primary,
      ),
      _AboutUpdatePhase.checking => const ActivityIndicator(),
      _AboutUpdatePhase.upToDate => GlyphIcon(
        AppGlyphs.checkCircle,
        color: colorScheme.success,
      ),
      _AboutUpdatePhase.updateAvailable => GlyphIcon(
        AppGlyphs.cloudDownload,
        color: colorScheme.primary,
      ),
      _AboutUpdatePhase.failed => GlyphIcon(
        AppGlyphs.warning,
        color: colorScheme.warning,
      ),
    };
    final canCheck = widget.currentVersion?.trim().isNotEmpty == true;
    final enabled =
        _phase != _AboutUpdatePhase.checking &&
        (canCheck || _phase == _AboutUpdatePhase.updateAvailable);
    return DecorationListItem(
      key: const ValueKey('about-update-tile'),
      leading: leading,
      title: Text(l10n.settingsAboutUpdateTitle),
      subtitle: Text(_subtitle(l10n)),
      trailing: _phase == _AboutUpdatePhase.checking
          ? null
          : GlyphIcon(
              _phase == _AboutUpdatePhase.updateAvailable
                  ? AppGlyphs.openExternal
                  : AppGlyphs.refresh,
            ),
      onPressed: enabled ? _handlePressed : null,
    );
  }
}

class _AboutUpdateDownloadSheet extends StatelessWidget {
  const _AboutUpdateDownloadSheet({
    required this.version,
    required this.download,
  });

  final String version;
  final AppUpdateDownload download;

  String _hostLabel(String url) => Uri.tryParse(url)?.host ?? url;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final acceleratedUrl = download.preferredAcceleratedUrl;
    final abi = download.abi ?? '';
    return PageScaffold(
      title: l10n.settingsAboutUpdateDownloadSheetTitle(version),
      body: ListView(
        padding: context.listInsets.page(
          top: context.contentTopPadding,
          bottom: 24 + context.bottomInset,
        ),
        children: [
          Text(
            l10n.settingsAboutUpdateDownloadSheetBody(abi),
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          generateSection(
            items: [
              if (acceleratedUrl != null)
                DecorationListItem(
                  key: const ValueKey('about-update-download-mirror'),
                  leading: const GlyphIcon(HatuGlyphs.download),
                  title: Text(l10n.settingsAboutUpdateDownloadMirrorTitle),
                  subtitle: Text(
                    l10n.settingsAboutUpdateDownloadMirrorBody(
                      _hostLabel(acceleratedUrl),
                    ),
                  ),
                  trailing: const GlyphIcon(AppGlyphs.openExternal),
                  onPressed: () => Navigator.of(context).pop(acceleratedUrl),
                ),
              DecorationListItem(
                key: const ValueKey('about-update-download-official'),
                leading: const GlyphIcon(AppGlyphs.link),
                title: Text(l10n.settingsAboutUpdateDownloadOfficialTitle),
                subtitle: Text(l10n.settingsAboutUpdateDownloadOfficialBody),
                trailing: const GlyphIcon(AppGlyphs.openExternal),
                onPressed: () => Navigator.of(context).pop(download.url),
              ),
            ],
            last: true,
          ),
        ],
      ),
    );
  }
}

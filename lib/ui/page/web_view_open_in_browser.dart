import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

typedef WebViewUrlReader = Future<String?> Function();
typedef WebViewExternalLauncher = Future<void> Function(String url);

Future<void> launchWebViewInBrowser(String url) =>
    AndroidIntent(action: 'action_view', data: url).launch();

final _openableControlChars = RegExp(r'[\x00-\x1f\x7f]');
final _openableDisallowedChars = RegExp(r'[\x00-\x20\x7f]');

bool isOpenableWebUrl(String? raw) {
  if (raw == null || _openableControlChars.hasMatch(raw)) return false;
  final text = raw.trim();
  if (text.isEmpty || _openableDisallowedChars.hasMatch(text)) return false;
  final uri = Uri.tryParse(text);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.port > 65535) {
    return false;
  }
  final afterScheme = text.indexOf('://');
  if (afterScheme < 0) return false;
  final authorityEnd = text.indexOf(RegExp(r'[/?#]'), afterScheme + 3);
  final authority = authorityEnd < 0
      ? text.substring(afterScheme + 3)
      : text.substring(afterScheme + 3, authorityEnd);
  return !authority.contains('@');
}

Future<void> openWebViewInBrowser(
  BuildContext context, {
  required String? fallbackUrl,
  required WebViewUrlReader readUrl,
  WebViewExternalLauncher launcher = launchWebViewInBrowser,
}) async {
  String? liveUrl;
  try {
    liveUrl = await readUrl();
  } on Object {
    liveUrl = null;
  }
  if (!context.mounted) return;
  final target = liveUrl ?? fallbackUrl;
  if (!isOpenableWebUrl(target)) return;
  try {
    await launcher(target!.trim());
  } on Object {
    if (!context.mounted) return;
    showAppToast(
      context,
      context.l10n.webViewOpenInBrowserFailed,
      level: BannerLevel.error,
    );
  }
}

/// WebView 顶栏的「用浏览器打开」按钮；启用态跟随当前跟踪地址，点击时仍重读 WebView 实时地址。
class WebViewOpenInBrowserButton extends StatelessWidget {
  const WebViewOpenInBrowserButton({
    super.key,
    required this.currentUrl,
    required this.readUrl,
    this.launcher = launchWebViewInBrowser,
  });

  final ValueListenable<String?> currentUrl;
  final WebViewUrlReader readUrl;
  final WebViewExternalLauncher launcher;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: currentUrl,
      builder: (context, url, _) {
        final enabled = isOpenableWebUrl(url);
        return IconButton(
          key: ValueKey(('webViewOpenInBrowser', enabled)),
          tooltip: context.l10n.webViewOpenInBrowser,
          onPressed: enabled
              ? () => unawaited(
                  openWebViewInBrowser(
                    context,
                    fallbackUrl: url,
                    readUrl: readUrl,
                    launcher: launcher,
                  ),
                )
              : null,
          icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.openExternal)),
        );
      },
    );
  }
}

// Derived from chen08209/FlClash (GPL-3.0): lib/views/navigation.dart（已修改）

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/about_view.dart';
import 'package:hatucampushub/views/settings/account_view.dart';
import 'package:hatucampushub/views/settings/ai_settings_view.dart';
import 'package:hatucampushub/views/settings/appearance_view.dart';
import 'package:hatucampushub/views/settings/diagnostic_report_tile.dart';
import 'package:hatucampushub/views/settings/plugins_view.dart';
import 'package:hatucampushub/views/settings/reminder_settings_view.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:hatucampushub/views/settings/widget_settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageScaffold(
      title: l10n.settingsTitle,
      body: SettingsList(
        children: [
          generateGroup([
            _entry(
              context,
              l10n.settingsEntryAccount,
              HatuGlyphs.circleUserRound,
              const AccountView(),
            ),
            _entry(
              context,
              l10n.settingsAppearanceTitle,
              AppGlyphs.palette,
              const AppearanceView(),
            ),
          ]),
          generateSection(
            items: [
              _entry(
                context,
                l10n.settingsEntryReminders,
                HatuGlyphs.bell,
                const ReminderSettingsView(),
              ),
              _entry(
                context,
                l10n.settingsEntryWidgets,
                AppGlyphs.dashboard,
                const WidgetSettingsView(),
              ),
              _entry(
                context,
                l10n.pluginsTitle,
                AppGlyphs.puzzle,
                const PluginsView(),
              ),
              _entry(
                context,
                context.l10n.settingsEntryAi,
                AppGlyphs.sparkle,
                const AiSettingsView(),
              ),
            ],
          ),
          generateSection(items: [const DiagnosticReportTile()]),
          generateSection(
            items: [
              _entry(
                context,
                l10n.settingsAboutTitle,
                AppGlyphs.info,
                const AboutView(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _entry(BuildContext context, String title, Glyph glyph, Widget page) {
    return DecorationListItem(
      leading: GlyphIcon(glyph),
      title: Text(title),
      trailing: const GlyphIcon(AppGlyphs.chevronForward),
      onPressed: () => unawaited(BaseNavigator.push<void>(context, page)),
    );
  }
}

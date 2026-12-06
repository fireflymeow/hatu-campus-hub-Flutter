import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/library/library_databases.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/library/database_web_view.dart';
import 'package:prism_ui/prism_ui.dart';

const _builtinAccountDatabaseIds = <String>{'hbn_agriculture', 'hbn_finance'};

class LibraryDatabasesView extends StatelessWidget {
  const LibraryDatabasesView({super.key});

  void _openDatabase(BuildContext context, LibraryDatabase database) {
    if (_builtinAccountDatabaseIds.contains(database.id)) {
      showAppToast(
        context,
        context.l10n.libraryDatabaseBuiltinAccountToast,
        level: BannerLevel.info,
      );
    }
    if (database.url == null) {
      unawaited(
        BaseNavigator.push<void>(
          context,
          LibraryDatabaseGuideView(title: database.name),
        ),
      );
      return;
    }
    unawaited(
      BaseNavigator.push<void>(context, DatabaseWebView(database: database)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = libraryDatabases(l10n);

    return PageScaffold(
      title: l10n.featureEntryLibraryDatabase,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            generateGroup([
              for (final database in entries)
                DecorationListItem(
                  title: Text(database.name),
                  subtitle: Text(database.description),
                  trailing: const GlyphIcon(AppGlyphs.chevronForward),
                  onPressed: () => _openDatabase(context, database),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class LibraryDatabaseGuideView extends StatelessWidget {
  const LibraryDatabaseGuideView({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final steps = <(String title, String body)>[
      (
        l10n.libraryDatabasesGuideStep1Title,
        l10n.libraryDatabasesGuideStep1Body,
      ),
      (
        l10n.libraryDatabasesGuideStep2Title,
        l10n.libraryDatabasesGuideStep2Body,
      ),
      (
        l10n.libraryDatabasesGuideStep3Title,
        l10n.libraryDatabasesGuideStep3Body,
      ),
      (
        l10n.libraryDatabasesGuideStep4Title,
        l10n.libraryDatabasesGuideStep4Body,
      ),
      (
        l10n.libraryDatabasesGuideStep5Title,
        l10n.libraryDatabasesGuideStep5Body,
      ),
    ];

    return PageScaffold(
      title: title ?? l10n.libraryDatabasesGuideTitle,
      body: Builder(
        builder: (context) => ListView(
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 24 + context.bottomInset,
          ),
          children: [
            generateSection(
              atTop: true,
              items: [
                for (final (stepTitle, stepBody) in steps)
                  DecorationListItem(
                    alignment: ListRowAlignment.top,
                    title: Text(stepTitle),
                    subtitle: Text(stepBody),
                  ),
              ],
              footer: l10n.libraryDatabasesGuideFallback,
              last: true,
            ),
          ],
        ),
      ),
    );
  }
}

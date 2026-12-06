import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:prism_ui/prism_ui.dart';

/// 开源许可：条目实时取自 Flutter 的 [LicenseRegistry]，不维护手写清单。
class AboutLicensesView extends StatefulWidget {
  const AboutLicensesView({super.key});

  @override
  State<AboutLicensesView> createState() => _AboutLicensesViewState();
}

/// 一个依赖包的许可：同一包在多条目里重复出现时合并，正文按原文去重。
@immutable
class AboutLicensePackage {
  const AboutLicensePackage({required this.name, required this.paragraphs});

  final String name;
  final List<LicenseParagraph> paragraphs;
}

/// 把 [LicenseRegistry] 的裸条目按包名归并：同包同文只留一份，并包名排序。
/// 未声明包名的条目归入 [fallbackName]，避免许可原文在页面上丢失。
List<AboutLicensePackage> groupLicenseEntries(
  List<LicenseEntry> entries, {
  required String fallbackName,
}) {
  final paragraphsByName = <String, List<LicenseParagraph>>{};
  final seenTextsByName = <String, Set<String>>{};
  for (final entry in entries) {
    final paragraphs = entry.paragraphs.toList(growable: false);
    final names = entry.packages.isEmpty
        ? <String>[fallbackName]
        : entry.packages.toSet().toList(growable: false);
    for (final name in names) {
      final bucket = paragraphsByName.putIfAbsent(
        name,
        () => <LicenseParagraph>[],
      );
      final seen = seenTextsByName.putIfAbsent(name, () => <String>{});
      for (final paragraph in paragraphs) {
        if (seen.add(paragraph.text)) bucket.add(paragraph);
      }
    }
  }
  return paragraphsByName.entries
      .map(
        (entry) => AboutLicensePackage(
          name: entry.key,
          paragraphs: List<LicenseParagraph>.unmodifiable(entry.value),
        ),
      )
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

class _AboutLicensesViewState extends State<AboutLicensesView> {
  List<AboutLicensePackage>? _packages;
  var _failed = false;
  var _fallbackName = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _fallbackName = context.l10n.settingsAboutLicensesUnnamedTitle;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _packages = null;
      _failed = false;
    });
    try {
      final entries = await LicenseRegistry.licenses.toList();
      final packages = groupLicenseEntries(
        entries,
        fallbackName: _fallbackName,
      );
      if (!mounted) return;
      setState(() => _packages = packages);
    } on Object {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final packages = _packages;
    return PageScaffold(
      title: l10n.settingsAboutLicenseTitle,
      body: packages == null
          ? _status(
              label: _failed
                  ? l10n.settingsAboutLicenseError
                  : l10n.settingsAboutLicenseEmpty,
              isError: _failed,
              action: _failed
                  ? TextButton(
                      onPressed: () => unawaited(_load()),
                      child: Text(l10n.settingsAboutLicenseRetry),
                    )
                  : null,
              loading: !_failed,
            )
          : CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: context.listInsets.page(
                    top: context.contentTopPadding,
                    bottom: 24 + context.bottomInset,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      generateSliverSection(
                        title: l10n.settingsAboutLicensesOwnTitle,
                        items: const [0],
                        itemBuilder: (_) => DecorationListItem(
                          leading: const GlyphIcon(AppGlyphs.certificate),
                          title: Text(l10n.settingsAboutLicenseBody),
                          subtitle: Text(l10n.settingsAboutLicensesOwnBody),
                        ),
                        atTop: true,
                        footer: l10n.settingsAboutLicensesFooter,
                      ),
                      if (packages.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: IntrinsicHeight(
                              child: NullStatus(
                                label: l10n.settingsAboutLicenseEmpty,
                                illustration: const _LicensesIllustration(),
                              ),
                            ),
                          ),
                        )
                      else
                        generateSliverSection<AboutLicensePackage>(
                          title: l10n.settingsAboutLicensesDependenciesTitle,
                          items: packages,
                          itemBuilder: (package) {
                            return DecorationListItem(
                              title: Text(package.name),
                              subtitle: Text(
                                l10n.settingsAboutLicenseEntrySubtitle,
                              ),
                              trailing: const GlyphIcon(
                                AppGlyphs.chevronForward,
                              ),
                              onPressed: () => unawaited(
                                BaseNavigator.push<void>(
                                  context,
                                  _AboutLicenseTextView(
                                    title: package.name,
                                    paragraphs: package.paragraphs,
                                  ),
                                ),
                              ),
                            );
                          },
                          last: true,
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _status({
    required String label,
    required bool isError,
    required Widget? action,
    required bool loading,
  }) {
    if (loading) {
      return const Center(child: ActivityIndicator());
    }
    return Center(
      child: IntrinsicHeight(
        child: NullStatus(
          label: label,
          illustration: _LicensesIllustration(isError: isError),
          action: action,
        ),
      ),
    );
  }
}

class _AboutLicenseTextView extends StatelessWidget {
  const _AboutLicenseTextView({required this.title, required this.paragraphs});

  final String title;
  final List<LicenseParagraph> paragraphs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return PageScaffold(
      title: title,
      body: ListView(
        padding: context.listInsets.page(
          top: context.contentTopPadding,
          bottom: 24 + context.bottomInset,
        ),
        children: [
          if (paragraphs.isEmpty)
            Text(
              l10n.settingsAboutLicenseEmpty,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            )
          else
            SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final paragraph in paragraphs)
                    _LicenseParagraphText(paragraph: paragraph),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LicenseParagraphText extends StatelessWidget {
  const _LicenseParagraphText({required this.paragraph});

  final LicenseParagraph paragraph;

  @override
  Widget build(BuildContext context) {
    final centered = paragraph.indent == LicenseParagraph.centeredIndent;
    final indent = centered ? 0.0 : paragraph.indent * 16.0;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent),
      child: Text(
        paragraph.text,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: AppTextStyle.footnote.of(context),
      ),
    );
  }
}

class _LicensesIllustration implements Illustration {
  const _LicensesIllustration({this.isError = false});

  @override
  final bool isError;

  @override
  Glyph get glyph => HatuGlyphs.fileText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _LicensesIllustration && isError == other.isError;

  @override
  int get hashCode => Object.hash(_LicensesIllustration, isError);
}

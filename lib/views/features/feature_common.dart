import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/prism_ui.dart';

void openSchoolWebLogin(WidgetRef ref) {
  final loaded = ref.read(appControllerProvider).value;
  if (loaded != null) {
    loaded.setWebLoginOpen(true);
    return;
  }
  unawaited(
    ref
        .read(appControllerProvider.future)
        .then((controller) => controller.setWebLoginOpen(true)),
  );
}

final _featureDateFormats = <String, DateFormat>{};

DateFormat _featureDateFormat(String pattern) =>
    _featureDateFormats.putIfAbsent(pattern, () => DateFormat(pattern));

String formatFeatureSourceTime(
  AppLocalizations l10n, {
  required int timestamp,
  required bool fromCache,
}) {
  final formatted = _featureDateFormat(l10n.settingsSyncLastTimePattern).format(
    shanghaiTime(DateTime.fromMillisecondsSinceEpoch(timestamp, isUtc: true)),
  );
  return l10n.featureSourceTimeTemplate(
    fromCache ? l10n.coreHeaderSourceCache : l10n.coreHeaderSourceSync,
    formatted,
  );
}

class FeatureIllustration implements Illustration {
  const FeatureIllustration(this.glyph, {this.isError = false});

  @override
  final Glyph glyph;

  @override
  final bool isError;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeatureIllustration &&
          glyph == other.glyph &&
          isError == other.isError;

  @override
  int get hashCode => Object.hash(FeatureIllustration, glyph, isError);
}

class FeatureChoiceRow<T> extends StatelessWidget {
  const FeatureChoiceRow({
    super.key,
    required this.title,
    this.glyph,
    required this.value,
    required this.options,
    required this.onSelect,
    this.enabled = true,
  });

  final String title;
  final Glyph? glyph;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelect;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    PopupOpen? openMenu;
    final currentLabel = options[value] ?? '';
    return DecorationListItem(
      leading: glyph == null ? null : GlyphIcon(glyph!),
      title: Text(title),
      onPressed: enabled ? () => openMenu?.call() : null,
      trailing: PopupAnchor(
        targetBuilder: (open) {
          openMenu = open;
          return TextButton(
            onPressed: enabled ? open : null,
            style: ButtonStyle.from(
              foregroundColor: context.colorScheme.onSurfaceVariant,
              textStyle: context.listTitleStyle,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 168),
                    child: PopupValueText(currentLabel),
                  ),
                ),
                const GlyphIcon(Glyphs.picker),
              ],
            ),
          );
        },
        popupBuilder: (_) => PopupMenu(
          maxVisibleItems: 7,
          items: [
            for (final MapEntry(key: option, value: label) in options.entries)
              PopupMenuItem(
                label: label,
                checked: option == value,
                onPressed: () => onSelect(option),
              ),
          ],
        ),
      ),
    );
  }
}

class FeatureStatusCard extends StatelessWidget {
  const FeatureStatusCard({
    super.key,
    required this.message,
    this.hint,
    this.authFailure = false,
    this.loading = false,
    this.onRelogin,
    this.onRetry,
  });

  final String message;
  final String? hint;
  final bool authFailure;
  final bool loading;
  final VoidCallback? onRelogin;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final tone = authFailure ? colorScheme.warning : colorScheme.error;
    final glyph = authFailure ? AppGlyphs.warning : AppGlyphs.error;
    final hasActions =
        (authFailure && onRelogin != null) ||
        (!authFailure && onRetry != null) ||
        (authFailure && onRetry != null);

    return Semantics(
      liveRegion: true,
      child: Card(
        radius: AppCorner.lg,
        inert: true,
        padding: figureCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: GlyphIcon(glyph, size: 18, color: tone),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        message,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: tone),
                      ),
                      if (hint != null && hint!.trim().isNotEmpty)
                        Text(
                          hint!,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasActions)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (authFailure && onRelogin != null)
                    FilledButton(
                      onPressed: onRelogin,
                      child: Text(l10n.coreActionRelogin),
                    ),
                  if (onRetry != null)
                    if (authFailure)
                      TonalButton(
                        size: TonalButtonSize.section,
                        label: l10n.featureRetrySync,
                        onPressed: loading ? null : onRetry,
                      )
                    else
                      FilledButton(
                        onPressed: loading ? null : onRetry,
                        child: Text(l10n.featureRetrySync),
                      ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class FeatureDetailRow extends StatelessWidget {
  const FeatureDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.trailing,
    this.onPressed,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecorationListItem(
      title: Text(
        label,
        style: AppTextStyle.footnote
            .of(context)
            .copyWith(color: colorScheme.onSurfaceVariant),
      ),
      subtitle: Text(
        value,
        style: AppTextStyle.body
            .of(context)
            .copyWith(color: colorScheme.onSurface),
      ),
      trailing: trailing,
      onPressed: onPressed,
    );
  }
}

void listenSchoolAuthRecovery(WidgetRef ref, VoidCallback onRecovered) {
  ref.listen<(bool, String)?>(
    appStateProvider.select((s) {
      final a = s.value;
      return a == null ? null : (a.authenticated, a.account);
    }),
    (previous, next) {
      if (previous != null &&
          next != null &&
          !previous.$1 &&
          next.$1 &&
          previous.$2 == next.$2 &&
          next.$2.isNotEmpty) {
        onRecovered();
      }
    },
  );
}

String featureValueOrDash(AppLocalizations l10n, String value) =>
    value.trim().isEmpty ? l10n.featureFieldDash : value.trim();

class FeatureInfoCard extends StatelessWidget {
  const FeatureInfoCard({
    super.key,
    required this.title,
    this.badge,
    this.badgeColor,
    this.fields = const [],
    this.onPressed,
    this.footer,
  });

  final String title;
  final String? badge;
  final Color? badgeColor;
  final List<(String, String)> fields;
  final VoidCallback? onPressed;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hasBadge = badge != null && badge!.trim().isNotEmpty;
    return Card(
      radius: AppCorner.lg,
      inert: onPressed == null,
      padding: figureCardPadding,
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  title.trim().isEmpty ? l10n.featureFieldDash : title.trim(),
                  style: AppTextStyle.headline
                      .of(context)
                      .copyWith(color: colorScheme.onSurface),
                ),
              ),
              if (hasBadge)
                Text(
                  badge!.trim(),
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .toTabular
                      .copyWith(color: badgeColor ?? colorScheme.primary),
                ),
            ],
          ),
          for (final (label, value) in fields)
            Text(
              l10n.executionFieldPairTemplate(
                label,
                featureValueOrDash(l10n, value),
              ),
              style: AppTextStyle.footnote
                  .of(context)
                  .toTabular
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          if (footer != null) ...[const SizedBox(height: 4), footer!],
        ],
      ),
    );
  }
}

class FeatureErrorStatus extends StatelessWidget {
  const FeatureErrorStatus({
    super.key,
    required this.glyph,
    required this.label,
    required this.authFailure,
    required this.onRetry,
    required this.onRelogin,
  });

  final Glyph glyph;
  final String label;
  final bool authFailure;
  final VoidCallback onRetry;
  final VoidCallback onRelogin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return NullStatus(
      label: label,
      illustration: FeatureIllustration(glyph, isError: true),
      action: authFailure
          ? FilledButton(
              onPressed: onRelogin,
              child: Text(l10n.coreActionRelogin),
            )
          : FilledButton(
              onPressed: onRetry,
              child: Text(l10n.featureRetrySync),
            ),
    );
  }
}

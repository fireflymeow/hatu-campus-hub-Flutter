import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/views/features/features_view.dart';
import 'package:hatucampushub/views/profile_detail_view.dart';
import 'package:hatucampushub/views/settings/settings_view.dart';
import 'package:prism_ui/prism_ui.dart';

class ProfileView extends ConsumerStatefulWidget {
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  final _featureAnchor = GlobalKey();

  void _revealFeatures() {
    if (!mounted || !ref.read(profileFeatureRequestProvider)) return;
    final anchor = _featureAnchor.currentContext;
    final renderBox = anchor?.findRenderObject();
    if (anchor == null || renderBox is! RenderBox || !renderBox.hasSize) {
      return;
    }
    final destinationRoute = ModalRoute.of(anchor);
    if (destinationRoute != null && !destinationRoute.isCurrent) {
      Navigator.of(anchor).popUntil((route) => route == destinationRoute);
    }
    final position = Scrollable.of(anchor).position;
    final available = position.viewportDimension - renderBox.size.height;
    final alignment = available > 0
        ? (anchor.contentTopPadding / available).clamp(0.0, 1.0)
        : 0.0;
    unawaited(position.ensureVisible(renderBox, alignment: alignment));
    ref.read(profileFeatureRequestProvider.notifier).consume();
  }

  Future<void> _toggleLayout() async {
    try {
      await ref
          .read(appearancePreferenceProvider.notifier)
          .updateSettings(
            (settings) => settings.copyWith(
              featureLayoutMode:
                  settings.featureLayoutMode == FeatureLayoutMode.card
                  ? FeatureLayoutMode.list
                  : FeatureLayoutMode.card,
            ),
          );
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        context.l10n.profileLayoutSaveFailed,
        level: BannerLevel.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(profileFeatureRequestProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealFeatures());
    }
    final l10n = context.l10n;
    final profile =
        ref.watch(localProfileProvider).value ?? const LocalProfile();
    final hasFeatures = ref.watch(
      activeFeatureSectionsProvider.select((sections) => sections.isNotEmpty),
    );
    final isCardLayout =
        ref.watch(
          appearancePreferenceProvider.select(
            (state) => state.value?.featureLayoutMode ?? FeatureLayoutMode.list,
          ),
        ) ==
        FeatureLayoutMode.card;
    return PageScaffold(
      title: l10n.coreTabProfile,
      iconActions: [
        IconButtonData(
          glyph: AppGlyphs.settings,
          tooltip: l10n.settingsTitle,
          onPressed: () => unawaited(
            BaseNavigator.push<void>(context, const SettingsView()),
          ),
        ),
        if (hasFeatures)
          IconButtonData(
            glyph: isCardLayout ? AppGlyphs.appsList : HatuGlyphs.grid2x2,
            tooltip: isCardLayout
                ? l10n.featureLayoutListAction
                : l10n.featureLayoutCardAction,
            onPressed: () => unawaited(_toggleLayout()),
          ),
      ],
      body: Builder(
        builder: (context) => SingleChildScrollView(
          key: const PageStorageKey('profile-scroll'),
          padding: context.listInsets.page(
            top: context.contentTopPadding,
            bottom: 20 + context.bottomInset,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AccountInfoBanner(
                profile: profile,
                onPressed: () => unawaited(
                  BaseNavigator.push<void>(context, const ProfileDetailView()),
                ),
              ),
              const ListSectionGap(),
              FeaturesView(anchorKey: _featureAnchor),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountInfoBanner extends StatelessWidget {
  const _AccountInfoBanner({required this.profile, required this.onPressed});

  final LocalProfile profile;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Semantics(
      button: true,
      label: '${profile.nickname}，${context.l10n.profileEditIdentityHint}',
      child: PressSurface(
        fill: SurfaceLevel.card.colorOf(colorScheme),
        shape: AppShape.all(AppCorner.lg),
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            spacing: 14,
            children: [
              LocalProfileAvatar(profile: profile, size: 56),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      profile.nickname,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.title3.of(context, emphasized: true),
                    ),
                    Text(
                      context.l10n.profileEditIdentityHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              GlyphIcon(
                AppGlyphs.chevronForward,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

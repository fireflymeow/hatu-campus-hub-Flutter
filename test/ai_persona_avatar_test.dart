import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_persona_avatar_presets.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/views/ai/ai_persona_avatar.dart';
import 'package:prism_ui/prism_ui.dart';

Widget _wrap(Widget child) => PrismApp(
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    AppUiLocalizations.delegate,
  ],
  builder: (context, child) => ViewScope(
    size: MediaQuery.sizeOf(context),
    isMobile: true,
    child: child!,
  ),
  home: Center(child: child),
);

void main() {
  testWidgets('头像组件渲染全部预制角色，矢量角色使用 SVG，schedule 使用临时 Glyph', (tester) async {
    for (final preset in AiPersonaAvatars.presets) {
      await tester.pumpWidget(
        _wrap(
          AiPersonaAvatar(
            persona: AiPersona.defaultPersona.copyWith(
              avatar: preset.key,
              avatarColor: preset.defaultColor,
            ),
            size: 36,
          ),
        ),
      );
      await tester.pump();

      if (preset.svgAsset == null) {
        expect(find.byType(GlyphIcon), findsOneWidget, reason: preset.key);
      } else {
        expect(find.byType(SvgPicture), findsOneWidget, reason: preset.key);
        final bytes = await rootBundle.load(preset.svgAsset!);
        expect(bytes.lengthInBytes, greaterThan(0), reason: preset.key);
      }
      expect(tester.takeException(), isNull, reason: preset.key);
    }
  });

  testWidgets('未知 key 回落到 bot，相册图片头像走图片并忽略预制底色', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AiPersonaAvatar(
          persona: AiPersona.defaultPersona.copyWith(
            avatar: 'legacy-unknown',
            avatarColor: '#112233',
          ),
          size: 36,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(tester.takeException(), isNull);

    const imageBytes =
        'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
    await tester.pumpWidget(
      _wrap(
        AiPersonaAvatar(
          persona: AiPersona.defaultPersona.copyWith(
            avatar: 'data:image/jpeg;base64,$imageBytes',
            avatarColor: '#112233',
          ),
          size: 36,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

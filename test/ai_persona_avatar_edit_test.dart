import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/app/ui_localizations.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_persona_avatar_presets.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/views/ai/ai_persona_memory_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

const _owner = AiPersona(
  id: 'owner',
  name: '学习助手',
  tagline: '',
  greeting: '',
  systemPrompt: '# SOUL',
  avatar: 'book',
  avatarColor: '#D9C08A',
);

const _imageBytes = 'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
const _photoAvatar = 'data:image/jpeg;base64,$_imageBytes';

class _TestAssistant extends AiAssistantController {
  _TestAssistant({required this.personas, required this.selectedId});

  final List<AiPersona> personas;
  final String selectedId;

  @override
  Future<AiAssistantState> build() async => AiAssistantState(
    personas: personas,
    selectedPersonaId: selectedId,
    memories: const [],
    sessions: const [],
    currentSession: AiChatSession(
      id: 'current',
      title: '',
      personaId: AiPersona.defaultPersonaId,
      createdAt: 0,
      updatedAt: 0,
    ),
  );
}

Future<void> _openSheet(
  WidgetTester tester, {
  required List<AiPersona> personas,
  required String selectedId,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  const openKey = ValueKey('open_persona_memory_sheet');
  final l10n = lookupAppLocalizations(const Locale('zh'));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        aiAssistantControllerProvider.overrideWith(
          () => _TestAssistant(personas: personas, selectedId: selectedId),
        ),
      ],
      child: PrismApp(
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
        onGenerateRoute: (settings) => HomeRoute(
          settings: settings,
          builder: (context) => Center(
            child: TextButton(
              key: openKey,
              onPressed: () => unawaited(showAiPersonaMemorySheet(context)),
              child: Text(l10n.aiHubCapPersonaMemoryTitle),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(openKey));
  await tester.pumpAndSettle();
}

Future<void> _openPersonaForm(
  WidgetTester tester,
  AiPersona persona, {
  Size size = const Size(390, 844),
}) async {
  await _openSheet(
    tester,
    personas: [AiPersona.defaultPersona, persona],
    selectedId: AiPersona.defaultPersonaId,
    size: size,
  );
  await tester.tap(find.byKey(ValueKey('ai_persona_edit_${persona.id}')));
  await tester.pumpAndSettle();
}

/// 320dp 验收走「新建人设」入口：人格列表里只有内置人格一行。
///
/// 已知既有缺陷（不属于本事项、未在本轮修复）：320dp 下自定义人格行带两个尾部图标时，
/// 会超出 ListRow 尾部宽度上限 2px（HEAD 上同样存在，已单独复现），
/// 让这行参与 320dp 断言会掩盖本页真实布局错误，因此这里不经过该行。
Future<void> _openCreateForm(
  WidgetTester tester, {
  Size size = const Size(320, 800),
}) async {
  await _openSheet(
    tester,
    personas: [AiPersona.defaultPersona],
    selectedId: AiPersona.defaultPersonaId,
    size: size,
  );
  final l10n = lookupAppLocalizations(const Locale('zh'));
  await tester.tap(find.byTooltip(l10n.aiHubPersonaAddButton));
  await tester.pumpAndSettle();
}

bool _selected(WidgetTester tester, Key key) => tester
    .widget<PressSurface>(
      find.descendant(of: find.byKey(key), matching: find.byType(PressSurface)),
    )
    .selected;

Key _colorKey(String hex) => ValueKey('ai_persona_avatar_color_$hex');

const _prevKey = ValueKey('ai_persona_avatar_role_prev');
const _nextKey = ValueKey('ai_persona_avatar_role_next');
const _entryKey = ValueKey('ai_persona_avatar_entry');
const _roleNameKey = ValueKey('ai_persona_avatar_role_name');

String _roleName(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(_roleNameKey)).data!;

Future<void> _tapRole(WidgetTester tester, {required bool next}) async {
  await tester.tap(find.byKey(next ? _nextKey : _prevKey));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(NativeBridge.resetTestOverrides);

  testWidgets('左右切换角色：越板底色回落默认色，仍在新色板里的底色保留', (tester) async {
    await _openPersonaForm(tester, _owner);
    final l10n = lookupAppLocalizations(const Locale('zh'));

    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    expect(_selected(tester, _colorKey('#D9C08A')), isTrue);

    // book → sparkle：旧底色不在 sparkle 色板里，回落到默认 #8A9BC0。
    await _tapRole(tester, next: true);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarSparkle);
    expect(find.byKey(_colorKey('#D9C08A')), findsNothing);
    expect(_selected(tester, _colorKey('#8A9BC0')), isTrue);

    // sparkle → heart → schedule → due：一路回落默认色。
    for (var i = 0; i < 3; i++) {
      await _tapRole(tester, next: true);
    }
    expect(_roleName(tester), l10n.aiHubPersonaAvatarDue);
    expect(_selected(tester, _colorKey('#C58473')), isTrue);

    await tester.tap(find.byKey(_colorKey('#5F7F84')));
    await tester.pumpAndSettle();
    expect(_selected(tester, _colorKey('#5F7F84')), isTrue);

    // due → schedule 用的是临时借用色板，不含 #5F7F84，回落到默认色。
    await _tapRole(tester, next: false);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarSchedule);
    expect(_selected(tester, _colorKey('#AAC9E4')), isTrue);

    // book 与 bot 相邻且都含 #E8B4A2：跨角色切换时保留仍有效的底色。
    await _tapRole(tester, next: false);
    await _tapRole(tester, next: false);
    await _tapRole(tester, next: false);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    await tester.tap(find.byKey(_colorKey('#E8B4A2')));
    await tester.pumpAndSettle();
    expect(_selected(tester, _colorKey('#E8B4A2')), isTrue);

    // 环形切换：book 往前一格回到 bot，底色 #E8B4A2 仍在 bot 色板里。
    await _tapRole(tester, next: false);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBot);
    expect(_selected(tester, _colorKey('#E8B4A2')), isTrue);

    await _tapRole(tester, next: true);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    expect(_selected(tester, _colorKey('#E8B4A2')), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('相册图片头像隐藏底色行，切回预置角色后重新显示', (tester) async {
    final galleryOwner = _owner.copyWith(
      avatar: _photoAvatar,
      avatarColor: '#D9C08A',
    );
    await _openPersonaForm(tester, galleryOwner);
    final l10n = lookupAppLocalizations(const Locale('zh'));

    expect(_roleName(tester), l10n.aiHubPersonaAvatarPhoto);
    expect(find.text(l10n.aiHubPersonaAvatarColorLabel), findsNothing);
    expect(find.byKey(_colorKey('#ACC4A1')), findsNothing);

    await _tapRole(tester, next: true);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    expect(find.text(l10n.aiHubPersonaAvatarColorLabel), findsOneWidget);
    expect(_selected(tester, _colorKey('#D9C08A')), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('取消选图与不支持的剪贴板内容都保留当前头像，有效照片进入照片模式', (tester) async {
    NativeBridge.pickAssistantAvatarOverride = () async => null;
    NativeBridge.readClipboardAvatarOverride = () async => null;
    await _openPersonaForm(tester, _owner);
    final l10n = lookupAppLocalizations(const Locale('zh'));

    await tester.tap(find.byKey(_entryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubPersonaAvatarUploadPhoto));
    await tester.pumpAndSettle();
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    expect(find.text(l10n.aiHubPersonaAvatarColorLabel), findsOneWidget);

    await tester.tap(find.byKey(_entryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubPersonaAvatarPastePhoto));
    await tester.pumpAndSettle();
    expect(find.text(l10n.aiHubPersonaAvatarPasteEmpty), findsOneWidget);
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBook);
    expect(find.text(l10n.aiHubPersonaAvatarColorLabel), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    NativeBridge.readClipboardAvatarOverride = () async => _photoAvatar;
    await tester.tap(find.byKey(_entryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.aiHubPersonaAvatarPastePhoto));
    await tester.pumpAndSettle();
    expect(_roleName(tester), l10n.aiHubPersonaAvatarPhoto);
    expect(find.text(l10n.aiHubPersonaAvatarColorLabel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp 新建人设页零溢出，底色行横向可滚到首尾', (tester) async {
    await _openCreateForm(tester);
    final l10n = lookupAppLocalizations(const Locale('zh'));
    expect(_roleName(tester), l10n.aiHubPersonaAvatarBot);

    final preset = AiPersonaAvatars.presetOf('bot');
    final first = _colorKey(preset.colors.first.hex);
    final last = _colorKey(preset.colors.last.hex);

    expect(find.byKey(first), findsOneWidget);
    expect(find.byKey(last), findsOneWidget);
    expect(find.byKey(last).hitTestable(), findsNothing);

    await tester.drag(find.byKey(first), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(last).hitTestable(), findsOneWidget);
    expect(find.byKey(first).hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

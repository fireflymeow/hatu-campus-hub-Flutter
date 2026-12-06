import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_assistant_store.dart';
import 'package:hatucampushub/data/ai/ai_persona_avatar_presets.dart';
import 'package:hatucampushub/data/app/app_store.dart';
import 'package:hatucampushub/data/core/school_cache_database.dart';

Map<String, dynamic> _personaJson({
  String id = 'owner',
  String avatar = 'book',
  Object? avatarColor = '#D9C08A',
  bool includeAvatar = true,
  bool includeAvatarColor = true,
}) => {
  'id': id,
  'name': '学习助手',
  'tagline': '',
  'greeting': '',
  'systemPrompt': '# SOUL',
  'isBuiltIn': false,
  if (includeAvatar) 'avatar': avatar,
  if (includeAvatarColor) 'avatarColor': avatarColor,
  'soulHistory': const <String>[],
};

void main() {
  test('模型 JSON 往返保留合法角色底色并兼容缺省字段', () {
    const persona = AiPersona(
      id: 'owner',
      name: '学习助手',
      tagline: '',
      greeting: '',
      systemPrompt: '# SOUL',
      avatar: 'book',
      avatarColor: '#D9C08A',
    );
    final decoded = AiPersona.fromJson(persona.toJson());
    expect(decoded, persona);
    expect(decoded.hashCode, persona.hashCode);
    expect(decoded.avatarColor, '#D9C08A');

    final missing = AiPersona.fromJson(
      _personaJson(includeAvatar: false, includeAvatarColor: false),
    );
    expect(missing.avatar, AiPersonaAvatars.defaultKey);
    expect(missing.avatarColor, '#AAC9E4');
    expect(missing.toJson()['avatarColor'], '#AAC9E4');
    expect(AiPersona.fromJson(missing.toJson()), missing);
  });

  test('未知角色 key 按通用助手处理，非法或越板底色回落默认色', () {
    final unknown = AiPersona.fromJson(
      _personaJson(avatar: 'sparkles', avatarColor: '#D9C08A'),
    );
    expect(unknown.avatar, AiPersonaAvatars.defaultKey);
    expect(unknown.avatarColor, '#AAC9E4');

    for (final invalid in <Object?>[
      null,
      '',
      'blue',
      '#12345',
      '#GGGGGG',
      42,
    ]) {
      final decoded = AiPersona.fromJson(_personaJson(avatarColor: invalid));
      expect(decoded.avatarColor, '#ACC4A1', reason: '$invalid 应回落默认色');
    }

    final outsidePalette = AiPersona.fromJson(
      _personaJson(avatarColor: '#112233'),
    );
    expect(outsidePalette.avatarColor, '#ACC4A1');

    final lowercase = AiPersona.fromJson(_personaJson(avatarColor: '#d9c08a'));
    expect(lowercase.avatarColor, '#D9C08A');
  });

  test('相册图片头像保留合法色值但标记为图片头像，渲染层忽略底色', () {
    const jpeg =
        'data:image/jpeg;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
    final decoded = AiPersona.fromJson(
      _personaJson(avatar: jpeg, avatarColor: '#d9c08a'),
    );
    expect(decoded.usesPickedImageAvatar, isTrue);
    expect(decoded.avatarColor, '#D9C08A');
    expect(decoded.toJson()['avatar'], jpeg);

    final invalidColor = AiPersona.fromJson(
      _personaJson(avatar: jpeg, avatarColor: 'not-a-color'),
    );
    expect(invalidColor.avatarColor, isNull);
  });

  test('旧备份缺少底色字段可读取，新备份导出携带角色底色', () async {
    final database = SchoolCacheDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final appStore = AppStore(database);
    final assistant = AiAssistantStore(appStore);

    final oldPersona = _personaJson(includeAvatarColor: false);
    await appStore.writeDevicePreference(
      'ai-assistant-backups',
      jsonEncode({
        'enabled': false,
        'intervalDays': 7,
        'lastAutomaticAt': null,
        'snapshots': [
          {
            'id': 'old-backup',
            'createdAt': 1,
            'automatic': false,
            'personas': [oldPersona],
            'memories': const <Object>[],
          },
        ],
      }),
    );

    final oldBackup = (await assistant.readBackups()).single;
    expect(oldBackup.personas.single.avatar, 'book');
    expect(oldBackup.personas.single.avatarColor, '#ACC4A1');

    const colored = AiPersona(
      id: 'colored',
      name: '学习助手',
      tagline: '',
      greeting: '',
      systemPrompt: '# SOUL',
      avatar: 'book',
      avatarColor: '#D9C08A',
    );
    await assistant.writeCustomPersonas([colored]);
    await assistant.createBackup(DateTime.utc(2026, 12, 1));

    final raw = await appStore.readDevicePreference('ai-assistant-backups');
    final snapshots =
        (jsonDecode(raw!) as Map<String, dynamic>)['snapshots']!
            as List<dynamic>;
    final exported = snapshots.first as Map<String, dynamic>;
    final personas = exported['personas']! as List<dynamic>;
    final coloredJson = personas.cast<Map<String, dynamic>>().singleWhere(
      (persona) => persona['id'] == 'colored',
    );
    expect(coloredJson['avatarColor'], '#D9C08A');
  });

  test('定稿素材与色板已接入集中表，占位角色仍用 Glyph 回退', () {
    expect(
      [for (final preset in AiPersonaAvatars.presets) preset.key],
      ['bot', 'book', 'sparkle', 'heart', 'schedule', 'due', 'campus'],
    );

    final bot = AiPersonaAvatars.presetOf('bot');
    expect(bot.svgAsset, 'assets/ai/personas/bot-1.svg');
    expect(bot.defaultColor, '#AAC9E4');
    expect(
      [for (final color in bot.colors) color.hex],
      [
        '#AAC9E4',
        '#E8B4A2',
        '#9DBFA6',
        '#D8B25A',
        '#7FB6D9',
        '#B49BC8',
        '#D99A78',
        '#7C8FA8',
        '#6E9088',
        '#8C7FA0',
      ],
    );

    final book = AiPersonaAvatars.presetOf('book');
    expect(book.svgAsset, 'assets/ai/personas/book-1.svg');
    expect(book.defaultColor, '#ACC4A1');

    final sparkle = AiPersonaAvatars.presetOf('sparkle');
    expect(sparkle.svgAsset, 'assets/ai/personas/sparkle-2.svg');
    expect(sparkle.defaultColor, '#8A9BC0');

    expect(AiPersonaAvatars.presetOf('schedule').svgAsset, isNull);

    for (final preset in AiPersonaAvatars.presets) {
      expect(preset.colors, hasLength(10), reason: preset.key);
      expect(
        {for (final color in preset.colors) color.hex},
        hasLength(10),
        reason: preset.key,
      );
      expect(
        {for (final color in preset.colors) color.nameKey},
        hasLength(10),
        reason: preset.key,
      );
    }
  });
}

import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../app/app_providers.dart';
import '../app/app_store.dart';

class LocalProfile {
  const LocalProfile({String? nickname, this.avatarPath})
    : // 保持对外形参名 nickname 且字段保持私有，故不复用初始化形参。
      // ignore: prefer_initializing_formals
      _nickname = nickname;

  static String get defaultNickname =>
      lookupAppLocalizations(const Locale('zh')).profileDefaultNickname;

  final String? _nickname;

  String get nickname => _nickname ?? defaultNickname;
  final String? avatarPath;

  bool get hasCustomAvatar =>
      avatarPath != null && avatarPath!.trim().isNotEmpty;

  LocalProfile copyWith({
    String? nickname,
    String? avatarPath,
    bool clearAvatar = false,
  }) {
    final normalizedName = nickname == null
        ? this.nickname
        : (nickname.trim().isEmpty ? defaultNickname : nickname.trim());
    final normalizedAvatar = clearAvatar
        ? null
        : (avatarPath ?? this.avatarPath);
    return LocalProfile(
      nickname: normalizedName,
      avatarPath: normalizedAvatar == null || normalizedAvatar.trim().isEmpty
          ? null
          : normalizedAvatar.trim(),
    );
  }

  static LocalProfile fromStored(String? stored) {
    const defaults = LocalProfile();
    if (stored == null || stored.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map<String, dynamic>) return defaults;
      final rawNickname = decoded['nickname'];
      final nickname = rawNickname is String && rawNickname.trim().isNotEmpty
          ? rawNickname.trim()
          : defaultNickname;
      final rawAvatar = decoded['avatarPath'];
      final avatarPath = rawAvatar is String && rawAvatar.trim().isNotEmpty
          ? rawAvatar.trim()
          : null;
      return LocalProfile(nickname: nickname, avatarPath: avatarPath);
    } on FormatException {
      return defaults;
    }
  }

  String toStored() => jsonEncode({
    'nickname': nickname,
    if (hasCustomAvatar) 'avatarPath': avatarPath,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LocalProfile &&
          nickname == other.nickname &&
          avatarPath == other.avatarPath;

  @override
  int get hashCode => Object.hash(nickname, avatarPath);
}

class LocalProfileStore {
  const LocalProfileStore(this._store);

  static const preferenceKey = 'local-profile';

  final AppStore _store;

  Future<LocalProfile> read() async =>
      LocalProfile.fromStored(await _store.readDevicePreference(preferenceKey));

  Future<void> write(LocalProfile profile) =>
      _store.writeDevicePreference(preferenceKey, profile.toStored());
}

final localProfileProvider =
    AsyncNotifierProvider<LocalProfileNotifier, LocalProfile>(
      LocalProfileNotifier.new,
      retry: (_, _) => null,
    );

class LocalProfileNotifier extends AsyncNotifier<LocalProfile> {
  Future<void> _pendingWrite = Future.value();

  @override
  Future<LocalProfile> build() async {
    final store = await ref.watch(appStoreProvider.future);
    return LocalProfileStore(store).read();
  }

  Future<void> updateProfile(LocalProfile Function(LocalProfile) update) {
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      final current = await future;
      if (!ref.mounted) return;
      final next = update(current);
      if (next == current) return;
      final store = await ref.read(appStoreProvider.future);
      await LocalProfileStore(store).write(next);
      if (ref.mounted) state = AsyncData(next);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<void> updateNickname(String nickname) =>
      updateProfile((current) => current.copyWith(nickname: nickname));

  Future<void> updateAvatarPath(String? path) => updateProfile(
    (current) => path == null || path.trim().isEmpty
        ? current.copyWith(clearAvatar: true)
        : current.copyWith(avatarPath: path),
  );
}

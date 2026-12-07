import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/about/github_api.dart';

const githubSponsorsRepoPath = 'docs/meta/sponsors.json';
const appSponsorsAssetPath = 'assets/about/sponsors.json';

@immutable
class AppSponsor {
  const AppSponsor({
    required this.name,
    this.tier = '',
    this.note = '',
    this.date = '',
  });

  final String name;
  final String tier;
  final String note;
  final String date;

  static AppSponsor parse(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Sponsor entry must be an object');
    }
    final name = raw['name']?.toString().trim() ?? '';
    if (name.isEmpty) {
      throw const FormatException('Sponsor entry is missing name');
    }
    return AppSponsor(
      name: name,
      tier: raw['tier']?.toString().trim() ?? '',
      note: raw['note']?.toString().trim() ?? '',
      date: raw['date']?.toString().trim() ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSponsor &&
          name == other.name &&
          tier == other.tier &&
          note == other.note &&
          date == other.date;

  @override
  int get hashCode => Object.hash(name, tier, note, date);
}

@immutable
class AppSponsorsSnapshot {
  const AppSponsorsSnapshot({required this.updatedAt, required this.sponsors});

  final String updatedAt;
  final List<AppSponsor> sponsors;

  static AppSponsorsSnapshot parse(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Sponsors document must be an object');
    }
    final updatedAt = raw['updatedAt']?.toString().trim() ?? '';
    final sponsorsRaw = raw['sponsors'];
    if (updatedAt.isEmpty || sponsorsRaw is! List) {
      throw const FormatException('Sponsors document is missing fields');
    }
    return AppSponsorsSnapshot(
      updatedAt: updatedAt,
      sponsors: List<AppSponsor>.unmodifiable([
        for (final item in sponsorsRaw) AppSponsor.parse(item),
      ]),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSponsorsSnapshot &&
          updatedAt == other.updatedAt &&
          listEquals(sponsors, other.sponsors);

  @override
  int get hashCode => Object.hash(updatedAt, Object.hashAll(sponsors));
}

typedef AppSponsorsAssetReader = Future<String> Function(String path);

Future<String> _readBundledAsset(String path) => rootBundle.loadString(path);

/// 优先读取仓库 `main` 分支的捐赠者名单；所有 CDN / 反代不可用或
/// 远端内容不是合法 Schema 时，回退到随包内置的离线兜底文件。
Future<AppSponsorsSnapshot> fetchGithubSponsors({
  Dio? dio,
  AppSponsorsAssetReader? assetReader,
}) async {
  try {
    final remote = await fetchRepoJson(githubSponsorsRepoPath, dio: dio);
    return AppSponsorsSnapshot.parse(remote.payload);
  } on Object {
    final reader = assetReader ?? _readBundledAsset;
    final text = await reader(appSponsorsAssetPath);
    return AppSponsorsSnapshot.parse(jsonDecode(text));
  }
}

typedef GithubSponsorsFetcher = Future<AppSponsorsSnapshot> Function();

/// 可在 Widget 测试中覆写，避免默认测试环境触发真实联网。
final githubSponsorsFetcherProvider = Provider<GithubSponsorsFetcher>(
  (ref) => fetchGithubSponsors,
);

final githubSponsorsProvider = FutureProvider.autoDispose<AppSponsorsSnapshot>((
  ref,
) async {
  final fetcher = ref.watch(githubSponsorsFetcherProvider);
  return fetcher();
}, retry: (_, _) => null);

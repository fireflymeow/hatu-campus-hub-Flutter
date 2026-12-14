import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/library/library_autofill.dart';
import 'package:hatucampushub/data/library/library_databases.dart';
import 'package:hatucampushub/data/library/library_web_policy.dart';
import 'package:hatucampushub/l10n/generated/app_localizations_zh.dart';

void main() {
  final entries = libraryDatabases(AppLocalizationsZh());
  test('entriesAreUniqueAndEveryPageIsHttps', () {
    expect(entries.length, 11);
    expect(entries.map((e) => e.id).toSet().length, 11);
    expect(entries.map((e) => e.name).toSet().length, 11);
    for (final uri
        in entries.map((e) => e.url).whereType<String>().map(Uri.parse)) {
      expect(uri.scheme, 'https');
      expect(uri.host, isNotEmpty);
    }
  });
  test('onlyTheCnkiMobileGuideHasNoUrl', () {
    expect(entries.where((e) => e.url == null).map((e) => e.id), [
      'cnki_express',
    ]);
    expect(entries.singleWhere((e) => e.id == 'cnki').url, isNotNull);
  });
  test('harbornPlatformsCarryTheInstitutionalAccount', () {
    for (final (id, host) in [
      ('hbn_agriculture', 'ag'),
      ('hbn_finance', 'gf'),
    ]) {
      expect(
        entries.singleWhere((e) => e.id == id).url,
        'https://$host.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
      );
    }
  });
  test('subframes cancel every url outside the library origin', () {
    final pattern = RegExp(librarySubFrameCancelPattern);
    for (final allowed in [
      'https://$libraryHost',
      'https://$libraryHost/',
      'https://$libraryHost/frame.html',
      'https://$libraryHost:443/frame.html',
      'https://$libraryHost/?a=b',
      'https://$libraryHost#/login',
    ]) {
      expect(pattern.hasMatch(allowed), isFalse, reason: allowed);
    }
    for (final cancelled in [
      'http://$libraryHost/frame.html',
      'https://$libraryHost.evil.test/frame.html',
      'https://evil@$libraryHost/frame.html',
      'https://$libraryHost:444/frame.html',
      'https://example.org/frame.html',
      'file:///etc/hosts',
      'content://media/external/images/1',
      'about:blank',
      'data:text/html,<p>frame</p>',
    ]) {
      expect(pattern.hasMatch(cancelled), isTrue, reason: cancelled);
    }
  });

  test('navigation confines personal pages and hands off only main frames', () {
    expect(
      libraryNavigation(libraryHome, mainFrame: true, database: false),
      LibraryNavigation.load,
    );
    expect(
      libraryNavigation(
        'https://external.test',
        mainFrame: true,
        database: false,
      ),
      LibraryNavigation.openExternally,
    );
    expect(
      libraryNavigation(
        'https://external.test',
        mainFrame: false,
        database: false,
      ),
      LibraryNavigation.block,
    );
    expect(
      libraryNavigation(
        'http://external.test',
        mainFrame: true,
        database: true,
      ),
      LibraryNavigation.openExternally,
    );
    expect(
      libraryNavigation('file:///tmp/page', mainFrame: true, database: true),
      LibraryNavigation.block,
    );
  });
  const login = 'https://mfindhatu.libsp.cn/#/login';
  test('permitsOnlyTheExactSecureLibraryLoginRoute', () {
    expect(trustedLibraryPage(libraryHome), isTrue);
    for (final url in [login, 'https://mfindhatu.libsp.cn:443#/login']) {
      expect(
        canFillLibraryPage(url, mainFrame: true, pageLoaded: true),
        isTrue,
      );
    }
    for (final url in [
      null,
      libraryHome,
      'http://$libraryHost/#/login',
      'https://$libraryHost.evil.test/#/login',
      'https://evil@$libraryHost/#/login',
      'https://@$libraryHost/#/login',
      'https://$libraryHost:444/#/login',
      '${login}Other',
      'https://$libraryHost/elsewhere#/login',
      'https://$libraryHost/?a=b#/login',
    ]) {
      expect(
        canFillLibraryPage(url, mainFrame: true, pageLoaded: true),
        isFalse,
        reason: url,
      );
    }
  });
  test('subframes and failed or loading pages never receive a script', () {
    for (final (main, loaded) in [(false, true), (true, false)]) {
      expect(
        libraryAutofillScript(
          url: login,
          mainFrame: main,
          pageLoaded: loaded,
          account: 'a',
          password: 'p',
        ),
        isNull,
      );
    }
  });
  test('quotesBothInputsAndNeverSubmitsOrInstallsABridge', () {
    const user = 'a"b', secret = 'p\\x\n';
    final script = libraryAutofillScript(
      url: login,
      mainFrame: true,
      pageLoaded: true,
      account: user,
      password: secret,
    )!;
    for (final part in [
      jsonEncode(user),
      jsonEncode(secret),
      "location.hash!=='#/login'",
      "new Event('input'",
      "new Event('change'",
      'window.top!==window.self',
    ]) {
      expect(script, contains(part));
    }
    for (final part in ['.submit(', '.click(', 'addJavascriptInterface']) {
      expect(script, isNot(contains(part)));
    }
  });

  test('外部数据库域名派生、白名单隔离与子框架拦截', () {
    expect(
      databaseAllowedHostSuffixesForUrl(
        'https://ag.harborn.cn/login?loginName=u&loginPwd=p',
      ),
      {'harborn.cn'},
    );
    expect(
      databaseAllowedHostSuffixesForUrl('https://sub.lib.hatu.edu.cn/path'),
      {'hatu.edu.cn'},
    );
    expect(
      databaseAllowedHostSuffixesForUrl('https://user@ag.harborn.cn/login'),
      isEmpty,
    );
    expect(
      databaseAllowedHostSuffixesForUrl('https://ag.harborn.cn/\r\n'),
      isEmpty,
    );

    final suffixes = databaseAllowedHostSuffixesForUrl(
      'https://ag.harborn.cn/login',
    );
    expect(
      libraryNavigation(
        'https://ag.harborn.cn/search',
        mainFrame: true,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.load,
    );
    expect(
      libraryNavigation(
        'https://sso.harborn.cn/auth',
        mainFrame: false,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.load,
    );
    expect(
      libraryNavigation(
        'https://other.example.com/page',
        mainFrame: true,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.openExternally,
    );
    expect(
      libraryNavigation(
        'https://other.example.com/frame',
        mainFrame: false,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.block,
    );
    expect(
      libraryNavigation(
        'https://ag.harborn.cn.evil.com/frame',
        mainFrame: false,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.block,
    );
    expect(
      libraryNavigation(
        'http://ag.harborn.cn/frame',
        mainFrame: false,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.block,
    );
    expect(
      libraryNavigation(
        'https://user:pass@ag.harborn.cn/home',
        mainFrame: true,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.block,
    );
    expect(
      libraryNavigation(
        'javascript:alert(1)',
        mainFrame: true,
        database: true,
        allowedDatabaseHostSuffixes: suffixes,
      ),
      LibraryNavigation.block,
    );
  });

  test('外跳数据库链接自动剥离 loginName 与 loginPwd 敏感参数', () {
    expect(
      sanitizeDatabaseExternalUrl(
        'https://ag.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
      ),
      'https://ag.harborn.cn/login',
    );
    expect(
      sanitizeDatabaseExternalUrl(
        'https://ag.harborn.cn/login?loginName=u&tab=1&loginPwd=p#top',
      ),
      'https://ag.harborn.cn/login?tab=1#top',
    );
    expect(
      sanitizeDatabaseExternalUrl('https://www.cnki.net/search?kw=flutter'),
      'https://www.cnki.net/search?kw=flutter',
    );
    expect(
      sanitizeDatabaseExternalUrl('https://user@ag.harborn.cn/login'),
      isNull,
    );
  });
}

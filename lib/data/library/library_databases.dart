import '../../l10n/generated/app_localizations.dart';
import 'library_web_policy.dart';

class LibraryDatabase {
  const LibraryDatabase(
    this.id,
    this.name,
    this.description,
    this.url, {
    this.allowedHostSuffixes = const {},
  });

  final String id, name, description;
  final String? url;
  final Set<String> allowedHostSuffixes;

  /// 该数据库在 WebView 内允许加载的可信域名后缀集合（由初始 URL 主域与显式配置合并）。
  Set<String> get effectiveAllowedHostSuffixes => Set<String>.unmodifiable({
    ...databaseAllowedHostSuffixesForUrl(url),
    ...allowedHostSuffixes,
  });
}

List<LibraryDatabase> libraryDatabases(AppLocalizations strings) => [
  LibraryDatabase(
    'hbn_agriculture',
    strings.libraryHbnAgricultureName,
    strings.libraryHbnAgricultureDescription,
    'https://ag.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
  ),
  LibraryDatabase(
    'hbn_finance',
    strings.libraryHbnFinanceName,
    strings.libraryHbnFinanceDescription,
    'https://gf.harborn.cn/login?loginName=hnyyjsxy&loginPwd=hnyyjsxy',
  ),
  LibraryDatabase(
    'cnki',
    strings.libraryCnkiName,
    strings.libraryCnkiDescription,
    'https://www.cnki.net',
    allowedHostSuffixes: const {'cnki.net', 'cnki.com.cn'},
  ),
  LibraryDatabase(
    'rdfybk',
    strings.libraryRdfybkName,
    strings.libraryRdfybkDescription,
    'https://www.rdfybk.com',
  ),
  LibraryDatabase(
    'yjsexam',
    strings.libraryYjsexamName,
    strings.libraryYjsexamDescription,
    'https://www.yjsexam.com',
  ),
  LibraryDatabase(
    'qdexam',
    strings.libraryQdexamName,
    strings.libraryQdexamDescription,
    'https://www.qdexam.com',
  ),
  LibraryDatabase(
    'sslibrary',
    strings.librarySslibraryName,
    strings.librarySslibraryDescription,
    'https://www.sslibrary.com/',
  ),
  LibraryDatabase(
    'kechengsizheng',
    strings.libraryKechengsizhengName,
    strings.libraryKechengsizhengDescription,
    'https://www.kechengsizheng.cn',
  ),
  LibraryDatabase(
    'newacademic',
    strings.libraryNewacademicName,
    strings.libraryNewacademicDescription,
    'https://scholar.newacademic.net',
  ),
  LibraryDatabase(
    'hnadl',
    strings.libraryHnadlName,
    strings.libraryHnadlDescription,
    'https://www.hnadl.cn/index.htm',
  ),
  LibraryDatabase(
    'cnki_express',
    strings.libraryCnkiExpressName,
    strings.libraryCnkiExpressDescription,
    null,
  ),
];

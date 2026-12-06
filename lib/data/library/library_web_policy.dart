const libraryHost = 'mfindhatu.libsp.cn';
const libraryHome = 'https://$libraryHost/#/Home';

// 先匹配原始 authority，避免 URI 规范化抹去空 userinfo 或路径中的点段。
final _trusted = RegExp(r'^https://mfindhatu\.libsp\.cn(?::443)?(?:[/?#]|$)');
final _login = RegExp(r'^https://mfindhatu\.libsp\.cn(?::443)?/?#/login$');

bool trustedLibraryPage(String? url) =>
    url != null && _trusted.hasMatch(url) && Uri.tryParse(url) != null;

/// 个人图书馆只放行本馆源的子框架。Android 侧以 `Matcher.matches()` 全串匹配该正则，
/// 命中即取消该子框架加载，因此写成否定前瞻的整串匹配。
const librarySubFrameCancelPattern =
    r'^(?!https://mfindhatu\.libsp\.cn(?::443)?(?:[/?#]|$)).*$';

bool canFillLibraryPage(
  String? url, {
  required bool mainFrame,
  required bool pageLoaded,
}) => mainFrame && pageLoaded && url != null && _login.hasMatch(url);

enum LibraryNavigation { load, openExternally, block }

LibraryNavigation libraryNavigation(
  String url, {
  required bool mainFrame,
  required bool database,
}) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return LibraryNavigation.block;
  if (uri.scheme == 'https' && uri.host.isNotEmpty) {
    if (database || trustedLibraryPage(url)) return LibraryNavigation.load;
    return mainFrame
        ? LibraryNavigation.openExternally
        : LibraryNavigation.block;
  }
  if (mainFrame && database && uri.scheme == 'http' && uri.host.isNotEmpty) {
    return LibraryNavigation.openExternally;
  }
  return LibraryNavigation.block;
}

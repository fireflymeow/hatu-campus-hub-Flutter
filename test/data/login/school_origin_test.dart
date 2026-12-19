import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';

void main() {
  test('HTTPS 前缀与授权段边界保持原语义', () {
    for (final url in [
      'hTtPs://hatu.edu.cn/path@name',
      'https://hatu.edu.cn?name=@value',
      'https://hatu.edu.cn#@fragment',
      'https://hatu.edu.cn:65535/',
      ' https://hatu.edu.cn/课程 ',
    ]) {
      expect(httpsWebLoginUrl(url), Uri.parse(url.trim()));
    }
    expect(
      httpsWebLoginUrl(r'https://hatu.edu.cn\a?b=\c#d\e'),
      Uri.parse(r'https://hatu.edu.cn/a?b=\c#d\e'),
    );
    for (final url in [
      'https:/',
      'httpS://@hatu.edu.cn',
      'https://u@hatu.edu.cn?a=@',
    ]) {
      expect(httpsWebLoginUrl(url), isNull);
    }
  });

  test('schoolHostsAreAllowed', () {
    expect(isSchoolUrl(webLoginDefaultUrl), isTrue);
    expect(isSchoolUrl('https://HATU.EDU.CN:443/login'), isTrue);
    expect(isSchoolUrl('https://sso.hatu.edu.cn/a?b=c'), isTrue);
    expect(isSchoolUrl('https://mjwxt.hatu.edu.cn#top'), isTrue);
  });

  test('otherHostsAreBlocked', () {
    expect(isSchoolUrl('http://mjwxt.hatu.edu.cn/sjd/'), isFalse);
    expect(isSchoolUrl('https://example.com/'), isFalse);
    expect(isSchoolUrl('https://hatu.edu.cn.evil.com/'), isFalse);
    expect(isSchoolUrl('https://nothatu.edu.cn/'), isFalse);
    expect(isSchoolUrl('https://hatu.edu.cn@evil.com/'), isFalse);
    expect(isSchoolUrl('https://evil.com/?next=https://hatu.edu.cn'), isFalse);
    expect(isSchoolUrl('https://evil.com#@hatu.edu.cn'), isFalse);
    expect(isSchoolUrl(null), isFalse);
  });

  test('backslashIsTreatedAsPathSeparator', () {
    expect(isSchoolUrl(r'https://evil.com\@hatu.edu.cn/'), isFalse);
    expect(isSchoolUrl(r'https://hatu.edu.cn\@evil.com/'), isTrue);
  });

  test('外站 HTTPS 可打开，只有学校主框架可以扫描', () {
    expect(
      normalizeWebLoginAddress(' example.com:443/path '),
      Uri.https('example.com', '/path'),
    );
    expect(
      normalizeWebLoginAddress('HTTPS://example.com')?.host,
      'example.com',
    );
    for (final url in [
      'http://example.com',
      'file:///tmp',
      'content://local',
      'javascript:1',
      '',
    ]) {
      expect(normalizeWebLoginAddress(url), isNull);
    }
    expect(isSchoolUrl(webLoginDefaultUrl, isMainFrame: false), isFalse);
    expect(isSchoolUrl('https://hatu.edu.cn:not-a-port/'), isFalse);
    expect(isSchoolUrl('https://hatu.edu.cn:65536/'), isFalse);
    expect(isSchoolUrl('https://hatu.edu.cn:999999999999999999999/'), isFalse);
  });

  test('httpsWebLoginUrl 与 isOpenableWebUrl 拒绝 userInfo 与控制字符', () {
    for (final bad in [
      'https://user:pass@mjwxt.hatu.edu.cn/sjd/',
      'https://user@mjwxt.hatu.edu.cn/sjd/',
      'https://@mjwxt.hatu.edu.cn/sjd/',
      'https://mjwxt.hatu.edu.cn/sjd/\r\n',
      'https://mjwxt.hatu.edu.cn/\x00sjd/',
      'https://mjwxt.hatu.edu.cn/sjd/\x1f',
      'https://mjwxt.hatu.edu.cn/sjd/\x7f',
      '\nhttps://mjwxt.hatu.edu.cn/sjd/',
    ]) {
      expect(httpsWebLoginUrl(bad), isNull, reason: bad);
      expect(isOpenableWebUrl(bad), isFalse, reason: bad);
    }
    expect(isOpenableWebUrl('http://user:pass@example.com/path'), isFalse);
    expect(isOpenableWebUrl('https://mjwxt.hatu.edu.cn/sjd/'), isTrue);
    expect(isOpenableWebUrl('http://example.com/page'), isTrue);
  });
}

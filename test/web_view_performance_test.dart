import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/views/login/ai_schedule_import_web_view.dart';

bool _previous(String url) {
  final scheme = Uri.tryParse(url.trim())?.scheme.toLowerCase() ?? '';
  return scheme == 'http' || scheme == 'file' || scheme == 'content';
}

bool _current(String url) => shouldBlockAiScheduleSubresourceRequest(
  url: url,
  allowedHosts: const ['campus.example'],
  extracting: false,
);

void main() {
  test('普通浏览的子资源拦截与原解析逻辑等价', () {
    for (final scheme in [
      'https',
      'HTTPS',
      'http',
      'HtTp',
      'file',
      'CONTENT',
      'data',
      'blob',
      '',
    ]) {
      for (final rest in [
        '',
        '//campus.example/',
        '//[broken',
        r'//host\user@other/',
        '//user:pass@host:bad/a?b#c',
        '//host/课程 %zz',
        '//host/\u0000',
        'invalid:data',
      ]) {
        final url = ' $scheme:$rest ';
        expect(_current(url), _previous(url), reason: url);
      }
    }
  });

  test('模拟课表页面常见资源组合，交替测量九轮拦截耗时', () {
    final resources = [
      for (var i = 0; i < 100; i++) ...[
        'https://campus.example/assets/js/chunk-$i.js?v=202612',
        'https://campus.example/course/week?week=$i&term=2026',
        'https://static.example/fonts/font-$i.woff2',
        'https://static.example/styles/page-$i.css',
        'https://static.example/img/icon-$i.svg',
        'https://campus.example/img/课程-$i.png',
        'https://campus.example/api/detail?id=$i&locale=zh_CN',
        'https://campus.example/assets/images/banner-$i.webp',
        'https://campus.example/img/$i.jpg?size=small',
        'http://legacy.example/img/$i.jpg',
      ],
    ];
    final oldTimes = <int>[];
    final newTimes = <int>[];
    void measure(bool Function(String) check, List<int> times) {
      final timer = Stopwatch()..start();
      var blocked = 0;
      for (final url in resources) {
        if (check(url)) blocked++;
      }
      times.add(timer.elapsedMicroseconds);
      expect(blocked, 100);
    }

    for (var i = 0; i < 12; i++) {
      if (i.isEven) measure(_previous, oldTimes);
      measure(_current, newTimes);
      if (i.isOdd) measure(_previous, oldTimes);
    }
    final before = oldTimes.skip(3).toList()..sort();
    final after = newTimes.skip(3).toList()..sort();
    debugPrint('普通浏览 1000 条混合资源中位数 µs 旧 ${before[4]} 新 ${after[4]}');
  });
}

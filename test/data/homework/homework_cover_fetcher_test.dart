import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/homework/homework_cover_fetcher.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';

import 'homework_fakes.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('封面抓取跟随安全重定向并携带平台 Referer，不带 Cookie', () async {
    final fixture = FixtureAdapter((request) {
      if (request.uri.path == '/star3/cover.jpg') {
        return ResponseBody.fromBytes(
          const [],
          301,
          headers: {
            'location': ['/star4/cover.jpg'],
          },
        );
      }
      return ResponseBody.fromBytes(_png, 200);
    });
    final fetcher = HomeworkCoverFetcher(
      transport: HomeworkTransport(
        fixture.client(),
        const Duration(seconds: 2),
      ),
      referer: Uri.https('mooc1-1.chaoxing.com', '/'),
    );

    final image = await fetcher.cover(
      'https://p.ananas.chaoxing.com/star3/cover.jpg',
      CancelToken(),
      targetWidth: 16,
    );

    expect(image, isNotNull);
    image?.dispose();
    expect(fixture.requests, hasLength(2));
    for (final request in fixture.requests) {
      expect(request.headers['Referer'], 'https://mooc1-1.chaoxing.com/');
      expect(request.headers.containsKey('Cookie'), isFalse);
    }
    expect(fixture.requests.last.uri.path, '/star4/cover.jpg');
  });

  test('封面抓取拒绝不安全或跳不停的重定向并降级为空', () async {
    final fixture = FixtureAdapter((request) {
      if (request.uri.path == '/loop') {
        return ResponseBody.fromBytes(
          const [],
          302,
          headers: {
            'location': ['/loop'],
          },
        );
      }
      return ResponseBody.fromBytes(const [], 200);
    });
    final fetcher = HomeworkCoverFetcher(
      transport: HomeworkTransport(
        fixture.client(),
        const Duration(seconds: 2),
      ),
      referer: Uri.https('stu.ityxb.com', '/'),
    );

    expect(
      await fetcher.cover('https://covers.invalid/loop', CancelToken()),
      isNull,
    );
    expect(fixture.requests, hasLength(6));
  });

  test('封面解码拒绝空字节、坏数据与零目标尺寸', () async {
    final bytes = Uint8List.fromList(_png);
    expect(await decodeHomeworkCoverImage(Uint8List(0)), isNull);
    expect(
      await decodeHomeworkCoverImage(Uint8List.fromList([1, 2, 3, 4])),
      isNull,
    );
    expect(await decodeHomeworkCoverImage(bytes, targetWidth: 0), isNull);
    expect(await decodeHomeworkCoverImage(bytes, targetWidth: -1), isNull);
    expect(await decodeHomeworkCoverImage(bytes, targetHeight: 0), isNull);

    final image = await decodeHomeworkCoverImage(bytes, targetWidth: 1);
    expect(image?.width, 1);
    image?.dispose();
  });

  test('零目标宽度不会发起网络请求', () async {
    final fixture = FixtureAdapter((_) => ResponseBody.fromBytes(_png, 200));
    final fetcher = HomeworkCoverFetcher(
      transport: HomeworkTransport(
        fixture.client(),
        const Duration(seconds: 2),
      ),
      referer: Uri.https('stu.ityxb.com', '/'),
    );

    expect(
      await fetcher.cover(
        'https://covers.invalid/cover.jpg',
        CancelToken(),
        targetWidth: 0,
      ),
      isNull,
    );
    expect(fixture.requests, isEmpty);
  });
}

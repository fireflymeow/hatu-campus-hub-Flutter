import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/library/library_assets.dart';
import 'package:hatucampushub/data/library/library_browser_store.dart';
import 'package:hatucampushub/data/library/library_qr_export.dart';
import 'package:hatucampushub/data/library/library_wechat_entry.dart';
import 'package:pointycastle/digests/sha256.dart';

class _Target implements PendingQr {
  _Target([this.failure]);
  final String? failure;
  final events = <String>[];
  List<int>? bytes;
  void event(String step) {
    events.add(step);
    if (step == failure) throw StateError(step);
  }

  @override
  Future<void> write(Uint8List input) async {
    event('open');
    bytes = input.toList();
    event('write');
  }

  @override
  Future<void> close() async {
    event('close');
  }

  @override
  Future<void> publish() async {
    event('publish');
  }

  @override
  Future<void> remove() async {
    event('remove');
    bytes = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source = Uint8List.fromList([0, 255, 128, 1]);
  test('publishesAfterOutputClosedWithExactBytes', () async {
    final target = _Target();
    await exportLibraryQr(target, load: () async => source);
    expect(target.bytes, source);
    expect(target.events, ['open', 'write', 'close', 'publish']);
  });
  test('deniedOrUnavailableOutputIsCleanedAndNeverPublished', () async {
    final target = _Target('open');
    await expectLater(
      exportLibraryQr(target, load: () async => source),
      throwsStateError,
    );
    expect(target.events, ['open', 'close', 'remove']);
  });
  test('publishFailureRemovesIncompleteRecord', () async {
    final target = _Target('publish');
    await expectLater(
      exportLibraryQr(target, load: () async => source),
      throwsStateError,
    );
    expect(target.events, ['open', 'write', 'close', 'publish', 'remove']);
    expect(target.bytes, isNull);
  });
  test('emptyOrWriteFailureCannotReportSuccess', () async {
    final target = _Target();
    await expectLater(
      exportLibraryQr(target, load: () async => Uint8List(0)),
      throwsFormatException,
    );
    expect(target.events, ['close', 'remove']);
  });
  test('write and close failures roll back partial bytes', () async {
    for (final fail in ['write', 'close']) {
      final target = _Target(fail);
      await expectLater(
        exportLibraryQr(target, load: () async => source),
        throwsStateError,
      );
      expect(target.events.last, 'remove');
      expect(target.events, isNot(contains('publish')));
      expect(target.bytes, isNull);
    }
  });
  test('bundled PNG matches original Kotlin asset SHA-256', () async {
    final bytes = await loadLibraryQr();
    expect(
      SHA256Digest()
          .process(bytes)
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join(),
      'f174f4c97c85a0b9902057a2ab6d9fde9f050718b0e37ae446128f5b60aa1cae',
    );
  });
  test('WeChat targets only the fixed launcher and public nickname', () async {
    String? uri;
    expect(
      await requestWeChat(
        launch: (s) async {
          uri = s;
        },
      ),
      isTrue,
    );
    expect(
      uri,
      'intent:#Intent;action=android.intent.action.MAIN;category=android.intent.category.LAUNCHER;package=com.tencent.mm;component=com.tencent.mm/.ui.LauncherUI;end',
    );
    expect(
      await requestWeChat(launch: (_) async => throw StateError('unavailable')),
      isFalse,
    );
    expect(libraryNickname, '湖南应用技术学院图书馆');
  });

  test(
    'about library bundled JPG assets match original Kotlin SHA-256',
    () async {
      const expectedHashes = {
        libraryIntroductionAsset:
            '68e8db162a6c67274b50cc00dcf1f263974a097474dc3a7ded3d99d800d407cc',
        libraryLayoutAsset:
            '0e99cd06cb343a912de10293daabf59f82af1d3207741b262d1d673e96ca1294',
        libraryOpeningHoursAsset:
            'a39fb996c9bcd17d63306419d0e603949fabc398d56c1d2372e5ec09bc629863',
      };
      for (final MapEntry(key: asset, value: expected)
          in expectedHashes.entries) {
        final data = await rootBundle.load(asset);
        final bytes = Uint8List.sublistView(data);
        final digest = SHA256Digest()
            .process(bytes)
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
        expect(digest, expected, reason: asset);
      }
    },
  );

  test(
    'saveLibraryQrToGallery handles success, permission denied, and rollback',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('hatucampushub/library_qr_gallery_test');
      final calls = <(String method, Object? args)>[];
      var permissionGranted = true;
      var failPublish = false;
      var stagePermissionDenied = false;

      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add((call.method, call.arguments));
        return switch (call.method) {
          'requestStoragePermission' => permissionGranted,
          'stageQr' =>
            stagePermissionDenied
                ? throw PlatformException(code: 'permission_denied')
                : 'tok-1',
          'publishQr' =>
            failPublish
                ? throw PlatformException(code: 'gallery_failure')
                : true,
          'removeQr' => true,
          _ => null,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final sample = Uint8List.fromList([1, 2, 3, 4]);
      expect(
        await saveLibraryQrToGallery(
          channel: channel,
          load: () async => sample,
        ),
        LibraryQrSaveResult.saved,
      );
      expect(calls.map((c) => c.$1), [
        'requestStoragePermission',
        'stageQr',
        'publishQr',
      ]);
      expect(calls[1].$2, sample);
      expect(calls[2].$2, 'tok-1');

      calls.clear();
      permissionGranted = false;
      expect(
        await saveLibraryQrToGallery(
          channel: channel,
          load: () async => sample,
        ),
        LibraryQrSaveResult.permissionDenied,
      );
      expect(calls.map((c) => c.$1), ['requestStoragePermission']);

      calls.clear();
      permissionGranted = true;
      stagePermissionDenied = true;
      expect(
        await saveLibraryQrToGallery(
          channel: channel,
          load: () async => sample,
        ),
        LibraryQrSaveResult.permissionDenied,
      );
      expect(calls.map((c) => c.$1), ['requestStoragePermission', 'stageQr']);

      calls.clear();
      stagePermissionDenied = false;
      failPublish = true;
      expect(
        await saveLibraryQrToGallery(
          channel: channel,
          load: () async => sample,
        ),
        LibraryQrSaveResult.failed,
      );
      expect(calls.map((c) => c.$1), [
        'requestStoragePermission',
        'stageQr',
        'publishQr',
        'removeQr',
      ]);
      expect(calls.last.$2, 'tok-1');
    },
  );

  test(
    'library browser cleaner expires only library origin cookies securely',
    () async {
      final deletedOrigins = <String>[];
      final expired =
          <(String url, String name, String path, String? domain)>[];
      final deletedOriginCookieUrls = <String>[];

      final cleaner = InAppWebViewLibraryBrowserCleaner(
        deleteOrigin: (origin) async => deletedOrigins.add(origin),
        getCookies: (url) async {
          expect(url.toString(), libraryOrigin);
          return [
            Cookie(
              name: 'LIB_SID',
              value: '1',
              path: '/app',
              domain: '.libsp.cn',
            ),
            Cookie(name: 'HOST_ONLY', value: '2'),
            Cookie(name: '__Host-LIB', value: '3', path: '/'),
            Cookie(
              name: '__Secure-LIB',
              value: '4',
              path: '/app',
              domain: '.libsp.cn',
            ),
            Cookie(name: '   ', value: '5'),
          ];
        },
        expireCookie:
            ({required url, required name, required path, domain}) async {
              expired.add((url.toString(), name, path, domain));
              return true;
            },
        deleteCookies: ({required url, required path, domain}) async {
          deletedOriginCookieUrls.add(url.toString());
          return true;
        },
      );

      await cleaner.clearIfUsed();
      expect(deletedOrigins, isEmpty);
      expect(expired, isEmpty);

      cleaner.markUsed();
      expect(cleaner.used, isTrue);
      await cleaner.clearIfUsed();
      expect(cleaner.used, isFalse);
      expect(deletedOrigins, [libraryOrigin]);
      expect(deletedOriginCookieUrls, [libraryOrigin]);
      expect(expired, [
        (libraryOrigin, 'LIB_SID', '/app', '.libsp.cn'),
        (libraryOrigin, 'HOST_ONLY', '/', null),
        (libraryOrigin, 'HOST_ONLY', '/', 'mfindhatu.libsp.cn'),
        (libraryOrigin, 'HOST_ONLY', '/', '.mfindhatu.libsp.cn'),
        (libraryOrigin, 'HOST_ONLY', '/', '.libsp.cn'),
        (libraryOrigin, '__Host-LIB', '/', null),
        (libraryOrigin, '__Secure-LIB', '/app', '.libsp.cn'),
      ]);
      expect(expired.every((c) => c.$1 == libraryOrigin), isTrue);
    },
  );

  test('new session aborts an in-flight origin clean', () async {
    final gate = Completer<List<Cookie>>();
    final expired = <String>[];
    var deletedCookieSweeps = 0;
    var deletedOrigins = 0;
    final cleaner = InAppWebViewLibraryBrowserCleaner(
      deleteOrigin: (origin) async => deletedOrigins++,
      getCookies: (url) => gate.future,
      expireCookie:
          ({required url, required name, required path, domain}) async {
            expired.add(name);
            return true;
          },
      deleteCookies: ({required url, required path, domain}) async {
        deletedCookieSweeps++;
        return true;
      },
    );

    cleaner.markUsed();
    final cleaning = cleaner.clearIfUsed();
    await Future<void>.delayed(Duration.zero);
    expect(deletedOrigins, 1);

    // 新会话进入：进行中的旧清理必须中止，绝不删新会话 Cookie。
    cleaner.markUsed();
    gate.complete([Cookie(name: 'NEW_SESSION', value: 'x')]);
    await cleaning;
    expect(expired, isEmpty);
    expect(deletedCookieSweeps, 0);
    expect(cleaner.used, isTrue);
  });

  test(
    'clearIfUsed timeout reports failure instead of hanging logout',
    () async {
      final gate = Completer<List<Cookie>>();
      final cleaner = InAppWebViewLibraryBrowserCleaner(
        deleteOrigin: (origin) async {},
        getCookies: (url) => gate.future,
        expireCookie: ({
          required url,
          required name,
          required path,
          domain,
        }) async => true,
        deleteCookies: ({required url, required path, domain}) async => true,
        timeout: const Duration(milliseconds: 50),
      );

      cleaner.markUsed();
      await expectLater(
        cleaner.clearIfUsed(),
        throwsA(isA<TimeoutException>()),
      );
      gate.complete(const []);
    },
  );

  test('退出清理默认最多等 5 秒', () {
    expect(libraryBrowserClearTimeout, const Duration(seconds: 5));
    expect(
      InAppWebViewLibraryBrowserCleaner().timeout,
      libraryBrowserClearTimeout,
    );
  });

  test('clearOnLogout 即使本次进程未 markUsed 也会强制按源清理并受超时保护', () async {
    final deletedOrigins = <String>[];
    final deletedCookies = <String>[];
    final cleaner = InAppWebViewLibraryBrowserCleaner(
      deleteOrigin: (origin) async => deletedOrigins.add(origin),
      getCookies: (_) async => const [],
      expireCookie: ({
        required url,
        required name,
        required path,
        domain,
      }) async => true,
      deleteCookies: ({required url, required path, domain}) async {
        deletedCookies.add(url.toString());
        return true;
      },
    );

    expect(cleaner.used, isFalse);
    await cleaner.clearOnLogout();
    expect(deletedOrigins, [libraryOrigin]);
    expect(deletedCookies, [libraryOrigin]);

    final gate = Completer<List<Cookie>>();
    final slowCleaner = InAppWebViewLibraryBrowserCleaner(
      deleteOrigin: (_) async {},
      getCookies: (_) => gate.future,
      expireCookie: ({
        required url,
        required name,
        required path,
        domain,
      }) async => true,
      deleteCookies: ({required url, required path, domain}) async => true,
      timeout: const Duration(milliseconds: 50),
    );
    await expectLater(
      slowCleaner.clearOnLogout(),
      throwsA(isA<TimeoutException>()),
    );
    gate.complete(const []);
  });
}

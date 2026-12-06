import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/android_key_security_level_probe.dart';
import '../security/password_protection.dart';
import '../security/secure_secret_store.dart';
import 'library_browser_store.dart';
import 'library_qr_export.dart';
import 'library_wechat_entry.dart';

final libraryBrowserCleanerProvider = Provider<LibraryBrowserOriginCleaner>(
  (_) => InAppWebViewLibraryBrowserCleaner(),
);

final librarySecretStorageProvider = Provider<SecretStorage>(
  (_) => const FlutterSecretStorage(),
);

final libraryKeySecurityProbeProvider = Provider<KeySecurityLevelProbe>(
  (_) => const AndroidKeySecurityLevelProbe(),
);

final libraryExternalUrlOpenerProvider =
    Provider<Future<bool> Function(String url)>((_) => openExternalLibraryUrl);

final libraryQrSaveProvider = Provider<Future<LibraryQrSaveResult> Function()>(
  (_) => saveLibraryQrToGallery,
);

final libraryWeChatOpenerProvider = Provider<Future<bool> Function()>(
  (_) => requestWeChat,
);

import '../security/password_protection.dart';
import 'library_credential_store.dart';

sealed class LibraryFillOutcome {
  const LibraryFillOutcome();
}

class Ready extends LibraryFillOutcome {
  const Ready(this.user, this.secret);
  final String user, secret;
}

class PageLeftBeforeFill extends LibraryFillOutcome {
  const PageLeftBeforeFill();
}

class SaveFailed extends LibraryFillOutcome {
  const SaveFailed();
}

class LibraryCredentialsController {
  LibraryCredentialsController({this.store, int initialVersion = 0})
    : _version = initialVersion;
  final LibraryCredentialStore? store;
  int _version, _generation = 0;
  String account = '', password = '';
  bool rememberPassword = false, hasSaved = false, busy = false;
  KeySecurityLevel? protection;
  bool get savingAvailable => protection?.canSavePassword ?? false;

  bool consumeAutofill(int version) {
    if (version <= _version) return false;
    _version = version;
    return true;
  }

  void clearSessionInput() {
    _generation++;
    busy = false;
    account = password = '';
  }

  void resetDialogInput() {
    clearSessionInput();
    rememberPassword = false;
  }

  Future<void> loadSaved() async {
    resetDialogInput();
    final generation = _generation;
    hasSaved = false;
    protection = null;
    busy = true;
    try {
      final saved = await store?.verifyAndLoad();
      if (generation != _generation) return;
      protection = saved?.protection ?? KeySecurityLevel.unavailable;
      hasSaved = saved?.hasSaved ?? false;
      account = saved?.user ?? '';
      password = saved?.secret ?? '';
    } on Object {
      if (generation == _generation) protection = KeySecurityLevel.unavailable;
    } finally {
      if (generation == _generation) busy = false;
    }
  }

  Future<LibraryFillOutcome> fill(bool Function() pageStillLogin) async {
    final user = account, secret = password, generation = _generation;
    if (busy || !pageStillLogin()) return const PageLeftBeforeFill();
    busy = true;
    try {
      if (rememberPassword) {
        if (await store?.save(user, secret) != true) return const SaveFailed();
        if (generation == _generation) hasSaved = true;
      }
      if (generation != _generation || !pageStillLogin()) {
        return const PageLeftBeforeFill();
      }
      return Ready(user, secret);
    } on Object {
      return const SaveFailed();
    } finally {
      if (generation == _generation) busy = false;
    }
  }

  Future<void> clearSaved() async {
    resetDialogInput();
    await store?.clear();
    hasSaved = false;
  }
}

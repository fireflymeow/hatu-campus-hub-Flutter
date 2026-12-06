import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/library/library_credential_store.dart';
import 'package:hatucampushub/data/library/library_credentials_controller.dart';
import 'package:hatucampushub/data/security/password_protection.dart';
import 'package:hatucampushub/data/security/secure_secret_store.dart';

class _Storage implements SecretStorage {
  final entries = <SecretPurpose, String>{
    SecretPurpose.schoolPassword: 'unrelated',
  };
  final purposes = <SecretPurpose>[];
  void Function()? afterWrite;
  @override
  Future<String?> read(SecretPurpose purpose) async {
    purposes.add(purpose);
    return entries[purpose];
  }

  @override
  Future<void> write(SecretPurpose purpose, String value) async {
    purposes.add(purpose);
    entries[purpose] = value;
    afterWrite?.call();
  }

  @override
  Future<void> delete(SecretPurpose purpose) async {
    purposes.add(purpose);
    entries.remove(purpose);
  }
}

class _Probe implements KeySecurityLevelProbe {
  @override
  Future<KeySecurityLevel> levelFor(
    SecretPurpose purpose, {
    required bool create,
  }) async => KeySecurityLevel.tee;
}

void main() {
  late LibraryCredentialsController page;
  setUp(() => page = LibraryCredentialsController());
  test('returningToAWebPageDoesNotReplayPreviousClick', () {
    expect(page.consumeAutofill(1), isTrue);
    final next = LibraryCredentialsController(initialVersion: 1);
    expect(next.consumeAutofill(1), isFalse);
    expect(next.consumeAutofill(2), isTrue);
  });
  test('credentialInitializationDoesNotReplayAConsumedClick', () async {
    expect(page.consumeAutofill(1), isTrue);
    await page.loadSaved();
    expect(page.consumeAutofill(1), isFalse);
    expect(page.consumeAutofill(0), isFalse);
    expect(page.consumeAutofill(2), isTrue);
  });
  test('anUnavailableVaultLeavesThePageOnThisSessionCredentials', () async {
    expect(page.protection, isNull);
    await page.loadSaved();
    expect(page.protection, KeySecurityLevel.unavailable);
    expect(
      [page.savingAvailable, page.hasSaved, page.busy],
      [false, false, false],
    );
  });
  test('typingAnAccountAndPasswordIsKeptUntilTheDialogResets', () {
    page
      ..account = 'u'
      ..password = 'p'
      ..rememberPassword = true;
    expect(
      [page.account, page.password, page.rememberPassword],
      ['u', 'p', true],
    );
    page.resetDialogInput();
    expect(
      [page.account, page.password, page.rememberPassword],
      ['', '', false],
    );
  });
  test('leavingThePageClearsThePasswordButKeepsNothingBehind', () {
    page
      ..account = 'u'
      ..password = 'p'
      ..rememberPassword = true
      ..clearSessionInput();
    expect(
      [page.account, page.password, page.rememberPassword],
      ['', '', true],
    );
  });
  test('theSameAutofillClickIsOnlyHonouredOnce', () {
    final page = LibraryCredentialsController(initialVersion: 3);
    expect(page.consumeAutofill(3), isFalse);
    expect(page.consumeAutofill(4), isTrue);
    expect(page.consumeAutofill(4), isFalse);
  });
  test('fillingWithoutRememberingHandsThePasswordToThePage', () async {
    page
      ..account = 'u'
      ..password = 'p';
    expect(page.rememberPassword, isFalse);
    final ready = await page.fill(() => true) as Ready;
    expect([ready.user, ready.secret], ['u', 'p']);
  });
  test('aPageThatLeftTheLoginScreenIsNotFilled', () async {
    expect(await page.fill(() => false), isA<PageLeftBeforeFill>());
  });
  test('askingToRememberWithoutAVaultFailsInsteadOfPretendingToSave', () async {
    page.rememberPassword = true;
    expect(await page.fill(() => true), isA<SaveFailed>());
  });
  test('clearingSavedCredentialsAlsoForgetsThisSessionsPassword', () async {
    page
      ..hasSaved = true
      ..password = 'p'
      ..rememberPassword = true;
    await page.clearSaved();
    expect(
      [page.hasSaved, page.password, page.rememberPassword],
      [false, '', false],
    );
  });
  test(
    'library vault uses only library purpose and binds both inputs to owner',
    () async {
      final storage = _Storage();
      var owner = 'first';
      LibraryCredentialStore store() => LibraryCredentialStore(
        currentOwner: () => owner,
        storage: storage,
        probe: _Probe(),
      );
      final first = store();
      expect(await first.save('library', ' p '), isTrue);
      final saved = await store().verifyAndLoad();
      expect(
        [saved.user, saved.secret, saved.savingAvailable],
        ['library', ' p ', true],
      );
      owner = 'second';
      expect((await first.verifyAndLoad()).secret, isNull);
      expect((await store().verifyAndLoad()).secret, isNull);
      expect(await first.save('library', 'late'), isFalse);
      expect(storage.purposes.toSet(), {SecretPurpose.libraryPassword});
      expect(storage.entries[SecretPurpose.schoolPassword], 'unrelated');
    },
  );
  test('owner change during commit rolls back saved credentials', () async {
    var owner = 'first';
    final storage = _Storage()..afterWrite = () => owner = 'second';
    final store = LibraryCredentialStore(
      currentOwner: () => owner,
      storage: storage,
      probe: _Probe(),
    );
    expect(await store.save('u', 'p'), isFalse);
    expect(storage.entries.containsKey(SecretPurpose.libraryPassword), isFalse);
  });
}

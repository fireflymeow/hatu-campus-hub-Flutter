import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app/app_controller.dart';
import 'scanned_credentials.dart';
import 'school_origin.dart';
import 'web_login_scripts.dart';

class WebLoginController extends ChangeNotifier {
  WebLoginController({
    required this._readPageUrl,
    required this._evaluateJavascript,
    required this._stopLoading,
    required this._importCredentials,
    required this._setWebLoginOpen,
  }) {
    _setWebLoginOpen(true);
    _polling = Timer.periodic(
      const Duration(milliseconds: 1000),
      (_) => unawaited(scanNow()),
    );
  }

  factory WebLoginController.forApp({
    required AppController app,
    required Future<String?> Function() readPageUrl,
    required Future<Object?> Function(String source) evaluateJavascript,
    required Future<void> Function() stopLoading,
  }) => WebLoginController(
    readPageUrl: readPageUrl,
    evaluateJavascript: evaluateJavascript,
    stopLoading: stopLoading,
    importCredentials: app.importFromWeb,
    setWebLoginOpen: app.setWebLoginOpen,
  );

  final Future<String?> Function() _readPageUrl;
  final Future<Object?> Function(String source) _evaluateJavascript;
  final Future<void> Function() _stopLoading;
  final Future<void> Function(String account, String password)
  _importCredentials;
  final void Function(bool open) _setWebLoginOpen;

  late final Timer _polling;
  String? _schoolDocument;
  int _generation = 0;
  bool _webSession = false;
  bool _disposed = false;
  bool _submitted = false;
  Future<void>? _scan;
  ScannedCredentials _captured = const ScannedCredentials();
  ScannedCredentials? _confirmation;

  bool get hasWebSession => _webSession;

  void onLoadStarted() => _setDocument(null);

  void onLoadFinished(String? url) {
    if (url != _schoolDocument) _setDocument(url);
  }

  // Use for same-document navigation. During a load only its finish
  // callback may authorize the new document.
  void onHistoryChanged(String? url) {
    if (_schoolDocument != null && _schoolDocument != url) _setDocument(url);
  }

  void _setDocument(String? url) {
    if (_disposed || _submitted) return;
    _generation++;
    _scan = null;
    _confirmation = null;
    _schoolDocument = isSchoolUrl(url) ? url : null;
    _setSession(false);
    if (_schoolDocument != null) unawaited(scanNow());
  }

  void _setSession(bool value) {
    if (_webSession == value) return;
    _webSession = value;
    if (!value) _confirmation = null;
    notifyListeners();
  }

  Future<void> scanNow() {
    final document = _schoolDocument;
    if (_disposed || _submitted || document == null) return Future.value();
    final generation = _generation;
    return _scan ??= _scanDocument(document, generation).whenComplete(() {
      if (_generation == generation) _scan = null;
    });
  }

  Future<bool> _isCurrent(String document, int generation) async {
    if (_generation != generation || _disposed || _submitted) return false;
    final url = await _readPageUrl();
    return _generation == generation &&
        !_disposed &&
        !_submitted &&
        url == document;
  }

  Future<void> _scanDocument(String document, int generation) async {
    try {
      if (!await _isCurrent(document, generation)) {
        if (_generation == generation) _setSession(false);
        return;
      }
      final origin = httpsWebLoginUrl(document)!.origin;
      final credentials = await _evaluateJavascript(
        credentialScanScript(origin),
      );
      if (!await _isCurrent(document, generation)) {
        if (_generation == generation) _setSession(false);
        return;
      }
      final scan = parseScannedCredentials(credentials);
      if (scan != null) _captured = _captured.merge(scan);
      final session = await _evaluateJavascript(sessionScanScript(origin));
      final current = await _isCurrent(document, generation);
      if (_generation == generation) _setSession(current && session == true);
    } on Exception {
      if (_generation == generation) _setSession(false);
    }
  }

  /// Returns the account for the confirmation dialog when a fresh scan allows it.
  Future<String?> prepareImport() async {
    if (!_webSession || _disposed || _submitted) return null;
    final generation = _generation;
    await scanNow();
    if (_generation != generation || !_webSession || !_captured.isComplete) {
      return null;
    }
    _confirmation = _captured;
    return _captured.user;
  }

  void cancelImport() {
    _confirmation = null;
    _captured = const ScannedCredentials();
  }

  /// Reports whether the confirmed credentials reached the native login.
  /// Authentication and synchronization results come from AppState.
  Future<bool> confirmImport() async {
    final approved = _confirmation;
    final document = _schoolDocument;
    if (approved == null || document == null || !_webSession) return false;
    final generation = _generation;
    var current = false;
    try {
      current = await _isCurrent(document, generation);
    } on Exception {
      // Platform errors may include the current URL.
    }
    if (!current || !_webSession || !identical(approved, _confirmation)) {
      if (!current && _generation == generation) _setSession(false);
      return false;
    }
    _submitted = true;
    _generation++;
    _polling.cancel();
    _confirmation = null;
    _captured = const ScannedCredentials();
    _setSession(false);
    await _importCredentials(approved.user, approved.password);
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _polling.cancel();
    _schoolDocument = null;
    _webSession = false;
    _captured = const ScannedCredentials();
    _confirmation = null;
    _setWebLoginOpen(false);
    unawaited(_stopSafely());
    super.dispose();
  }

  Future<void> _stopSafely() async {
    try {
      await _stopLoading();
    } on Exception {
      // The platform view may already have been disposed.
    }
  }
}

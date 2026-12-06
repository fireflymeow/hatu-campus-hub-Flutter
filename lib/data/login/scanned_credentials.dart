import 'dart:convert';

class ScannedCredentials {
  const ScannedCredentials({this.user = '', this.password = ''});

  final String user;
  final String password;

  bool get isComplete => user.isNotEmpty && password.isNotEmpty;

  ScannedCredentials merge(ScannedCredentials scan) => ScannedCredentials(
    user: scan.user.isEmpty ? user : scan.user,
    password: scan.password.isEmpty ? password : scan.password,
  );
}

// Receives the JS string after the WebView adapter has unwrapped it.
ScannedCredentials? parseScannedCredentials(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    final user = _nonBlank(decoded['a']);
    final password = _nonBlank(decoded['p']);
    if (user.isEmpty && password.isEmpty) return null;
    return ScannedCredentials(user: user, password: password);
  } on FormatException {
    return null;
  }
}

String _nonBlank(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : '';

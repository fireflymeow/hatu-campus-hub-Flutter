import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

final _quoteCharacters = RegExp(r'["\\/\x00-\x1f]');
final _unpairedSurrogate = RegExp(r'[\uD800-\uDFFF]', unicode: true);

String encodeSchoolPassword(String password) {
  if (password.isEmpty) throw ArgumentError('Empty school password');
  // AOSP libcore: json/src/main/java/org/json/JSONObject.java 的 quote
  // 委托给同目录的 JSONStringer.java，所有斜杠都转义。
  final escaped = password.replaceAllMapped(_quoteCharacters, (match) {
    final character = match[0]!;
    return switch (character) {
      '"' || r'\' || '/' => '\\$character',
      '\b' => r'\b',
      '\f' => r'\f',
      '\n' => r'\n',
      '\r' => r'\r',
      '\t' => r'\t',
      _ => '\\u${character.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
    };
  });
  // Java 的 UTF-8 编码以 ? 替换未配对的 UTF-16 代理项。
  final quoted = '"$escaped"'.replaceAll(_unpairedSurrogate, '?');
  final plain = utf8.encode(quoted);
  final key = Uint8List.fromList(utf8.encode('qzkj1kjghd=876&*'));
  Uint8List? encrypted;
  Uint8List? first;
  try {
    final cipher = PaddedBlockCipher('AES/ECB/PKCS7')
      ..init(true, PaddedBlockCipherParameters(KeyParameter(key), null));
    encrypted = cipher.process(plain);
    first = ascii.encode(base64Encode(encrypted));
    return base64Encode(first);
  } finally {
    plain.fillRange(0, plain.length, 0);
    key.fillRange(0, key.length, 0);
    encrypted?.fillRange(0, encrypted.length, 0);
    first?.fillRange(0, first.length, 0);
  }
}

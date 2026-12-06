import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 界面只用 widgets.dart + prism_ui；Material 与 Cupertino 的入口一律不许出现。
const _bannedImports = [
  'package:flutter/material.dart',
  'package:flutter/cupertino.dart',
  'package:material_ui/',
  'package:cupertino_icons/',
];

const _scannedRoots = ['lib', 'test', 'tool'];

const _generatedDir = 'lib/l10n/generated/';

Iterable<File> _dartFiles() sync* {
  for (final root in _scannedRoots) {
    final dir = Directory(root);
    if (!dir.existsSync()) {
      continue;
    }
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      if (entity.path.replaceAll(r'\', '/').startsWith(_generatedDir)) {
        continue;
      }
      yield entity;
    }
  }
}

final _directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

void main() {
  test('不 import Material / Cupertino', () {
    final violations = <String>[];
    for (final file in _dartFiles()) {
      if (file.path.endsWith('import_rules_test.dart')) {
        continue;
      }
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final uri = _directive.firstMatch(lines[i])?.group(1);
        if (uri != null && _bannedImports.any(uri.startsWith)) {
          violations.add('${file.path}:${i + 1}  $uri');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}

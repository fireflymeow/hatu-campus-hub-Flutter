import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/core/semantic_version.dart';

void main() {
  test('解析稳定版、v 前缀与预发布版本', () {
    final stable = SemanticVersion.parse('0.1.0');
    expect((stable.major, stable.minor, stable.patch), (0, 1, 0));
    expect(stable.preRelease, isEmpty);
    expect(stable.toString(), '0.1.0');

    final preview = SemanticVersion.parse('v0.1.0-preview');
    expect(preview.preRelease, ['preview']);
    expect(preview.isPreRelease, isTrue);
    expect(preview.toString(), '0.1.0-preview');

    final numbered = SemanticVersion.parse('0.1.0-preview.2');
    expect(numbered.preRelease, ['preview', '2']);
  });

  test('提取每夜版开头合法 semver 前缀并保留构建元数据', () {
    final nightly = SemanticVersion.parse('0.0.0-dev.123（每夜版）');
    expect((nightly.major, nightly.minor, nightly.patch), (0, 0, 0));
    expect(nightly.preRelease, ['dev', '123']);
    expect(nightly.toString(), '0.0.0-dev.123');

    final build = SemanticVersion.parse('v0.1.0-preview.2+build.45');
    expect(build.preRelease, ['preview', '2']);
    expect(build.buildMetadata, 'build.45');
    expect(build.toString(), '0.1.0-preview.2+build.45');
  });

  test('按 semver 规则比较正式版与预发布版', () {
    expect(
      SemanticVersion.parse('0.1.0')
          .compareTo(SemanticVersion.parse('0.1.0-preview')),
      greaterThan(0),
    );
    expect(
      SemanticVersion.parse('0.1.0-preview')
          .compareTo(SemanticVersion.parse('0.1.0-preview.2')),
      lessThan(0),
    );
    expect(
      SemanticVersion.parse('0.1.0-preview.10')
          .compareTo(SemanticVersion.parse('0.1.0-preview.2')),
      greaterThan(0),
    );
    expect(
      SemanticVersion.parse('0.1.0-1')
          .compareTo(SemanticVersion.parse('0.1.0-alpha')),
      lessThan(0),
    );
    expect(
      SemanticVersion.parse('0.1.0+build.2')
          .compareTo(SemanticVersion.parse('0.1.0+build.1')),
      0,
    );
  });

  test('拒绝残缺、前导零或断裂的预发布版本', () {
    for (final raw in [
      '',
      '0.1',
      '01.0.0',
      '0.1.0-01',
      '0.1.0-alpha..1',
      '0.1.0preview',
    ]) {
      expect(SemanticVersion.tryParse(raw), isNull, reason: raw);
    }
  });

  test('插件仓库文本比较委托统一 semver 顺序', () {
    expect(SemanticVersion.compareText('2.1.0', '2.0.9'), greaterThan(0));
    expect(
      SemanticVersion.compareText('2.1.0-beta.1', '2.1.0-alpha.2'),
      greaterThan(0),
    );
    expect(SemanticVersion.compareText('2.1.0', '2.1.0'), 0);
  });
}

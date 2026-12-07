import 'package:flutter/foundation.dart';

@immutable
class SemanticVersion implements Comparable<SemanticVersion> {
  const SemanticVersion._(
    this.major,
    this.minor,
    this.patch,
    this.preRelease,
    this.buildMetadata,
  );

  static final RegExp _pattern = RegExp(
    r'^v?(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
    r'(?:-((?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*)'
    r'(?:\.(?:0|[1-9]\d*|[0-9A-Za-z-]*[A-Za-z-][0-9A-Za-z-]*))*))?'
    r'(?:\+([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?',
  );
  static final RegExp _numericIdentifier = RegExp(r'^[0-9]+$');

  final int major;
  final int minor;
  final int patch;
  final List<String> preRelease;
  final String buildMetadata;

  bool get isPreRelease => preRelease.isNotEmpty;

  static SemanticVersion parse(String raw) {
    final parsed = tryParse(raw);
    if (parsed == null) {
      throw FormatException('Invalid semantic version', raw);
    }
    return parsed;
  }

  static SemanticVersion? tryParse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final match = _pattern.firstMatch(text);
    if (match == null) return null;
    if (match.end < text.length && !_isVersionSuffixBoundary(text[match.end])) {
      return null;
    }
    final preRelease = match.group(4);
    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    if (major == null || minor == null || patch == null) return null;
    return SemanticVersion._(
      major,
      minor,
      patch,
      preRelease == null
          ? const <String>[]
          : List<String>.unmodifiable(preRelease.split('.')),
      match.group(5) ?? '',
    );
  }

  static bool _isVersionSuffixBoundary(String char) {
    if (char.isEmpty) return true;
    final code = char.codeUnitAt(0);
    final isAsciiLetterDigit =
        (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x5A) ||
        (code >= 0x61 && code <= 0x7A);
    return !isAsciiLetterDigit &&
        char != '-' &&
        char != '_' &&
        char != '.' &&
        char != '+';
  }

  static int compareText(String a, String b) {
    final parsedA = tryParse(a);
    final parsedB = tryParse(b);
    if (parsedA != null && parsedB != null) {
      return parsedA.compareTo(parsedB);
    }
    if (parsedA != null) return 1;
    if (parsedB != null) return -1;
    return a.compareTo(b);
  }

  @override
  int compareTo(SemanticVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (preRelease.isEmpty && other.preRelease.isEmpty) return 0;
    if (preRelease.isEmpty) return 1;
    if (other.preRelease.isEmpty) return -1;
    final sharedLength = preRelease.length < other.preRelease.length
        ? preRelease.length
        : other.preRelease.length;
    for (var i = 0; i < sharedLength; i++) {
      final left = preRelease[i];
      final right = other.preRelease[i];
      final leftNumeric = _numericIdentifier.hasMatch(left);
      final rightNumeric = _numericIdentifier.hasMatch(right);
      if (leftNumeric && rightNumeric) {
        final lengthResult = left.length.compareTo(right.length);
        if (lengthResult != 0) return lengthResult;
        final result = left.compareTo(right);
        if (result != 0) return result;
      } else if (leftNumeric) {
        return -1;
      } else if (rightNumeric) {
        return 1;
      } else {
        final result = left.compareTo(right);
        if (result != 0) return result;
      }
    }
    return preRelease.length.compareTo(other.preRelease.length);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SemanticVersion &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch &&
          listEquals(preRelease, other.preRelease) &&
          buildMetadata == other.buildMetadata;

  @override
  int get hashCode => Object.hash(
    major,
    minor,
    patch,
    Object.hashAll(preRelease),
    buildMetadata,
  );

  @override
  String toString() {
    final buffer = StringBuffer('$major.$minor.$patch');
    if (preRelease.isNotEmpty) {
      buffer.write('-${preRelease.join('.')}');
    }
    if (buildMetadata.isNotEmpty) {
      buffer.write('+$buildMetadata');
    }
    return buffer.toString();
  }
}

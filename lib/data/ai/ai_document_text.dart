import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:image/image.dart' as image;
import 'package:pdfrx_engine/pdfrx_engine.dart';
import 'package:xml/xml.dart';

const aiDocumentMaxBytes = 20 * 1024 * 1024;
const aiDocumentMaxCount = 5;
const aiDocumentMaxCharacters = 24000;

enum AiDocumentError implements Exception {
  legacyFormat,
  unsupported,
  tooLarge,
  empty,
  scannedRequiresVision,
}

const aiScannedPdfPageLimit = 3;

Future<({AiDocumentText content, List<String> images})> readAiPdf(
  String path, {
  required bool supportsVision,
}) => Isolate.run(() async {
  final file = File(path);
  if (file.lengthSync() > aiDocumentMaxBytes) throw AiDocumentError.tooLarge;
  if (file.lengthSync() == 0) throw AiDocumentError.empty;
  await pdfrxInitialize(tmpPath: file.parent.path, processWidePdfiumGate: true);
  final document = await PdfDocument.openFile(path);
  try {
    final text = StringBuffer();
    for (final page in document.pages) {
      final extracted = (await page.loadText())?.fullText.trim();
      if (extracted != null && extracted.isNotEmpty) {
        text.writeln(extracted);
      }
    }
    final units = document.pages.length;
    if (text.isNotEmpty) {
      return (
        content: limitAiDocumentText(text.toString(), units),
        images: <String>[],
      );
    }
    if (!supportsVision) throw AiDocumentError.scannedRequiresVision;
    final images = <String>[];
    for (final page in document.pages.take(aiScannedPdfPageLimit)) {
      final scale = 1500 / max(page.width, page.height);
      final bitmap = await page.render(
        fullWidth: max(1.0, page.width * scale),
        fullHeight: max(1.0, page.height * scale),
      );
      if (bitmap == null) throw const FormatException('PDF render failed');
      try {
        images.add(
          base64Encode(image.encodeJpg(bitmap.createImageNF(), quality: 85)),
        );
      } finally {
        bitmap.dispose();
      }
    }
    return (content: (text: '', units: units, omitted: 0), images: images);
  } finally {
    await document.dispose();
  }
});

typedef AiDocumentText = ({String text, int units, int omitted});

Future<AiDocumentText> readAiDocumentText(String path, String name) =>
    Isolate.run(() {
      final extension = name.split('.').last.toLowerCase();
      final file = File(path);
      if (file.lengthSync() > aiDocumentMaxBytes) {
        throw AiDocumentError.tooLarge;
      }
      if (const {'doc', 'xls', 'ppt'}.contains(extension)) {
        throw AiDocumentError.legacyFormat;
      }
      if (const {'docx', 'xlsx', 'pptx'}.contains(extension)) {
        return _readOffice(file, extension);
      }
      if (!const {
        'txt',
        'md',
        'csv',
        'tsv',
        'json',
        'jsonl',
        'xml',
        'yaml',
        'yml',
        'toml',
        'ini',
        'log',
        'dart',
        'kt',
        'kts',
        'java',
        'py',
        'js',
        'jsx',
        'ts',
        'tsx',
        'html',
        'css',
        'scss',
        'sql',
        'sh',
        'ps1',
        'bat',
        'c',
        'h',
        'cpp',
        'hpp',
        'cs',
        'go',
        'rs',
        'swift',
        'rb',
        'php',
        'vue',
        'svelte',
        'lua',
        'r',
      }.contains(extension)) {
        throw AiDocumentError.unsupported;
      }
      return limitAiDocumentText(file.readAsStringSync(), 0);
    });

AiDocumentText limitAiDocumentText(String source, int units) {
  final text = source.trim();
  if (text.isEmpty) throw AiDocumentError.empty;
  final retained = String.fromCharCodes(
    text.runes.take(aiDocumentMaxCharacters),
  );
  return (
    text: retained,
    units: units,
    omitted: text.runes.length - retained.runes.length,
  );
}

AiDocumentText _readOffice(File file, String extension) {
  final input = InputFileStream(file.path);
  try {
    final archive = ZipDecoder().decodeStream(input);
    var remainingXml = 32 * 1024 * 1024;
    XmlDocument loadXml(String name) {
      final entry = archive.findFile(name);
      if (entry == null || entry.size > remainingXml) {
        throw const FormatException('Invalid or oversized Office XML');
      }
      remainingXml -= entry.size;
      return XmlDocument.parse(utf8.decode(entry.content));
    }

    if (extension == 'docx') {
      final document = loadXml('word/document.xml');
      return limitAiDocumentText(
        _elements(document, 'p').map(_officeText).join('\n'),
        0,
      );
    }
    final isSpreadsheet = extension == 'xlsx';
    final root = isSpreadsheet ? 'xl' : 'ppt';
    final main = isSpreadsheet ? 'workbook.xml' : 'presentation.xml';
    final parts = _elements(
      loadXml('$root/$main'),
      isSpreadsheet ? 'sheet' : 'sldId',
    );
    final relationships = {
      for (final item in _elements(
        loadXml('$root/_rels/$main.rels'),
        'Relationship',
      ))
        if (item.getAttribute('TargetMode') != 'External')
          item.getAttribute('Id'): item.getAttribute('Target'),
    };
    final shared = archive.findFile('xl/sharedStrings.xml') == null
        ? const <String>[]
        : _elements(
            loadXml('xl/sharedStrings.xml'),
            'si',
          ).map(_officeText).toList();
    final sections = <String>[];
    for (final (index, part) in parts.indexed) {
      final id = part.attributes
          .firstWhere(
            (attribute) =>
                attribute.name.local == 'id' && attribute.name.prefix != null,
          )
          .value;
      final target = relationships[id];
      if (target == null) throw const FormatException('Missing Office part');
      final entryPath = Uri.parse('/$root/$main')
          .resolve(target)
          .path
          .substring(1);
      final content = loadXml(entryPath);
      final body = isSpreadsheet
          ? _elements(content, 'row')
                .map(
                  (row) => _elements(row, 'c')
                      .map((cell) {
                        final type = cell.getAttribute('t');
                        final value = _elements(
                          cell,
                          'v',
                        ).firstOrNull?.innerText;
                        if (type == 's' && value != null) {
                          return shared[int.parse(value)];
                        }
                        return type == 'inlineStr'
                            ? _officeText(cell)
                            : value ?? '';
                      })
                      .join('\t'),
                )
                .join('\n')
          : _elements(content, 'p').map(_officeText).join('\n');
      if (body.trim().isEmpty) continue;
      final label = isSpreadsheet
          ? part.getAttribute('name') ?? 'Sheet ${index + 1}'
          : 'Slide ${index + 1}';
      sections.add('## $label\n$body');
    }
    return limitAiDocumentText(sections.join('\n\n'), parts.length);
  } finally {
    input.closeSync();
  }
}

Iterable<XmlElement> _elements(XmlNode node, String localName) => node
    .descendants
    .whereType<XmlElement>()
    .where((element) => element.name.local == localName);

String _officeText(XmlNode node) =>
    _elements(node, 't').map((element) => element.innerText).join();

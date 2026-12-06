import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_document_text.dart';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('ai_documents'));
  tearDown(() => directory.deleteSync(recursive: true));

  Future<AiDocumentText> readOffice(String name, Map<String, String> xml) {
    final archive = Archive();
    for (final part in xml.entries) {
      final bytes = utf8.encode(part.value);
      archive.addFile(ArchiveFile(part.key, bytes.length, bytes));
    }
    final file = File('${directory.path}/$name')
      ..writeAsBytesSync(ZipEncoder().encode(archive));
    return readAiDocumentText(file.path, name);
  }

  test('UTF-8 保留完整字符并报告截断数量', () async {
    final file = File('${directory.path}/sample.md')
      ..writeAsStringSync('😀' * (aiDocumentMaxCharacters + 3));
    final result = await readAiDocumentText(file.path, 'sample.md');
    expect(result.text.runes.length, aiDocumentMaxCharacters);
    expect(result.omitted, 3);
  });

  test('拒绝空文件、旧版 Office 和超大文件', () async {
    final file = File('${directory.path}/sample')..writeAsStringSync('');
    await expectLater(
      readAiDocumentText(file.path, 'sample.txt'),
      throwsA(AiDocumentError.empty),
    );
    for (final extension in ['doc', 'xls', 'ppt']) {
      await expectLater(
        readAiDocumentText(file.path, 'sample.$extension'),
        throwsA(AiDocumentError.legacyFormat),
      );
    }
    file.openSync(mode: FileMode.write)
      ..truncateSync(aiDocumentMaxBytes + 1)
      ..closeSync();
    await expectLater(
      readAiDocumentText(file.path, 'sample.txt'),
      throwsA(AiDocumentError.tooLarge),
    );
  });

  test('从 DOCX 抽取段落', () async {
    final result = await readOffice('sample.docx', {
      'word/document.xml':
          '<document><p><t>Hello</t></p><p><t>World</t></p></document>',
    });
    expect(result.text, 'Hello\nWorld');
  });

  test('从 XLSX 抽取工作表名称、共享字符串及单元格', () async {
    final result = await readOffice('sample.xlsx', {
      'xl/workbook.xml': '<workbook xmlns:r="urn:rels"><sheet name="Scores" r:id="s"/></workbook>',
      'xl/_rels/workbook.xml.rels': '<Relationships><Relationship Id="s" Target="worksheets/sheet1.xml"/></Relationships>',
      'xl/sharedStrings.xml': '<sst><si><t>Name</t></si></sst>',
      'xl/worksheets/sheet1.xml': '<worksheet><row><c t="s"><v>0</v></c><c><v>89</v></c></row></worksheet>',
    });
    expect(result.text, '## Scores\nName\t89');
    expect(result.units, 1);
  });

  test('按演示文稿关系抽取 PPTX 页面', () async {
    final result = await readOffice('sample.pptx', {
      'ppt/presentation.xml': '<presentation xmlns:r="urn:rels"><sldId id="100" r:id="s"/></presentation>',
      'ppt/_rels/presentation.xml.rels': '<Relationships><Relationship Id="s" Target="slides/slide3.xml"/></Relationships>',
      'ppt/slides/slide3.xml': '<slide><p><t>Title</t></p></slide>',
    });
    expect(result.text, '## Slide 1\nTitle');
    expect(result.units, 1);
  });

  test('文件附件连同内容和截断数量完成 JSON 往返，并包装为用户消息', () {
    const attachment = AiImageAttachment(
      id: 'file',
      path: '',
      mimeType: '',
      name: 'sample.txt',
      sizeBytes: 12,
      documentText: 'hello',
      omittedCharacters: 2,
    );
    final restored = AiImageAttachment.fromJson(attachment.toJson());
    expect(restored, attachment);
    final message = AiConversationMessage(
      role: AiConversationRole.user,
      text: 'summarize',
      attachments: [restored],
    );
    expect(
      message.userContent,
      'summarize\n\n'
      '--- BEGIN ATTACHED FILE "sample.txt" ---\nhello\n'
      '--- END ATTACHED FILE "sample.txt" ---',
    );
  });

  test('PDF 抽文字，扫描页按模型能力提示或渲染', () async {
    final file = File('${directory.path}/text.pdf')
      ..writeAsBytesSync(_pdf('BT /F1 14 Tf 10 20 Td (Hello PDF) Tj ET'));
    final text = await readAiPdf(file.path, supportsVision: false);
    expect(text.content.text, 'Hello PDF');
    expect(text.content.units, 1);
    expect(text.images, isEmpty);

    final scanned = File('${directory.path}/scan.pdf')
      ..writeAsBytesSync(_pdf('0 0 0 rg 10 10 60 60 re f'));
    await expectLater(
      readAiPdf(scanned.path, supportsVision: false),
      throwsA(AiDocumentError.scannedRequiresVision),
    );
    final rendered = await readAiPdf(scanned.path, supportsVision: true);
    expect(rendered.content.units, 1);
    expect(rendered.content.text, isEmpty);
    expect(base64Decode(rendered.images.single).take(2), [255, 216]);
  });
}

List<int> _pdf(String stream) {
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    ('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 100 100] '
        '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>'),
    '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  final pdf = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (index, object) in objects.indexed) {
    offsets.add(pdf.length);
    pdf.write('${index + 1} 0 obj\n$object\nendobj\n');
  }
  final xref = pdf.length;
  pdf.write('xref\n0 6\n0000000000 65535 f \n');
  for (final offset in offsets) {
    pdf.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  pdf.write('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return ascii.encode(pdf.toString());
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/ai/ai_shared_import.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';

void main() {
  test('解析系统分享文本、文件与接收错误计数', () {
    final payload = SystemSharePayload.tryFromMap({
      'text': ' 明天下午三点开会 ',
      'files': [
        {
          'path': '/cache/share.bin',
          'mimeType': 'application/pdf',
          'name': '通知.pdf',
          'sizeBytes': 2048,
        },
      ],
      'failedCount': 1,
      'tooLargeCount': 2,
      'excessCount': 1,
    });

    expect(payload, isNotNull);
    expect(payload!.text, '明天下午三点开会');
    expect(payload.files, hasLength(1));
    expect(payload.files.single.name, '通知.pdf');
    expect(payload.files.single.sizeBytes, 2048);
    expect(payload.failedCount, 1);
    expect(payload.tooLargeCount, 2);
    expect(payload.excessCount, 1);
    expect(payload.hasContent, isTrue);
  });

  test('分享导入状态跟踪文字消费与文件解析结果', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(aiSharedImportProvider.notifier);
    final id = notifier.start(
      const SystemSharePayload(
        text: '分享文本',
        files: [
          SystemSharedFile(
            path: '/cache/a.pdf',
            mimeType: 'application/pdf',
            name: 'a.pdf',
            sizeBytes: 10,
          ),
        ],
      ),
    );

    var state = container.read(aiSharedImportProvider);
    expect(state?.id, id);
    expect(state?.isImporting, isTrue);

    notifier.completeItem(id, 'file-0');
    state = container.read(aiSharedImportProvider);
    expect(state?.isImporting, isFalse);
    expect(state?.items.single.status, AiSharedImportItemStatus.ready);

    notifier.failItem(id, 'file-0', AiSharedImportFailure.unsupported);
    state = container.read(aiSharedImportProvider);
    expect(state?.items.single.status, AiSharedImportItemStatus.failed);
    expect(state?.items.single.failure, AiSharedImportFailure.unsupported);
  });
}

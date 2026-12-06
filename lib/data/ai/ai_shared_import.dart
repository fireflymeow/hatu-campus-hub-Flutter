import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/native_bridge.dart';
import 'ai_assistant_controller.dart';
import 'ai_assistant_models.dart';
import 'ai_conversation_models.dart';
import 'ai_document_text.dart';
import 'ai_providers.dart';

enum AiSharedImportItemStatus { importing, ready, failed }

enum AiSharedImportFailure {
  tooMany,
  tooLarge,
  legacyFormat,
  unsupported,
  empty,
  scannedRequiresVision,
  visionRequired,
  readFailed,
}

@immutable
class AiSharedImportItem {
  const AiSharedImportItem({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.status,
    this.failure,
  });

  final String id;
  final String name;
  final String mimeType;
  final int sizeBytes;
  final AiSharedImportItemStatus status;
  final AiSharedImportFailure? failure;

  bool get isImage => mimeType.trim().toLowerCase().startsWith('image/');

  AiSharedImportItem copyWith({
    AiSharedImportItemStatus? status,
    AiSharedImportFailure? failure,
  }) => AiSharedImportItem(
    id: id,
    name: name,
    mimeType: mimeType,
    sizeBytes: sizeBytes,
    status: status ?? this.status,
    failure: failure ?? this.failure,
  );

  @override
  bool operator ==(Object other) =>
      other is AiSharedImportItem &&
      other.id == id &&
      other.name == name &&
      other.mimeType == mimeType &&
      other.sizeBytes == sizeBytes &&
      other.status == status &&
      other.failure == failure;

  @override
  int get hashCode =>
      Object.hash(id, name, mimeType, sizeBytes, status, failure);
}

@immutable
class AiSharedImportState {
  const AiSharedImportState({
    required this.id,
    required this.text,
    required this.items,
    this.failedCount = 0,
    this.tooLargeCount = 0,
    this.excessCount = 0,
  });

  final String id;
  final String text;
  final List<AiSharedImportItem> items;
  final int failedCount;
  final int tooLargeCount;
  final int excessCount;

  bool get isImporting =>
      items.any((item) => item.status == AiSharedImportItemStatus.importing);

  bool get hasContent =>
      text.trim().isNotEmpty ||
      items.isNotEmpty ||
      failedCount > 0 ||
      tooLargeCount > 0 ||
      excessCount > 0;

  AiSharedImportState copyWith({List<AiSharedImportItem>? items}) =>
      AiSharedImportState(
        id: id,
        text: text,
        items: items ?? this.items,
        failedCount: failedCount,
        tooLargeCount: tooLargeCount,
        excessCount: excessCount,
      );

  @override
  bool operator ==(Object other) =>
      other is AiSharedImportState &&
      other.id == id &&
      other.text == text &&
      listEquals(other.items, items) &&
      other.failedCount == failedCount &&
      other.tooLargeCount == tooLargeCount &&
      other.excessCount == excessCount;

  @override
  int get hashCode =>
      Object.hash(id, text, Object.hashAll(items), failedCount, tooLargeCount);
}

class AiSharedImportController extends Notifier<AiSharedImportState?> {
  var _sequence = 0;

  @override
  AiSharedImportState? build() => null;

  String start(SystemSharePayload payload) {
    _sequence += 1;
    final id = 'system-share-$_sequence';
    state = AiSharedImportState(
      id: id,
      text: payload.text.trim(),
      items: List.unmodifiable([
        for (var index = 0; index < payload.files.length; index++)
          AiSharedImportItem(
            id: 'file-$index',
            name: payload.files[index].name,
            mimeType: payload.files[index].mimeType,
            sizeBytes: payload.files[index].sizeBytes,
            status: AiSharedImportItemStatus.importing,
          ),
      ]),
      failedCount: payload.failedCount,
      tooLargeCount: payload.tooLargeCount,
      excessCount: payload.excessCount,
    );
    return id;
  }

  void completeItem(String id, String itemId) {
    _updateItem(id, itemId, status: AiSharedImportItemStatus.ready);
  }

  void failItem(String id, String itemId, AiSharedImportFailure failure) {
    _updateItem(
      id,
      itemId,
      status: AiSharedImportItemStatus.failed,
      failure: failure,
    );
  }

  void failAll(String id, AiSharedImportFailure failure) {
    final current = state;
    if (current == null || current.id != id) return;
    state = current.copyWith(
      items: [
        for (final item in current.items)
          item.status == AiSharedImportItemStatus.importing
              ? item.copyWith(
                  status: AiSharedImportItemStatus.failed,
                  failure: failure,
                )
              : item,
      ],
    );
  }

  void clear([String? id]) {
    final current = state;
    if (current == null) return;
    if (id != null && current.id != id) return;
    state = null;
  }

  void _updateItem(
    String id,
    String itemId, {
    required AiSharedImportItemStatus status,
    AiSharedImportFailure? failure,
  }) {
    final current = state;
    if (current == null || current.id != id) return;
    state = current.copyWith(
      items: [
        for (final item in current.items)
          item.id == itemId
              ? item.copyWith(status: status, failure: failure)
              : item,
      ],
    );
  }
}

final aiSharedImportProvider =
    NotifierProvider<AiSharedImportController, AiSharedImportState?>(
      AiSharedImportController.new,
    );

bool _systemShareConnected = false;

Future<void> connectAiSystemShare(ProviderContainer container) async {
  if (_systemShareConnected ||
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android) {
    return;
  }
  _systemShareConnected = true;
  NativeBridge.systemShareEvents.listen((payload) {
    unawaited(acceptAiSystemShare(container, payload));
  });
  await NativeBridge.markSystemShareReady();
}

Future<void> acceptAiSystemShare(
  ProviderContainer container,
  SystemSharePayload payload,
) async {
  if (!payload.hasContent) return;
  final shared = container.read(aiSharedImportProvider.notifier);
  final shareId = shared.start(payload);
  container
      .read(aiOverlayControllerProvider.notifier)
      .openHalfScreen(source: AiEntrySource.systemShare);
  if (payload.files.isEmpty) return;

  bool active() => container.read(aiSharedImportProvider)?.id == shareId;

  try {
    await container.read(aiAssistantControllerProvider.future);
    final settings = await container.read(aiSettingsProvider.future);
    final supportsVision = settings.activeModel?.supportsVision == true;
    for (var index = 0; index < payload.files.length; index++) {
      if (!active()) return;
      final file = payload.files[index];
      final itemId = 'file-$index';
      final attachmentId = '$shareId-$itemId';
      var keepFile = false;
      try {
        final pending =
            container
                .read(aiAssistantControllerProvider)
                .value
                ?.pendingAttachments ??
            const <AiImageAttachment>[];
        if (pending.length >= aiDocumentMaxCount) {
          throw const _SharedImportException(AiSharedImportFailure.tooMany);
        }
        final attachment = await _attachmentForSharedFile(
          file,
          attachmentId: attachmentId,
          supportsVision: supportsVision,
        );
        if (!active()) return;
        container
            .read(aiAssistantControllerProvider.notifier)
            .addPendingAttachment(attachment);
        keepFile = file.isImage;
        container
            .read(aiSharedImportProvider.notifier)
            .completeItem(shareId, itemId);
      } on Object catch (error) {
        if (!active()) return;
        container
            .read(aiSharedImportProvider.notifier)
            .failItem(shareId, itemId, _sharedImportFailure(error));
      } finally {
        if (!keepFile) {
          try {
            await File(file.path).delete();
          } on FileSystemException {
            // 原生缓存清理会兜底移除临时文件。
          }
        }
      }
    }
  } on Object {
    if (active()) {
      container
          .read(aiSharedImportProvider.notifier)
          .failAll(shareId, AiSharedImportFailure.readFailed);
    }
  }
}

Future<AiImageAttachment> _attachmentForSharedFile(
  SystemSharedFile file, {
  required String attachmentId,
  required bool supportsVision,
}) async {
  if (file.isImage) {
    if (!supportsVision) {
      throw const _SharedImportException(AiSharedImportFailure.visionRequired);
    }
    return AiImageAttachment(
      id: attachmentId,
      path: file.path,
      mimeType: file.mimeType,
      name: file.name,
      sizeBytes: file.sizeBytes,
    );
  }
  final parseName = _sharedFileParseName(file);
  final result =
      file.mimeType.trim().toLowerCase() == 'application/pdf' ||
          parseName.toLowerCase().endsWith('.pdf')
      ? await readAiPdf(file.path, supportsVision: supportsVision)
      : (
          content: await readAiDocumentText(file.path, parseName),
          images: const <String>[],
        );
  return AiImageAttachment(
    id: attachmentId,
    path: '',
    mimeType: '',
    name: file.name,
    sizeBytes: file.sizeBytes,
    documentText: result.content.text,
    documentUnits: result.content.units,
    omittedCharacters: result.content.omitted,
    scannedPages: result.images,
  );
}

String _sharedFileParseName(SystemSharedFile file) {
  final name = file.name.trim();
  final extension = switch (file.mimeType.trim().toLowerCase()) {
    'application/pdf' => 'pdf',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document' =>
      'docx',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' =>
      'xlsx',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation' =>
      'pptx',
    'application/msword' => 'doc',
    'application/vnd.ms-excel' => 'xls',
    'application/vnd.ms-powerpoint' => 'ppt',
    'application/json' => 'json',
    'text/csv' => 'csv',
    'text/html' => 'html',
    'text/markdown' => 'md',
    final mime when mime.startsWith('text/') => 'txt',
    _ => '',
  };
  if (extension.isEmpty || name.toLowerCase().endsWith('.$extension')) {
    return name;
  }
  return '$name.$extension';
}

AiSharedImportFailure _sharedImportFailure(Object error) {
  if (error is _SharedImportException) return error.failure;
  return switch (error) {
    AiDocumentError.legacyFormat => AiSharedImportFailure.legacyFormat,
    AiDocumentError.unsupported => AiSharedImportFailure.unsupported,
    AiDocumentError.empty => AiSharedImportFailure.empty,
    AiDocumentError.tooLarge => AiSharedImportFailure.tooLarge,
    AiDocumentError.scannedRequiresVision =>
      AiSharedImportFailure.scannedRequiresVision,
    _ => AiSharedImportFailure.readFailed,
  };
}

class _SharedImportException implements Exception {
  const _SharedImportException(this.failure);

  final AiSharedImportFailure failure;
}

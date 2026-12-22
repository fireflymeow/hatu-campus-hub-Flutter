import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_models.dart';
import 'package:hatucampushub/data/ai/ai_provider_presets.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/ai/ai_shared_import.dart';
import 'package:hatucampushub/data/core/native_bridge.dart';
import 'package:hatucampushub/data/ai/ai_document_text.dart';
import 'package:hatucampushub/views/ai/ai_document_tile.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/views/ai/ai_persona_memory_sheet.dart';
import 'package:prism_ui/prism_ui.dart';

const int _maxAiImageBytes = 8 * 1024 * 1024;
const double _slideCancelThresholdDy = -56.0;
const double _slideEditThresholdDx = 64.0;
const Duration _finalSpeechTimeout = Duration(milliseconds: 2500);

enum _VoiceDragZone { send, cancel, editText }

class _UploadingAttachment {
  const _UploadingAttachment({
    required this.id,
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.isImage,
    required this.progress,
    required this.sessionId,
    this.failed = false,
  });

  final String id;
  final String name;
  final String path;
  final int sizeBytes;
  final bool isImage;
  final double progress;
  final String? sessionId;
  final bool failed;

  _UploadingAttachment copyWith({double? progress, bool? failed}) =>
      _UploadingAttachment(
        id: id,
        name: name,
        path: path,
        sizeBytes: sizeBytes,
        isImage: isImage,
        progress: progress ?? this.progress,
        sessionId: sessionId,
        failed: failed ?? this.failed,
      );
}

/// 豆包式多模态输入栏（键盘输入 + 识图附件 + 按住说话三区手势）。
class AiComposerBar extends ConsumerStatefulWidget {
  const AiComposerBar({
    super.key,
    required this.compact,
    required this.onOpenAiSettings,
    this.autofocus = false,
    this.initialText = '',
    this.onSubmitText,
    this.submitBusy = false,
    this.inputPlaceholder,
    this.floating = false,
  });

  final bool compact;
  final bool autofocus;
  final String initialText;
  final ValueChanged<String>? onSubmitText;
  final bool submitBusy;
  final String? inputPlaceholder;
  final bool floating;
  final VoidCallback onOpenAiSettings;

  @override
  ConsumerState<AiComposerBar> createState() => _AiComposerBarState();
}

class _AiComposerBarState extends ConsumerState<AiComposerBar>
    with SingleTickerProviderStateMixin {
  late final _textController = TextEditingController(text: widget.initialText);
  final _focusNode = FocusNode();

  late final AnimationController _waveController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late bool _voiceMode =
      widget.onSubmitText != null && widget.initialText.isEmpty;
  bool _menuOpen = false;
  bool _pickingImage = false;
  bool _savingModelOption = false;
  bool _isHoldingVoice = false;
  bool _isDictating = false;
  bool _voiceSessionActive = false;
  bool _awaitingFinalVoice = false;
  int _voiceSessionSeq = 0;
  int _dictationSeconds = 0;
  Timer? _dictationTimer;
  int? _activePointer;
  Offset _originPosition = Offset.zero;
  Offset _dragOffset = Offset.zero;
  double _rms = 0.0;
  String _partialText = '';
  String _finalText = '';
  String? _consumingSharedTextId;
  StreamSubscription<AiSpeechEvent>? _speechSub;
  Timer? _finalTimeoutTimer;
  final List<_UploadingAttachment> _uploadingAttachments = [];

  _VoiceDragZone get _currentZone {
    if (_dragOffset.dy < _slideCancelThresholdDy) {
      return _VoiceDragZone.cancel;
    }
    if (_dragOffset.dx > _slideEditThresholdDx) {
      return _VoiceDragZone.editText;
    }
    return _VoiceDragZone.send;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWaveTicker();
  }

  @override
  void dispose() {
    if (_uploadingAttachments.isNotEmpty) {
      final remaining = List<_UploadingAttachment>.of(_uploadingAttachments);
      _uploadingAttachments.clear();
      for (final item in remaining) {
        if (item.failed) {
          unawaited(_deleteTempFileSafely(item.path));
        }
      }
    }
    _dictationTimer?.cancel();
    _dictationTimer = null;
    _finalTimeoutTimer?.cancel();
    _finalTimeoutTimer = null;
    unawaited(_speechSub?.cancel());
    _speechSub = null;
    if (_voiceSessionActive ||
        _isHoldingVoice ||
        _isDictating ||
        _awaitingFinalVoice) {
      unawaited(NativeBridge.cancelSpeechRecognition());
    }
    _waveController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _syncWaveTicker() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final reduceMotion = context.disableAnimations;
    final shouldRun =
        (_isHoldingVoice || _isDictating) && tickerEnabled && !reduceMotion;
    if (shouldRun) {
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    } else if (_waveController.isAnimating) {
      _waveController.stop();
    }
  }

  Future<void> _teardownSpeechSub() async {
    _finalTimeoutTimer?.cancel();
    _finalTimeoutTimer = null;
    final sub = _speechSub;
    _speechSub = null;
    if (sub != null) {
      await sub.cancel();
    }
  }

  Future<void> _deleteTempFileSafely(String path) async {
    if (path.isEmpty) return;
    try {
      await File(path).delete();
    } on FileSystemException {
      // 忽略已清理或原生生命周期已删除的临时文件。
    }
  }

  void _removeUploadingAttachment(String uploadId) {
    final idx = _uploadingAttachments.indexWhere((e) => e.id == uploadId);
    if (idx < 0) return;
    final removed = _uploadingAttachments[idx];
    setState(() {
      _uploadingAttachments.removeAt(idx);
    });
    if (removed.failed) {
      unawaited(_deleteTempFileSafely(removed.path));
    }
  }

  void _retryUploadingAttachment(String uploadId) {
    final idx = _uploadingAttachments.indexWhere((e) => e.id == uploadId);
    if (idx < 0) return;
    final current = _uploadingAttachments[idx];
    if (!current.failed) return;
    final currentSessionId = ref
        .read(aiAssistantControllerProvider)
        .value
        ?.currentSession
        .id;
    if (currentSessionId != current.sessionId) {
      setState(() {
        _uploadingAttachments.removeAt(idx);
      });
      unawaited(_deleteTempFileSafely(current.path));
      return;
    }
    setState(() {
      _uploadingAttachments[idx] = current.copyWith(
        progress: 0.45,
        failed: false,
      );
    });
    unawaited(
      _processPickedDocument(
        (path: current.path, name: current.name, sizeBytes: current.sizeBytes),
        uploadId: current.id,
        sessionId: current.sessionId,
        supportsVision:
            ref.read(aiSettingsProvider).value?.activeModel?.supportsVision ==
            true,
      ),
    );
  }

  Future<void> _processPickedDocument(
    ({String path, String name, int sizeBytes}) file, {
    required String uploadId,
    required String? sessionId,
    required bool supportsVision,
  }) async {
    final controller = ref.read(aiAssistantControllerProvider.notifier);
    final l10n = context.l10n;
    if (mounted) {
      final idx = _uploadingAttachments.indexWhere((e) => e.id == uploadId);
      if (idx >= 0 &&
          (_uploadingAttachments[idx].progress != 0.45 ||
              _uploadingAttachments[idx].failed)) {
        setState(() {
          _uploadingAttachments[idx] = _uploadingAttachments[idx].copyWith(
            progress: 0.45,
            failed: false,
          );
        });
      }
    }
    try {
      final result = file.name.toLowerCase().endsWith('.pdf')
          ? await readAiPdf(file.path, supportsVision: supportsVision)
          : (
              content: await readAiDocumentText(file.path, file.name),
              images: const <String>[],
            );
      final stillTracked = _uploadingAttachments.any((e) => e.id == uploadId);
      if (!mounted ||
          !stillTracked ||
          ref.read(aiAssistantControllerProvider).value?.currentSession.id !=
              sessionId) {
        if (mounted && stillTracked) {
          setState(() {
            _uploadingAttachments.removeWhere((e) => e.id == uploadId);
          });
        }
        await _deleteTempFileSafely(file.path);
        return;
      }
      setState(() {
        _uploadingAttachments.removeWhere((e) => e.id == uploadId);
      });
      controller.addPendingAttachment(
        AiImageAttachment(
          id: file.path.split(Platform.pathSeparator).last,
          path: '',
          mimeType: '',
          name: file.name,
          sizeBytes: file.sizeBytes,
          documentText: result.content.text,
          documentUnits: result.content.units,
          omittedCharacters: result.content.omitted,
          scannedPages: result.images,
        ),
      );
      await _deleteTempFileSafely(file.path);
    } on Object catch (error) {
      final stillTracked = _uploadingAttachments.any((e) => e.id == uploadId);
      if (!mounted ||
          !stillTracked ||
          ref.read(aiAssistantControllerProvider).value?.currentSession.id !=
              sessionId) {
        if (mounted && stillTracked) {
          setState(() {
            _uploadingAttachments.removeWhere((e) => e.id == uploadId);
          });
        }
        await _deleteTempFileSafely(file.path);
        return;
      }
      final retryable =
          error != AiDocumentError.legacyFormat &&
          error != AiDocumentError.unsupported &&
          error != AiDocumentError.empty &&
          error != AiDocumentError.tooLarge &&
          error != AiDocumentError.scannedRequiresVision;
      final message = switch (error) {
        AiDocumentError.legacyFormat => l10n.aiFileLegacy,
        AiDocumentError.unsupported => l10n.aiFileUnsupported,
        AiDocumentError.empty => l10n.aiFileEmpty,
        AiDocumentError.tooLarge => l10n.aiFileTooLarge,
        AiDocumentError.scannedRequiresVision => l10n.aiFileScanRequiresVision,
        _ => l10n.aiFileReadFailed,
      };
      setState(() {
        if (retryable) {
          final idx = _uploadingAttachments.indexWhere((e) => e.id == uploadId);
          if (idx >= 0) {
            _uploadingAttachments[idx] = _uploadingAttachments[idx].copyWith(
              failed: true,
            );
          }
        } else {
          _uploadingAttachments.removeWhere((e) => e.id == uploadId);
        }
      });
      if (!retryable) {
        await _deleteTempFileSafely(file.path);
      }
      if (!mounted) return;
      showAppToast(
        context,
        l10n.aiFileError(file.name, message),
        level: BannerLevel.warning,
      );
    }
  }

  Future<void> _pickFiles() async {
    if (_pickingImage) return;
    final sessionId = ref
        .read(aiAssistantControllerProvider)
        .value
        ?.currentSession
        .id;
    final supportsVision =
        ref.read(aiSettingsProvider).value?.activeModel?.supportsVision == true;
    final l10n = context.l10n;
    setState(() => _pickingImage = true);
    var picked = const <({String path, String name, int sizeBytes})>[];
    try {
      picked = await NativeBridge.pickAiFiles();
      if (!mounted) {
        for (final file in picked) {
          await _deleteTempFileSafely(file.path);
        }
        return;
      }
      final pending =
          ref.read(aiAssistantControllerProvider).value?.pendingAttachments ??
          const <AiImageAttachment>[];
      if (picked.length + pending.where((entry) => entry.isDocument).length >
          aiDocumentMaxCount) {
        for (final file in picked) {
          await _deleteTempFileSafely(file.path);
        }
        if (!mounted) return;
        showAppToast(context, l10n.aiFileTooMany, level: BannerLevel.warning);
        return;
      }
      for (var i = 0; i < picked.length; i++) {
        final file = picked[i];
        if (!mounted ||
            ref.read(aiAssistantControllerProvider).value?.currentSession.id !=
                sessionId) {
          for (final remaining in picked.skip(i)) {
            await _deleteTempFileSafely(remaining.path);
          }
          break;
        }
        final uploadId =
            'upload-${DateTime.now().microsecondsSinceEpoch}-${file.name.hashCode.toUnsigned(16)}';
        setState(() {
          _uploadingAttachments.add(
            _UploadingAttachment(
              id: uploadId,
              name: file.name,
              path: file.path,
              sizeBytes: file.sizeBytes,
              isImage: false,
              progress: 0.25,
              sessionId: sessionId,
            ),
          );
        });
        await _processPickedDocument(
          file,
          uploadId: uploadId,
          sessionId: sessionId,
          supportsVision: supportsVision,
        );
      }
    } on PlatformException catch (error) {
      if (!mounted) return;
      final message = switch (error.code) {
        'too_many_files' => l10n.aiFileTooMany,
        'file_too_large' => l10n.aiFileTooLarge,
        _ => l10n.aiFileReadFailed,
      };
      showAppToast(context, message, level: BannerLevel.warning);
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _pickImage() async {
    if (_pickingImage) return;
    final l10n = context.l10n;
    final model = ref.read(aiSettingsProvider).value?.activeModel;
    if (model?.supportsVision != true) {
      showAppToast(
        context,
        l10n.aiHubVisionNotSupported,
        level: BannerLevel.warning,
      );
      return;
    }

    setState(() => _pickingImage = true);
    try {
      final picked = await NativeBridge.pickAiImage();
      if (!mounted || picked == null) return;
      if (picked.sizeBytes > _maxAiImageBytes) {
        showAppToast(
          context,
          l10n.aiHubImageTooLarge,
          level: BannerLevel.warning,
        );
        return;
      }
      final nowMs = ref.read(aiAssistantClockProvider)().microsecondsSinceEpoch;
      final attachment = AiImageAttachment(
        id: 'att-$nowMs-${picked.name.hashCode.toUnsigned(16)}',
        path: picked.path,
        mimeType: picked.effectiveMimeType,
        name: picked.name,
        sizeBytes: picked.sizeBytes,
      );
      ref
          .read(aiAssistantControllerProvider.notifier)
          .addPendingAttachment(attachment);
    } on PlatformException catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        e.code == 'file_too_large'
            ? l10n.aiHubImageTooLarge
            : l10n.aiHubImageLoadFailed,
        level: e.code == 'file_too_large'
            ? BannerLevel.warning
            : BannerLevel.error,
      );
    } on Object {
      if (!mounted) return;
      showAppToast(
        context,
        l10n.aiHubImageLoadFailed,
        level: BannerLevel.error,
      );
    } finally {
      if (mounted) {
        setState(() => _pickingImage = false);
      }
    }
  }

  void _sendCurrentMessage() {
    final text = _textController.text.trim();
    if (widget.onSubmitText != null) {
      if (text.isEmpty || widget.submitBusy) return;
      _textController.clear();
      _submitText(text);
      return;
    }
    if (_pickingImage) return;
    if (ref.read(aiSharedImportProvider)?.isImporting == true) return;
    final attachments =
        ref.read(aiAssistantControllerProvider).value?.pendingAttachments ??
        const <AiImageAttachment>[];
    if (text.isEmpty && attachments.isEmpty) return;
    if (attachments.any((file) => file.scannedPages.isNotEmpty) &&
        ref.read(aiSettingsProvider).value?.activeModel?.supportsVision !=
            true) {
      showAppToast(
        context,
        context.l10n.aiFileScanRequiresVision,
        level: BannerLevel.warning,
      );
      return;
    }
    _textController.clear();
    ref.read(aiSharedImportProvider.notifier).clear();
    _submitText(text);
  }

  void _submitText(String text) {
    final submit = widget.onSubmitText;
    if (submit != null) {
      submit(text);
      return;
    }
    unawaited(
      ref
          .read(aiAssistantControllerProvider.notifier)
          .sendMessage(text, userAuthored: true),
    );
  }

  void _handlePointerDown(PointerDownEvent event, bool isGenerating) {
    if (widget.submitBusy ||
        isGenerating ||
        _isHoldingVoice ||
        _awaitingFinalVoice ||
        _activePointer != null) {
      return;
    }
    _activePointer = event.pointer;
    _originPosition = event.position;
    setState(() {
      _isHoldingVoice = true;
      _dragOffset = Offset.zero;
      _rms = 0.0;
      _partialText = '';
      _finalText = '';
    });
    _syncWaveTicker();
    final seq = ++_voiceSessionSeq;
    unawaited(_beginNativeSpeechSession(seq));
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!_isHoldingVoice || event.pointer != _activePointer) return;
    final nextOffset = event.position - _originPosition;
    if ((nextOffset - _dragOffset).distanceSquared < 1.0) return;
    setState(() => _dragOffset = nextOffset);
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (!_isHoldingVoice) return;
    _finishVoiceHold();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (!_isHoldingVoice) return;
    _cancelVoiceOnPointerAbort();
  }

  void _stopDictationTimer() {
    _dictationTimer?.cancel();
    _dictationTimer = null;
  }

  void _startDictation() {
    if (widget.submitBusy ||
        _isDictating ||
        _isHoldingVoice ||
        _awaitingFinalVoice) {
      return;
    }
    unawaited(HapticFeedback.mediumImpact());
    _focusNode.unfocus();
    _stopDictationTimer();
    setState(() {
      _isDictating = true;
      _dictationSeconds = 0;
      _rms = 0.0;
      _partialText = '';
      _finalText = '';
    });
    _syncWaveTicker();
    _dictationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isDictating) {
        _stopDictationTimer();
        return;
      }
      setState(() => _dictationSeconds += 1);
    });
    final seq = ++_voiceSessionSeq;
    unawaited(_beginNativeSpeechSession(seq));
  }

  void _cancelDictation() {
    _voiceSessionSeq++;
    _voiceSessionActive = false;
    _stopDictationTimer();
    unawaited(_teardownSpeechSub());
    unawaited(NativeBridge.cancelSpeechRecognition());
    setState(() {
      _isDictating = false;
      _awaitingFinalVoice = false;
      _dictationSeconds = 0;
      _rms = 0.0;
      _partialText = '';
      _finalText = '';
    });
    _syncWaveTicker();
  }

  void _fillTextFromDictation(String recognized) {
    final trimmed = recognized.trim();
    if (trimmed.isNotEmpty) {
      final existing = _textController.text;
      final combined = existing.isEmpty ? trimmed : '$existing$trimmed';
      _textController.value = TextEditingValue(
        text: combined,
        selection: TextSelection.collapsed(offset: combined.length),
      );
      unawaited(HapticFeedback.selectionClick());
    } else {
      showAppToast(
        context,
        context.l10n.aiHubVoiceNoMatch,
        level: BannerLevel.info,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _confirmDictation() {
    if (!_isDictating) return;
    _stopDictationTimer();
    final readyText = (_finalText.isNotEmpty ? _finalText : _partialText)
        .trim();
    if (readyText.isNotEmpty || !_voiceSessionActive) {
      _voiceSessionSeq++;
      _voiceSessionActive = false;
      unawaited(_teardownSpeechSub());
      unawaited(NativeBridge.stopSpeechRecognition());
      setState(() {
        _isDictating = false;
        _awaitingFinalVoice = false;
        _dictationSeconds = 0;
        _rms = 0.0;
        _partialText = '';
        _finalText = '';
      });
      _syncWaveTicker();
      _fillTextFromDictation(readyText);
      return;
    }

    final awaitingSeq = _voiceSessionSeq;
    setState(() => _awaitingFinalVoice = true);
    unawaited(NativeBridge.stopSpeechRecognition());
    _finalTimeoutTimer?.cancel();
    _finalTimeoutTimer = Timer(_finalSpeechTimeout, () {
      if (!mounted || awaitingSeq != _voiceSessionSeq || !_awaitingFinalVoice) {
        return;
      }
      final fallback = _partialText.trim();
      _voiceSessionSeq++;
      _voiceSessionActive = false;
      unawaited(_teardownSpeechSub());
      setState(() {
        _isDictating = false;
        _awaitingFinalVoice = false;
        _dictationSeconds = 0;
        _rms = 0.0;
        _partialText = '';
        _finalText = '';
      });
      _syncWaveTicker();
      _fillTextFromDictation(fallback);
    });
  }

  Future<void> _beginNativeSpeechSession(int seq) async {
    final l10n = context.l10n;
    final granted = await NativeBridge.requestMicrophonePermission();
    if (!mounted || seq != _voiceSessionSeq) return;
    if (!_isHoldingVoice && !_isDictating) return;

    void abortVoice(String toastMessage) {
      _stopDictationTimer();
      setState(() {
        _isHoldingVoice = false;
        _isDictating = false;
        _awaitingFinalVoice = false;
        _voiceSessionActive = false;
        _dictationSeconds = 0;
        _activePointer = null;
        _dragOffset = Offset.zero;
      });
      _syncWaveTicker();
      showAppToast(context, toastMessage, level: BannerLevel.warning);
    }

    if (!granted) {
      abortVoice(
        '${l10n.aiHubVoiceMicDenied} · ${l10n.aiHubVoicePermissionTip}',
      );
      return;
    }

    await _teardownSpeechSub();
    if (!mounted ||
        seq != _voiceSessionSeq ||
        (!_isHoldingVoice && !_isDictating)) {
      return;
    }

    _speechSub = NativeBridge.speechEvents.listen(
      (event) => _handleSpeechEvent(seq, event),
    );

    bool started = false;
    try {
      started = await NativeBridge.startSpeechRecognition();
    } on PlatformException catch (e) {
      if (!mounted || seq != _voiceSessionSeq) return;
      await _teardownSpeechSub();
      if (!mounted) return;
      abortVoice(
        e.code == 'permission_denied'
            ? '${l10n.aiHubVoiceMicDenied} · ${l10n.aiHubVoicePermissionTip}'
            : l10n.aiHubVoiceUnavailable,
      );
      return;
    } on Object {
      if (!mounted || seq != _voiceSessionSeq) return;
      await _teardownSpeechSub();
      if (!mounted) return;
      abortVoice(l10n.aiHubVoiceUnavailable);
      return;
    }

    if (!mounted || seq != _voiceSessionSeq) {
      if (started) {
        unawaited(NativeBridge.cancelSpeechRecognition());
      }
      await _teardownSpeechSub();
      return;
    }

    if (!started) {
      await _teardownSpeechSub();
      if (!mounted) return;
      abortVoice(l10n.aiHubVoiceUnavailable);
      return;
    }

    _voiceSessionActive = true;
    if (!_isHoldingVoice && !_isDictating && !_awaitingFinalVoice) {
      _voiceSessionActive = false;
      unawaited(NativeBridge.cancelSpeechRecognition());
      await _teardownSpeechSub();
    }
  }

  void _handleSpeechEvent(int seq, AiSpeechEvent event) {
    if (!mounted || seq != _voiceSessionSeq) return;
    final l10n = context.l10n;

    switch (event.kind) {
      case AiSpeechEventKind.ready:
        break;
      case AiSpeechEventKind.rms:
        final nextRms = (event.rms ?? 0).clamp(0.0, 1.0);
        if ((nextRms - _rms).abs() >= 0.02) {
          setState(() => _rms = nextRms);
        }
      case AiSpeechEventKind.partial:
        final text = (event.text ?? '').trim();
        if (text.isNotEmpty && text != _partialText) {
          setState(() => _partialText = text);
        }
      case AiSpeechEventKind.finalResult:
        final text = (event.text ?? '').trim();
        final resolved = text.isNotEmpty ? text : _partialText.trim();
        _finalText = resolved;
        if (_awaitingFinalVoice) {
          final wasDictating = _isDictating;
          _voiceSessionSeq++;
          _voiceSessionActive = false;
          _stopDictationTimer();
          unawaited(_teardownSpeechSub());
          setState(() {
            _awaitingFinalVoice = false;
            _isHoldingVoice = false;
            _isDictating = false;
            _dictationSeconds = 0;
            _rms = 0.0;
            _partialText = '';
            _finalText = '';
            _dragOffset = Offset.zero;
          });
          _syncWaveTicker();
          if (wasDictating) {
            _fillTextFromDictation(resolved);
          } else if (resolved.isNotEmpty) {
            _submitText(resolved);
          } else {
            showAppToast(
              context,
              l10n.aiHubVoiceNoMatch,
              level: BannerLevel.info,
            );
          }
        } else if (text.isNotEmpty) {
          setState(() => _partialText = text);
        }
      case AiSpeechEventKind.error:
        final code = (event.errorCode ?? '').trim().toLowerCase();
        _voiceSessionSeq++;
        _voiceSessionActive = false;
        _activePointer = null;
        _stopDictationTimer();
        unawaited(_teardownSpeechSub());
        setState(() {
          _isHoldingVoice = false;
          _isDictating = false;
          _awaitingFinalVoice = false;
          _dictationSeconds = 0;
          _rms = 0.0;
          _partialText = '';
          _finalText = '';
          _dragOffset = Offset.zero;
        });
        _syncWaveTicker();
        final message = switch (code) {
          'no_match' || 'timeout' => l10n.aiHubVoiceNoMatch,
          'cancelled' => l10n.aiHubVoiceCancelled,
          'permission_denied' =>
            '${l10n.aiHubVoiceMicDenied} · ${l10n.aiHubVoicePermissionTip}',
          _ => l10n.aiHubVoiceUnavailable,
        };
        showAppToast(
          context,
          message,
          level: code == 'cancelled' ? BannerLevel.info : BannerLevel.warning,
        );
    }
  }

  void _finishVoiceHold() {
    final l10n = context.l10n;
    final zone = _currentZone;
    setState(() {
      _isHoldingVoice = false;
    });
    _syncWaveTicker();

    switch (zone) {
      case _VoiceDragZone.cancel:
        _voiceSessionSeq++;
        _voiceSessionActive = false;
        unawaited(_teardownSpeechSub());
        unawaited(NativeBridge.cancelSpeechRecognition());
        setState(() {
          _awaitingFinalVoice = false;
          _dragOffset = Offset.zero;
          _rms = 0.0;
          _partialText = '';
          _finalText = '';
        });
        showAppToast(
          context,
          l10n.aiHubVoiceCancelled,
          level: BannerLevel.info,
        );

      case _VoiceDragZone.editText:
        _voiceSessionSeq++;
        _voiceSessionActive = false;
        final recognized = (_finalText.isNotEmpty ? _finalText : _partialText)
            .trim();
        unawaited(_teardownSpeechSub());
        unawaited(NativeBridge.stopSpeechRecognition());
        if (recognized.isNotEmpty) {
          final existing = _textController.text;
          final combined = existing.isEmpty
              ? recognized
              : '$existing$recognized';
          _textController.value = TextEditingValue(
            text: combined,
            selection: TextSelection.collapsed(offset: combined.length),
          );
        }
        setState(() {
          _voiceMode = false;
          _awaitingFinalVoice = false;
          _dragOffset = Offset.zero;
          _rms = 0.0;
          _partialText = '';
          _finalText = '';
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _focusNode.requestFocus();
          }
        });

      case _VoiceDragZone.send:
        setState(() {
          _dragOffset = Offset.zero;
          _rms = 0.0;
        });
        if (!_voiceSessionActive) {
          _voiceSessionSeq++;
          unawaited(_teardownSpeechSub());
          setState(() {
            _partialText = '';
            _finalText = '';
          });
          return;
        }
        final readyFinal = _finalText.trim();
        if (readyFinal.isNotEmpty) {
          _voiceSessionSeq++;
          _voiceSessionActive = false;
          unawaited(_teardownSpeechSub());
          unawaited(NativeBridge.stopSpeechRecognition());
          setState(() {
            _partialText = '';
            _finalText = '';
          });
          _submitText(readyFinal);
          return;
        }

        final awaitingSeq = _voiceSessionSeq;
        setState(() => _awaitingFinalVoice = true);
        unawaited(NativeBridge.stopSpeechRecognition());
        _finalTimeoutTimer?.cancel();
        _finalTimeoutTimer = Timer(_finalSpeechTimeout, () {
          if (!mounted ||
              awaitingSeq != _voiceSessionSeq ||
              !_awaitingFinalVoice) {
            return;
          }
          final fallback = _partialText.trim();
          _voiceSessionSeq++;
          _voiceSessionActive = false;
          unawaited(_teardownSpeechSub());
          setState(() {
            _awaitingFinalVoice = false;
            _partialText = '';
            _finalText = '';
          });
          if (fallback.isNotEmpty) {
            _submitText(fallback);
          } else {
            showAppToast(
              context,
              l10n.aiHubVoiceNoMatch,
              level: BannerLevel.info,
            );
          }
        });
    }
  }

  void _cancelVoiceOnPointerAbort() {
    _voiceSessionSeq++;
    _voiceSessionActive = false;
    unawaited(_teardownSpeechSub());
    unawaited(NativeBridge.cancelSpeechRecognition());
    setState(() {
      _isHoldingVoice = false;
      _awaitingFinalVoice = false;
      _dragOffset = Offset.zero;
      _rms = 0.0;
      _partialText = '';
      _finalText = '';
    });
    _syncWaveTicker();
  }

  Future<void> _saveModelOption(
    Future<void> Function() update, {
    String? success,
  }) async {
    if (_savingModelOption || !mounted) return;
    setState(() => _savingModelOption = true);
    try {
      await update();
      if (mounted && success != null) showAppToast(context, success);
    } on Exception {
      if (mounted) {
        showAppToast(
          context,
          context.l10n.aiModelOptionSaveFailed,
          level: BannerLevel.error,
        );
      }
    } finally {
      if (mounted) setState(() => _savingModelOption = false);
    }
  }

  String _effortLabel(AppLocalizations l10n, AiReasoningEffort effort) =>
      switch (effort) {
        AiReasoningEffort.none => l10n.aiHubReasoningUnsupported,
        AiReasoningEffort.low => l10n.aiHubReasoningLow,
        AiReasoningEffort.medium => l10n.aiHubReasoningMedium,
        AiReasoningEffort.high => l10n.aiHubReasoningHigh,
      };

  Widget _buildOptions({required bool enabled}) {
    final l10n = context.l10n;
    final colors = context.colorScheme;
    return Stack(
      children: [
        if (_menuOpen)
          Align(
            alignment: Alignment.bottomCenter,
            child: IconButton.filled(
              key: const ValueKey('ai_composer_close_menu'),
              onPressed: () => sheetNavigatorOf(context).maybePop(),
              tooltip: l10n.uiClose,
              icon: const GlyphIcon(AppGlyphs.close, size: 18),
            ),
          ),
        PopupAnchor(
          key: const ValueKey('ai_composer_plus_menu'),
          bare: true,
          placement: PopupPlacement.belowPoint,
          targetBuilder: (open) => Align(
            alignment: Alignment.bottomCenter,
            child: IconButton(
              key: ValueKey(enabled),
              tooltip: l10n.aiComposerOptions,
              onPressed: enabled ? open : null,
              style: ButtonStyle.from(
                backgroundColor: colors.primary.withValues(alpha: 0.10),
              ),
              icon: GlyphIcon(AppGlyphs.add, size: 18, color: colors.primary),
            ),
          ),
          popupBuilder: (popupContext) {
            final route = ModalRoute.of(popupContext)!;
            if (!_menuOpen) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && route.isActive) {
                  setState(() => _menuOpen = true);
                }
              });
              unawaited(
                route.popped.then((_) {
                  if (mounted) {
                    setState(() {
                      _menuOpen = false;
                    });
                  }
                }),
              );
            }
            return _buildMenu();
          },
        ),
      ],
    );
  }

  Widget _buildMenu() {
    var page = 0;
    return StatefulBuilder(
      builder: (context, setPage) => Consumer(
        builder: (context, menuRef, _) {
          final l10n = context.l10n;
          final (isGenerating, personas, personaId) = menuRef.watch(
            aiAssistantControllerProvider.select(
              (state) => (
                state.value?.isGenerating ?? false,
                state.value?.personas ?? AiPersona.builtInPersonas,
                state.value?.selectedPersonaId ?? AiPersona.defaultPersonaId,
              ),
            ),
          );
          final settings = menuRef.watch(
            aiSettingsProvider.select((state) => state.value),
          );
          final active = settings?.activeModel;
          final providerId = settings?.activeProviderId;
          final activeProvider = settings?.activeProvider;
          final reasoningSupported =
              activeProvider != null &&
              aiProviderCapabilitiesOf(activeProvider).supportsReasoningEffort;
          final notifier = menuRef.read(aiSettingsProvider.notifier);
          final enabled = !isGenerating;
          return PopupMenu(
            maxVisibleItems: page == 0 ? 4 : 3,
            items: [
              if (page == 0) ...[
                PopupMenuItem(
                  label: l10n.aiComposerUploadFile,
                  glyph: HatuGlyphs.fileText,
                  onPressed: enabled && !_pickingImage
                      ? () => unawaited(_pickFiles())
                      : null,
                ),
                PopupMenuItem(
                  label: l10n.aiComposerUploadImage,
                  glyph: AppGlyphs.photos,
                  onPressed:
                      enabled &&
                          !_pickingImage &&
                          active?.supportsVision == true
                      ? () => unawaited(_pickImage())
                      : null,
                ),

                PopupMenuItem(
                  label: l10n.aiComposerSubmenu(l10n.aiComposerModels),
                  glyph: HatuGlyphs.bot,
                  keepsOpen: true,
                  onPressed: enabled ? () => setPage(() => page = 1) : null,
                ),
                PopupMenuItem(
                  label: l10n.aiComposerSubmenu(l10n.aiComposerPersonas),
                  glyph: HatuGlyphs.circleUserRound,
                  keepsOpen: true,
                  onPressed: enabled ? () => setPage(() => page = 2) : null,
                ),
              ] else
                PopupMenuItem(
                  label: page == 1
                      ? l10n.aiComposerModels
                      : l10n.aiComposerPersonas,
                  glyph: AppGlyphs.chevronBack,
                  keepsOpen: true,
                  onPressed: () => setPage(() => page = 0),
                ),
              if (page == 1) ...[
                for (final provider
                    in settings?.providers ?? const <AiProviderConfig>[])
                  for (final (index, model) in provider.models.indexed)
                    PopupMenuItem(
                      section: index == 0
                          ? PopupMenuSection(title: provider.name)
                          : null,
                      label: model.effectiveDisplayName,
                      subtitle: _modelCapabilitySubtitle(l10n, model),
                      checked:
                          provider.id == providerId &&
                          model.id == settings?.activeModelId,
                      onPressed: enabled
                          ? () => unawaited(
                              _saveModelOption(
                                () => notifier.selectActiveModel(
                                  provider.id,
                                  model.id,
                                ),
                                success: l10n.aiHubModelSwitchSuccess(
                                  model.effectiveDisplayName,
                                ),
                              ),
                            )
                          : null,
                    ),
                if (active != null &&
                    providerId != null &&
                    reasoningSupported &&
                    active.reasoningEffort != AiReasoningEffort.none)
                  for (final effort in [
                    AiReasoningEffort.low,
                    AiReasoningEffort.medium,
                    AiReasoningEffort.high,
                  ])
                    PopupMenuItem(
                      section: effort == AiReasoningEffort.low
                          ? PopupMenuSection(
                              title: l10n.aiHubReasoningEffortTooltip,
                            )
                          : null,
                      label: _effortLabel(l10n, effort),
                      checked: effort == active.reasoningEffort,
                      onPressed: enabled
                          ? () {
                              if (effort == active.reasoningEffort) {
                                return;
                              }
                              unawaited(
                                _saveModelOption(
                                  () => notifier.upsertModel(
                                    providerId,
                                    active.copyWith(reasoningEffort: effort),
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                PopupMenuItem(
                  section: const PopupMenuSection(),
                  glyph: AppGlyphs.settings,
                  label: l10n.aiHubOpenAiSettings,
                  onPressed: widget.onOpenAiSettings,
                ),
              ],
              if (page == 2) ...[
                for (final persona in personas)
                  PopupMenuItem(
                    label: persona.name,
                    checked: persona.id == personaId,
                    onPressed: enabled
                        ? () => unawaited(
                            _saveModelOption(
                              () => ref
                                  .read(aiAssistantControllerProvider.notifier)
                                  .selectPersona(persona.id),
                            ),
                          )
                        : null,
                  ),
                PopupMenuItem(
                  section: const PopupMenuSection(),
                  glyph: AppGlyphs.sliders,
                  label: l10n.aiHubPersonaMemoryTooltip,
                  onPressed: () =>
                      unawaited(showAiPersonaMemorySheet(this.context)),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String? _modelCapabilitySubtitle(AppLocalizations l10n, AiModelConfig model) {
    final badges = [
      if (model.supportsVision) l10n.aiHubModelVisionBadge,
      if (model.reasoningEffort != AiReasoningEffort.none &&
          aiProviderCapabilitiesOfPreset(model.providerId)
              .supportsReasoningEffort)
        l10n.aiHubModelReasoningBadge,
    ];
    return badges.isEmpty ? null : badges.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final standalone = widget.onSubmitText != null;
    if (!standalone) {
      ref.listen<String?>(
        aiAssistantControllerProvider.select(
          (state) => state.value?.currentSession.id,
        ),
        (prev, next) {
          if (prev != null &&
              next != null &&
              prev != next &&
              _uploadingAttachments.isNotEmpty) {
            final stale = List<_UploadingAttachment>.of(_uploadingAttachments);
            if (mounted) {
              setState(() {
                _uploadingAttachments.clear();
              });
            } else {
              _uploadingAttachments.clear();
            }
            for (final item in stale) {
              if (item.failed) {
                unawaited(_deleteTempFileSafely(item.path));
              }
            }
          }
        },
      );
    }
    final isGenerating =
        !standalone &&
        ref.watch(
          aiAssistantControllerProvider.select(
            (asyncState) => asyncState.value?.isGenerating ?? false,
          ),
        );
    final pendingAttachments = standalone
        ? const <AiImageAttachment>[]
        : ref.watch(
            aiAssistantControllerProvider.select(
              (asyncState) =>
                  asyncState.value?.pendingAttachments ??
                  const <AiImageAttachment>[],
            ),
          );
    final settings = standalone
        ? null
        : ref.watch(aiSettingsProvider.select((snapshot) => snapshot.value));
    final sharedImport = standalone ? null : ref.watch(aiSharedImportProvider);
    final shareImporting = sharedImport?.isImporting == true;
    if (!standalone &&
        sharedImport != null &&
        sharedImport.text.trim().isNotEmpty &&
        _consumingSharedTextId != sharedImport.id) {
      final sharedId = sharedImport.id;
      final sharedText = sharedImport.text.trim();
      _consumingSharedTextId = sharedId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = ref.read(aiSharedImportProvider);
        if (current == null || current.id != sharedId) return;
        final existing = _textController.text.trimRight();
        final merged = existing.isEmpty ? sharedText : '$existing\n$sharedText';
        setState(() {
          _voiceMode = false;
          _textController.value = TextEditingValue(
            text: merged,
            selection: TextSelection.collapsed(offset: merged.length),
          );
        });
      });
    }
    final canSwitchMode =
        !_isHoldingVoice && !_isDictating && !_awaitingFinalVoice;
    final hasAttachmentStrip =
        pendingAttachments.isNotEmpty || _uploadingAttachments.isNotEmpty;
    final hasDocInStrip =
        pendingAttachments.any((item) => item.isDocument) ||
        _uploadingAttachments.any((item) => !item.isImage);

    final personaName = standalone
        ? null
        : ref.watch(
            aiAssistantControllerProvider.select(
              (state) =>
                  state.value?.selectedPersona.name ??
                  AiPersona.defaultPersona.name,
            ),
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canSwitchMode && settings?.activeModel?.supportsTools == false)
          Padding(
            key: const ValueKey('ai_composer_tools_unavailable'),
            padding: EdgeInsets.fromLTRB(
              widget.compact ? 12 : 16,
              2,
              widget.compact ? 12 : 16,
              0,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                GlyphIcon(
                  AppGlyphs.info,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Text(
                    l10n.aiButlerToolsUnavailable,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        if (!_isDictating && (_isHoldingVoice || _awaitingFinalVoice))
          _VoiceRecordingStatusBanner(
            zone: _currentZone,
            rms: _rms,
            partialText: _partialText,
            awaitingFinal: _awaitingFinalVoice,
            waveAnimation: _waveController,
            compact: widget.compact,
          ),
        if (hasAttachmentStrip)
          SizedBox(
            height: hasDocInStrip
                ? MediaQuery.textScalerOf(context).scale(78).clamp(88.0, 180.0)
                : 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(
                widget.compact ? 10 : 14,
                8,
                widget.compact ? 10 : 14,
                0,
              ),
              itemCount:
                  _uploadingAttachments.length + pendingAttachments.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                if (index < _uploadingAttachments.length) {
                  final uploading = _uploadingAttachments[index];
                  if (!uploading.isImage) {
                    return AiDocumentTile(
                      key: ValueKey('uploading_att_${uploading.id}'),
                      attachment: AiImageAttachment(
                        id: uploading.id,
                        path: uploading.path,
                        mimeType: '',
                        name: uploading.name,
                        sizeBytes: uploading.sizeBytes,
                        documentText: '',
                      ),
                      uploadProgress: uploading.failed
                          ? null
                          : uploading.progress,
                      failed: uploading.failed,
                      onRetry: uploading.failed
                          ? () => _retryUploadingAttachment(uploading.id)
                          : null,
                      onRemove: () => _removeUploadingAttachment(uploading.id),
                    );
                  }
                  return _PendingAttachmentTile(
                    key: ValueKey('uploading_att_${uploading.id}'),
                    attachment: AiImageAttachment(
                      id: uploading.id,
                      path: uploading.path,
                      mimeType: 'image/jpeg',
                      name: uploading.name,
                      sizeBytes: uploading.sizeBytes,
                    ),
                    uploadProgress: uploading.progress,
                    onRemove: () => _removeUploadingAttachment(uploading.id),
                  );
                }
                final att =
                    pendingAttachments[index - _uploadingAttachments.length];
                if (att.isDocument) {
                  return AiDocumentTile(
                    attachment: att,
                    onRemove: () => ref
                        .read(aiAssistantControllerProvider.notifier)
                        .removePendingAttachment(att.id),
                  );
                }
                return _PendingAttachmentTile(
                  key: ValueKey('pending_att_${att.id}'),
                  attachment: att,
                  onRemove: () => ref
                      .read(aiAssistantControllerProvider.notifier)
                      .removePendingAttachment(att.id),
                );
              },
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: _ComposerSurface(
            floating: widget.floating,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: _isDictating
                  ? _ChatGptVoiceRecorderBar(
                      key: const ValueKey('ai_voice_recording_bar'),
                      seconds: _dictationSeconds,
                      rms: _rms,
                      partialText: _partialText,
                      awaitingFinal: _awaitingFinalVoice,
                      waveAnimation: _waveController,
                      onCancel: _cancelDictation,
                      onConfirm: _confirmDictation,
                    )
                  : Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (_voiceMode)
                          Positioned(
                            left: -8,
                            right: -8,
                            top: -6,
                            bottom: -4,
                            child: _VoiceHoldToTalkButton(
                              key: const ValueKey('ai_voice_hold_button'),
                              floating: widget.floating,
                              holding: _isHoldingVoice,
                              awaitingFinal: _awaitingFinalVoice,
                              disabled: isGenerating || _savingModelOption,
                              zone: _currentZone,
                              onPointerDown: (e) => _handlePointerDown(
                                e,
                                isGenerating || _savingModelOption,
                              ),
                              onPointerMove: _handlePointerMove,
                              onPointerUp: _handlePointerUp,
                              onPointerCancel: _handlePointerCancel,
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_voiceMode)
                              SizedBox(height: AppTextStyle.body.leading + 8)
                            else
                              ReducibleAnimatedSize(
                                duration: const Duration(milliseconds: 160),
                                alignment: Alignment.bottomCenter,
                                child: TextField(
                                  controller: _textController,
                                  focusNode: _focusNode,
                                  autofocus: widget.autofocus,
                                  minLines: 1,
                                  maxLines: 5,
                                  keyboardType: TextInputType.multiline,
                                  textInputAction: TextInputAction.newline,
                                  decoration: InputDecoration(
                                    filled: false,
                                    border: const NoInputBorder(),
                                    focusedBorder: const NoInputBorder(),
                                    enabledBorder: const NoInputBorder(),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    hintText:
                                        widget.inputPlaceholder ??
                                        l10n.aiHubInputPlaceholder(
                                          personaName ?? '',
                                        ),
                                    hintMaxLines: 1,
                                  ),
                                ),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const SizedBox(width: 44),
                                ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: _textController,
                                  builder: (context, value, _) {
                                    final hasText = value.text
                                        .trim()
                                        .isNotEmpty;
                                    final hasAttachments =
                                        pendingAttachments.isNotEmpty;
                                    final canSend =
                                        !widget.submitBusy &&
                                        !_savingModelOption &&
                                        !_pickingImage &&
                                        !shareImporting &&
                                        (hasText || hasAttachments);

                                    if (isGenerating) {
                                      return IconButton.filled(
                                        key: const ValueKey(
                                          'ai_composer_action_stop',
                                        ),
                                        tooltip: l10n.aiHubStopGenerating,
                                        onPressed: () => ref
                                            .read(
                                              aiAssistantControllerProvider
                                                  .notifier,
                                            )
                                            .stopGenerating(),
                                        icon: GlyphIcon(
                                          AppGlyphs.block,
                                          color: colorScheme.onPrimary,
                                        ),
                                      );
                                    }

                                    if (_voiceMode) {
                                      final canType =
                                          !_isHoldingVoice &&
                                          !_awaitingFinalVoice;
                                      return IconButton(
                                        key: ValueKey(
                                          canType
                                              ? 'ai_composer_mode_true_true'
                                              : 'ai_composer_mode_true_false',
                                        ),
                                        tooltip:
                                            l10n.aiHubSwitchToKeyboardTooltip,
                                        style: ButtonStyle.from(
                                          backgroundColor: colorScheme.onSurface
                                              .withValues(alpha: 0.06),
                                        ),
                                        icon: const GlyphIcon(
                                          AppGlyphs.keyboard,
                                          size: 18,
                                        ),
                                        onPressed: canType
                                            ? () {
                                                setState(
                                                  () => _voiceMode = false,
                                                );
                                                _focusNode.requestFocus();
                                              }
                                            : null,
                                      );
                                    }

                                    if (!hasText && !hasAttachments) {
                                      return IconButton(
                                        key: ValueKey(
                                          'ai_composer_mode_${_voiceMode}_true',
                                        ),
                                        tooltip: l10n.aiHubSwitchToVoiceTooltip,
                                        style: ButtonStyle.from(
                                          backgroundColor: colorScheme.onSurface
                                              .withValues(alpha: 0.06),
                                        ),
                                        icon: const GlyphIcon(
                                          HatuGlyphs.mic,
                                          size: 18,
                                        ),
                                        onPressed: () {
                                          if (standalone) {
                                            _focusNode.unfocus();
                                            setState(() => _voiceMode = true);
                                          } else {
                                            _startDictation();
                                          }
                                        },
                                      );
                                    }
                                    return IconButton.filled(
                                      key: ValueKey(
                                        canSend ? 'ai_composer_action_send' : 'ai_composer_action_send_disabled',
                                      ),
                                      tooltip: l10n.aiHubSendTooltip,
                                      onPressed: canSend
                                          ? _sendCurrentMessage
                                          : null,
                                      icon: const GlyphIcon(AppGlyphs.send),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (!standalone)
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: 44,
                            child: _buildOptions(
                              enabled: canSwitchMode && !_savingModelOption,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ComposerSurface extends StatelessWidget {
  const _ComposerSurface({required this.floating, required this.child});

  final bool floating;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fill = context.raisedSurfaceLevel.colorOf(context.colorScheme);
    if (!floating) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: AppShape.xl),
        child: child,
      );
    }
    final glass = composerGlassOf(context);
    return ClipPath.shape(
      key: const ValueKey('ai_floating_composer_surface'),
      shape: AppShape.xl,
      child: BackdropFilter(
        enabled: TickerMode.valuesOf(context).enabled,
        filter: ImageFilter.blur(sigmaX: glass.sigma, sigmaY: glass.sigma),
        child: ColoredBox(
          color: fill.withValues(alpha: glass.opacity),
          child: child,
        ),
      ),
    );
  }
}

class _PendingAttachmentTile extends StatelessWidget {
  const _PendingAttachmentTile({
    super.key,
    required this.attachment,
    required this.onRemove,
    this.uploadProgress,
  });

  final AiImageAttachment attachment;
  final VoidCallback onRemove;
  final double? uploadProgress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final isUploading = uploadProgress != null && uploadProgress! < 1.0;

    return SizedBox.square(
      dimension: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: context.raisedSurfaceLevel.colorOf(colorScheme),
                shape: AppShape.md,
              ),
              child: ClipPath.shape(
                shape: AppShape.md,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      File(attachment.path),
                      cacheWidth: 160,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: GlyphIcon(
                          AppGlyphs.photos,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (isUploading)
                      ColoredBox(
                        color: colorScheme.scrim.withValues(alpha: 0.45),
                        child: const Center(child: ActivityIndicator(size: 18)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Tooltip(
              message: l10n.aiHubRemoveImageTooltip,
              child: PressRegion(
                onTap: onRemove,
                shape: AppShape.circle,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.scrim.withValues(alpha: 0.65),
                    shape: AppShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: GlyphIcon(
                      AppGlyphs.close,
                      size: 12,
                      color: colorScheme.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ChatGPT 风格语音录入态：实时流式听写预览 + 取消 ✕ + 多柱实时声波 + 计时器 + 确认 ✓ 填入输入框。
class _ChatGptVoiceRecorderBar extends StatelessWidget {
  const _ChatGptVoiceRecorderBar({
    super.key,
    required this.seconds,
    required this.rms,
    required this.partialText,
    required this.awaitingFinal,
    required this.waveAnimation,
    required this.onCancel,
    required this.onConfirm,
  });

  final int seconds;
  final double rms;
  final String partialText;
  final bool awaitingFinal;
  final Animation<double> waveAnimation;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  String _formatTimer(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hasPreview = partialText.trim().isNotEmpty;
    final preview = hasPreview
        ? partialText.trim()
        : (awaitingFinal
              ? l10n.aiHubVoiceRecognizing
              : l10n.aiHubVoiceDictatingHint);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Text(
            preview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(
                  color: hasPreview
                      ? colorScheme.onSurface
                      : colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        Row(
          spacing: 8,
          children: [
            IconButton(
              key: const ValueKey('ai_voice_cancel_button'),
              tooltip: l10n.aiHubVoiceCancelAction,
              style: ButtonStyle.from(
                backgroundColor: colorScheme.onSurface.withValues(alpha: 0.06),
              ),
              icon: const GlyphIcon(AppGlyphs.close, size: 18),
              onPressed: onCancel,
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 10,
                children: [
                  if (awaitingFinal)
                    const ActivityIndicator(size: 16)
                  else
                    _VoiceWaveformBars(
                      animation: waveAnimation,
                      rms: rms,
                      color: colorScheme.primary,
                      barCount: 11,
                    ),
                  Text(
                    _formatTimer(seconds),
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .toTabular
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            IconButton.filled(
              key: ValueKey('ai_voice_confirm_${!awaitingFinal}'),
              tooltip: l10n.aiHubVoiceConfirmAction,
              onPressed: awaitingFinal ? null : onConfirm,
              icon: GlyphIcon(
                AppGlyphs.check,
                size: 18,
                color: colorScheme.onPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VoiceHoldToTalkButton extends StatelessWidget {
  const _VoiceHoldToTalkButton({
    super.key,
    required this.floating,
    required this.holding,
    required this.awaitingFinal,
    required this.disabled,
    required this.zone,
    required this.onPointerDown,
    required this.onPointerMove,
    required this.onPointerUp,
    required this.onPointerCancel,
  });

  final bool floating;
  final bool holding;
  final bool awaitingFinal;
  final bool disabled;
  final _VoiceDragZone zone;
  final PointerDownEventListener onPointerDown;
  final PointerMoveEventListener onPointerMove;
  final PointerUpEventListener onPointerUp;
  final PointerCancelEventListener onPointerCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    final Color fill;
    final Color foreground;
    if (awaitingFinal) {
      fill = context.raisedSurfaceLevel.colorOf(colorScheme);
      foreground = colorScheme.onSurfaceVariant;
    } else if (holding) {
      switch (zone) {
        case _VoiceDragZone.cancel:
          fill = context.raisedSurfaceLevel.colorOf(colorScheme);
          foreground = colorScheme.error;
        case _VoiceDragZone.editText:
          fill = colorScheme.primary.withValues(alpha: 0.14);
          foreground = colorScheme.primary;
        case _VoiceDragZone.send:
          fill = colorScheme.primary.withValues(alpha: 0.12);
          foreground = colorScheme.primary;
      }
    } else {
      fill = Color.alphaBlend(
        colorScheme.primary.withValues(alpha: 0.06),
        context.raisedSurfaceLevel.colorOf(colorScheme),
      );
      foreground = disabled
          ? colorScheme.onSurfaceVariant.withValues(alpha: 0.38)
          : colorScheme.onSurfaceVariant;
    }

    return Tooltip(
      message: l10n.aiHubVoiceHoldToTalk,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: onPointerDown,
        onPointerMove: onPointerMove,
        onPointerUp: onPointerUp,
        onPointerCancel: onPointerCancel,
        // 占位争夺垂直/水平拖拽竞技场，防止嵌在 BottomSheet 内时上滑取消被面板拖拽抢走。
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) {},
          onVerticalDragUpdate: (_) {},
          onVerticalDragEnd: (_) {},
          onHorizontalDragStart: (_) {},
          onHorizontalDragUpdate: (_) {},
          onHorizontalDragEnd: (_) {},
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: floating ? fill.withValues(alpha: 0.10) : fill,
              shape: AppShape.xl,
            ),
            child: Center(
              child: Text(
                l10n.aiHubVoiceHoldToTalk,
                style: AppTextStyle.body
                    .of(context, emphasized: true)
                    .copyWith(color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceRecordingStatusBanner extends StatelessWidget {
  const _VoiceRecordingStatusBanner({
    required this.zone,
    required this.rms,
    required this.partialText,
    required this.awaitingFinal,
    required this.waveAnimation,
    required this.compact,
  });

  final _VoiceDragZone zone;
  final double rms;
  final String partialText;
  final bool awaitingFinal;
  final Animation<double> waveAnimation;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;

    final Color accent;
    final String zoneHint;
    final Glyph zoneGlyph;
    if (awaitingFinal) {
      accent = colorScheme.primary;
      zoneHint = l10n.aiHubVoiceRecognizing;
      zoneGlyph = HatuGlyphs.mic;
    } else {
      switch (zone) {
        case _VoiceDragZone.cancel:
          accent = colorScheme.error;
          zoneHint = l10n.aiHubVoiceSlideUpCancel;
          zoneGlyph = AppGlyphs.close;
        case _VoiceDragZone.editText:
          accent = colorScheme.primary;
          zoneHint = l10n.aiHubVoiceSlideRightEdit;
          zoneGlyph = AppGlyphs.edit;
        case _VoiceDragZone.send:
          accent = colorScheme.primary;
          zoneHint = l10n.aiHubVoiceReleaseToSend;
          zoneGlyph = HatuGlyphs.mic;
      }
    }

    final displayText = partialText.trim().isNotEmpty
        ? partialText.trim()
        : (awaitingFinal
              ? l10n.aiHubVoiceRecognizing
              : l10n.aiHubVoiceListeningPlaceholder);

    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 8, compact ? 10 : 14, 0),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: context.raisedSurfaceLevel.colorOf(colorScheme),
          shape: AppShape.md,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Row(
                spacing: 8,
                children: [
                  GlyphIcon(zoneGlyph, size: 16, color: accent),
                  Expanded(
                    child: Text(
                      zoneHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(color: accent),
                    ),
                  ),
                  if (awaitingFinal)
                    const ActivityIndicator(size: 16)
                  else
                    _VoiceWaveformBars(
                      animation: waveAnimation,
                      rms: rms,
                      color: accent,
                    ),
                ],
              ),
              Text(
                displayText,
                maxLines: compact ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(
                      color: partialText.trim().isNotEmpty
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceWaveformBars extends StatelessWidget {
  const _VoiceWaveformBars({
    required this.animation,
    required this.rms,
    required this.color,
    this.barCount = 7,
  });

  final Animation<double> animation;
  final double rms;
  final Color color;
  final int barCount;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = context.disableAnimations;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final phase = reduceMotion ? 0.0 : animation.value * 2 * math.pi;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 3,
          children: [
            for (var i = 0; i < barCount; i++)
              () {
                final envelope = 0.5 + 0.5 * math.sin(phase + i * 0.85);
                final amplitude =
                    (0.25 + rms * 0.75) * (0.45 + 0.55 * envelope);
                final height = 4.0 + amplitude.clamp(0.0, 1.0) * 14.0;
                return DecoratedBox(
                  decoration: ShapeDecoration(
                    color: color,
                    shape: AppShape.full,
                  ),
                  child: SizedBox(width: 3, height: height),
                );
              }(),
          ],
        );
      },
    );
  }
}

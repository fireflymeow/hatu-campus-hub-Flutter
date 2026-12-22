import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/ai/ai_conversation_models.dart';
import 'package:hatucampushub/data/ai/ai_providers.dart';
import 'package:hatucampushub/data/ai/ai_reply_blocks.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/profile/local_profile_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/motion/reducible_animated_size.dart';
import 'package:hatucampushub/views/ai/ai_document_tile.dart';
import 'package:hatucampushub/views/ai/ai_harness_cards.dart';
import 'package:hatucampushub/views/ai/ai_markdown_view.dart';
import 'package:hatucampushub/views/ai/ai_p0_cards.dart';
import 'package:hatucampushub/views/ai/ai_persona_avatar.dart';
import 'package:hatucampushub/views/ai/ai_service_cards.dart';
import 'package:hatucampushub/views/profile_detail_view.dart';
import 'package:prism_ui/prism_ui.dart';

const aiChatColumnWidth = 760.0;

final _partialCardReference = RegExp(r'(?:^|\n)[ \t]*\[\[card:[^\]\n]*\]?$');
final _markdownStripPattern = RegExp(
  r'```[^\n]*\n?|`([^`]*)`|\*\*([^*]+)\*\*|__([^_]+)__|\*([^*]+)\*|_([^_]+)_|~~([^~]+)~~|^#{1,6}\s+|^\s*[-*+]\s+|^\s*>\s?',
  multiLine: true,
);

String _stripMarkdownToPlainText(String source) {
  final withoutCards = source.replaceAll(aiCardReference, '').trim();
  return withoutCards.replaceAllMapped(_markdownStripPattern, (match) {
    for (var i = 1; i <= match.groupCount; i++) {
      final group = match.group(i);
      if (group != null) return group;
    }
    return '';
  }).trim();
}

/// AI 超级助手流式对话时间线组件。
class AiChatTimeline extends ConsumerWidget {
  const AiChatTimeline({
    super.key,
    required this.compact,
    required this.onNavigateDeepLink,
    required this.onInvokePluginAction,
    this.bottomInset = 0,
    this.onHarnessAction,
    this.onOpenHomeworkTask,
    this.scrollController,
  });

  final bool compact;
  final double bottomInset;
  final ValueChanged<AiDeepLinkCard> onNavigateDeepLink;
  final ValueChanged<AiPluginActionCard> onInvokePluginAction;
  final void Function(AiHarnessCard card, String action)? onHarnessAction;
  final AiHomeworkTaskOpener? onOpenHomeworkTask;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stateAsync = ref.watch(
      aiAssistantControllerProvider.select(
        (snapshot) => snapshot.whenData((state) {
          var lastUserIndex = -1;
          for (var i = state.messages.length - 1; i >= 0; i--) {
            if (state.messages[i].role == AiConversationRole.user) {
              lastUserIndex = i;
              break;
            }
          }
          return (
            sessionId: state.currentSession.id,
            count: state.messages.length,
            lastUserIndex: lastUserIndex,
            persona: state.selectedPersona,
            isGenerating: state.isGenerating,
          );
        }),
      ),
    );

    return stateAsync.when(
      loading: () => const Center(child: ActivityIndicator()),
      error: (_, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: NullStatus(
            label: l10n.commonErrorRetry,
            illustration: const _TimelineErrorIllustration(),
            action: FilledButton(
              onPressed: () => ref.invalidate(aiAssistantControllerProvider),
              child: Text(l10n.aiHubRetry),
            ),
          ),
        ),
      ),
      data: (state) {
        if (state.count == 0) {
          return _EmptyPersonaView(
            persona: state.persona,
            bottomInset: bottomInset,
            compact: compact,
            scrollController: scrollController,
          );
        }
        final profile = ref.watch(localProfileProvider).value;
        return _ChatScrollFrame(
          key: ValueKey(state.sessionId),
          controller: scrollController,
          generating: state.isGenerating,
          messageCount: state.count,
          bottomInset: bottomInset,
          builder: (controller, anchorUserKey, growthTailHeight) =>
              ListView.separated(
                controller: controller,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  compact ? 12 : 16,
                  compact ? 12 : 18,
                  compact ? 12 : 16,
                  (compact ? 12 : 18) + bottomInset + growthTailHeight,
                ),
                itemCount: state.count,
                separatorBuilder: (_, _) => SizedBox(height: compact ? 16 : 24),
                itemBuilder: (context, index) => Consumer(
                  builder: (context, ref, _) {
                    final msg = ref.watch(
                      aiAssistantControllerProvider.select((snapshot) {
                        final current = snapshot.value;
                        if (current == null ||
                            current.currentSession.id != state.sessionId ||
                            index >= current.messages.length) {
                          return null;
                        }
                        return current.messages[index];
                      }),
                    );
                    if (msg == null) return const SizedBox.shrink();
                    final isLatestUserAnchor = index == state.lastUserIndex;
                    return KeyedSubtree(
                      key: isLatestUserAnchor ? anchorUserKey : null,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: aiChatColumnWidth,
                          ),
                          child: msg.role == AiConversationRole.user
                              ? _UserMessageBubble(
                                  key: ValueKey('msg_${msg.id}'),
                                  message: msg,
                                  profile: profile,
                                  compact: compact,
                                )
                              : _AssistantMessageBubble(
                                  key: ValueKey('msg_${msg.id}'),
                                  message: msg,
                                  persona: state.persona,
                                  compact: compact,
                                  isLastMessage: index == state.count - 1,
                                  isGenerating: state.isGenerating,
                                  onNavigateDeepLink: onNavigateDeepLink,
                                  onInvokePluginAction: onInvokePluginAction,
                                  onHarnessAction: onHarnessAction,
                                  onOpenHomeworkTask: onOpenHomeworkTask,
                                ),
                        ),
                      ),
                    );
                  },
                ),
              ),
        );
      },
    );
  }
}

class _ChatScrollFrame extends StatefulWidget {
  const _ChatScrollFrame({
    super.key,
    required this.controller,
    required this.generating,
    required this.messageCount,
    required this.bottomInset,
    required this.builder,
  });

  final ScrollController? controller;
  final bool generating;
  final int messageCount;
  final double bottomInset;
  final Widget Function(
    ScrollController controller,
    GlobalKey anchorUserKey,
    double growthTailHeight,
  )
  builder;

  @override
  State<_ChatScrollFrame> createState() => _ChatScrollFrameState();
}

class _ChatScrollFrameState extends State<_ChatScrollFrame> {
  final _internalController = ScrollController();
  final _anchorUserKey = GlobalKey();
  bool _showButton = false;
  bool _checkScheduled = false;
  bool _returning = false;
  bool _following = false;
  bool _followingAnimation = false;
  bool _anchorPending = false;
  double _growthTailHeight = 0;

  @override
  void initState() {
    super.initState();
    if (widget.generating) _startFollowing(anchorNewTurn: true);
  }

  @override
  void didUpdateWidget(covariant _ChatScrollFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    final startedGenerating = widget.generating && !oldWidget.generating;
    final addedMessages = widget.messageCount > oldWidget.messageCount;
    if (startedGenerating || (widget.generating && addedMessages)) {
      _startFollowing(anchorNewTurn: true);
    } else if (widget.bottomInset != oldWidget.bottomInset &&
        (_position?.extentAfter ?? double.infinity) <= 1) {
      _startFollowing(anchorNewTurn: false);
    }
    if (!widget.generating && oldWidget.generating && _growthTailHeight > 0) {
      _growthTailHeight = 0;
    }
  }

  void _startFollowing({required bool anchorNewTurn}) {
    _following = true;
    if (anchorNewTurn) {
      _anchorPending = true;
      final viewportHeight = _position?.viewportDimension ?? 0;
      if (viewportHeight > 220 && widget.messageCount > 2) {
        final targetTail = (viewportHeight * 0.32).clamp(120.0, 260.0);
        if (_growthTailHeight != targetTail) {
          _growthTailHeight = targetTail;
        }
      }
    }
    _scheduleVisibilityCheck();
  }

  ScrollPosition? get _position {
    final positions = (widget.controller ?? _internalController).positions;
    return positions.length == 1 ? positions.single : null;
  }

  @override
  void dispose() {
    _internalController.dispose();
    super.dispose();
  }

  bool _onScroll(Notification notification) {
    if (notification is UserScrollNotification &&
        notification.depth == 0 &&
        notification.direction != ScrollDirection.idle) {
      _returning = false;
      _following = false;
      _anchorPending = false;
    } else if (notification is ScrollUpdateNotification &&
        notification.depth == 0 &&
        _position?.userScrollDirection != ScrollDirection.idle) {
      _following = notification.metrics.extentAfter <= 1;
    }
    if ((notification is ScrollNotification && notification.depth == 0) ||
        (notification is ScrollMetricsNotification &&
            notification.depth == 0)) {
      _scheduleVisibilityCheck();
    }
    return false;
  }

  void _scheduleVisibilityCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (!mounted) return;
      final position = _position;
      if (position == null || !position.hasContentDimensions) return;

      if (_anchorPending &&
          _following &&
          !_returning &&
          TickerMode.valuesOf(context).enabled) {
        _anchorPending = false;
        final anchorContext = _anchorUserKey.currentContext;
        if (anchorContext != null) {
          unawaited(
            Scrollable.ensureVisible(
              anchorContext,
              alignment: 0.08,
              duration: context.motionDuration(
                const Duration(milliseconds: 220),
              ),
              curve: Curves.easeOutCubic,
            ),
          );
        }
      }

      if (_following &&
          !_returning &&
          !_followingAnimation &&
          position.extentAfter > 1 &&
          TickerMode.valuesOf(context).enabled) {
        if (context.disableAnimations) {
          position.jumpTo(position.maxScrollExtent);
        } else {
          _followingAnimation = true;
          unawaited(
            position
                .animateTo(
                  position.maxScrollExtent,
                  duration: const Duration(milliseconds: 110),
                  curve: Curves.easeOut,
                )
                .whenComplete(() {
                  _followingAnimation = false;
                  if (mounted && _following) _scheduleVisibilityCheck();
                }),
          );
        }
      }
      final show = position.extentAfter > 72;
      if (show != _showButton) setState(() => _showButton = show);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _returnToBottom() async {
    final position = _position;
    if (_returning || position == null || !position.hasContentDimensions) {
      return;
    }
    _returning = true;
    _following = true;
    final reduceMotion = context.disableAnimations;
    try {
      if (!reduceMotion) {
        await position.animateTo(
          position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
      // 未构建的消息高度是估算值，滚到末端后按新布局校准。
      double? previousTarget;
      while (mounted &&
          _returning &&
          _position == position &&
          position.extentAfter > 1) {
        final target = position.maxScrollExtent;
        if (target == previousTarget) break;
        previousTarget = target;
        position.jumpTo(target);
        await WidgetsBinding.instance.endOfFrame;
      }
    } finally {
      _returning = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<Notification>(
          onNotification: _onScroll,
          child: widget.builder(
            widget.controller ?? _internalController,
            _anchorUserKey,
            _growthTailHeight,
          ),
        ),
        if (_showButton)
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.bottomInset + 2,
            child: Center(
              child: IconButton.filled(
                key: const ValueKey('ai_chat_return_to_bottom'),
                tooltip: context.l10n.aiHubScrollToBottom,
                icon: const GlyphIcon(AppGlyphs.chevronDown),
                onPressed: () => unawaited(_returnToBottom()),
              ),
            ),
          ),
      ],
    );
  }
}

class _TimelineErrorIllustration implements Illustration {
  const _TimelineErrorIllustration();

  @override
  Glyph get glyph => AppGlyphs.error;

  @override
  bool get isError => true;
}

class _EmptyPersonaView extends StatelessWidget {
  const _EmptyPersonaView({
    required this.persona,
    required this.compact,
    required this.bottomInset,
    this.scrollController,
  });

  final AiPersona persona;
  final bool compact;
  final double bottomInset;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final horizontalPad = compact ? 14.0 : 24.0;

    return Center(
      child: SingleChildScrollView(
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(
          horizontalPad,
          compact ? 16 : 28,
          horizontalPad,
          (compact ? 16 : 28) + bottomInset,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            radius: AppCorner.lg,
            inert: true,
            padding: EdgeInsets.all(compact ? 16 : 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: compact ? 10 : 12,
              children: [
                AiPersonaAvatar(persona: persona, size: compact ? 48 : 52),
                Text(
                  persona.name,
                  textAlign: TextAlign.center,
                  style: (compact ? AppTextStyle.headline : AppTextStyle.title3)
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                if (persona.tagline.trim().isNotEmpty)
                  Text(
                    persona.tagline.trim(),
                    textAlign: TextAlign.center,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                if (!compact && persona.greeting.trim().isNotEmpty)
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: context.raisedSurfaceLevel.colorOf(colorScheme),
                      shape: AppShape.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Text(
                        persona.greeting.trim(),
                        style: AppTextStyle.subheadline
                            .of(context)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ),
                  ),
                Text(
                  l10n.aiHubEmptyChatHint,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserMessageBubble extends StatelessWidget {
  const _UserMessageBubble({
    super.key,
    required this.message,
    required this.profile,
    required this.compact,
  });

  final AiChatTurnMessage message;
  final LocalProfile? profile;
  final bool compact;

  Future<void> _copyPlainText(BuildContext context) async {
    final l10n = context.l10n;
    await Clipboard.setData(ClipboardData(text: message.text.trim()));
    unawaited(HapticFeedback.selectionClick());
    if (!context.mounted) return;
    showAppToast(context, l10n.aiHubCopied, level: BannerLevel.success);
  }

  Widget _buildImageGrid(
    BuildContext context,
    List<AiImageAttachment> images,
    double maxWidth,
  ) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final double tileWidth;
    final double tileHeight;
    if (images.length == 1) {
      tileWidth = (maxWidth * 0.68).clamp(140.0, 210.0);
      tileHeight = compact ? 124.0 : 152.0;
    } else if (images.length == 2) {
      tileWidth = ((maxWidth - 8) / 2).clamp(96.0, 128.0);
      tileHeight = tileWidth;
    } else {
      tileWidth = ((maxWidth - 16) / 3).clamp(72.0, 96.0);
      tileHeight = tileWidth;
    }

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final att in images)
          DecoratedBox(
            key: ValueKey('user_att_${att.id}'),
            decoration: ShapeDecoration(
              color: context.raisedSurfaceLevel.colorOf(colorScheme),
              shape: AppShape.md,
            ),
            child: ClipPath.shape(
              shape: AppShape.md,
              child: SizedBox(
                width: tileWidth,
                height: tileHeight,
                child: Image.file(
                  File(att.path),
                  cacheWidth: 320,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        GlyphIcon(
                          AppGlyphs.photos,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        Text(
                          l10n.aiHubImageAttachedTag,
                          style: AppTextStyle.caption2
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = (screenWidth * (compact ? 0.82 : 0.76)).clamp(
      200.0,
      520.0,
    );
    final imageAttachments = [
      for (final att in message.attachments)
        if (!att.isDocument) att,
    ];
    final documentAttachments = [
      for (final att in message.attachments)
        if (att.isDocument) att,
    ];
    final hasText = message.text.trim().isNotEmpty;
    final nickname = profile?.nickname.trim();
    final displayName = nickname == null || nickname.isEmpty
        ? l10n.aiHubUserRoleLabel
        : nickname;

    final avatar = profile != null
        ? LocalProfileAvatar(profile: profile!, size: 32)
        : SizedBox.square(
            dimension: 32,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: colorScheme.primary.withValues(alpha: 0.14),
                shape: AppShape.circle,
              ),
              child: Center(
                child: GlyphIcon(
                  AppGlyphs.account,
                  size: 17,
                  color: colorScheme.primary,
                ),
              ),
            ),
          );

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              if (imageAttachments.isNotEmpty)
                ConstrainedBox(
                  key: ValueKey('user_images_${message.id}'),
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: _buildImageGrid(context, imageAttachments, maxWidth),
                ),
              if (documentAttachments.isNotEmpty)
                ConstrainedBox(
                  key: ValueKey('user_docs_${message.id}'),
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final att in documentAttachments)
                        AiDocumentTile(attachment: att),
                    ],
                  ),
                ),
              if (hasText)
                PopupAnchor(
                  key: ValueKey('user_menu_${message.id}'),
                  bare: true,
                  targetBuilder: (open) => GestureDetector(
                    onLongPress: () {
                      unawaited(HapticFeedback.mediumImpact());
                      open();
                    },
                    child: ConstrainedBox(
                      key: ValueKey('ai_user_bubble_${message.id}'),
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          shape: AppShape.lg,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 12 : 14,
                            vertical: compact ? 9 : 11,
                          ),
                          child: SelectionArea(
                            child: Text(
                              message.text,
                              style:
                                  (compact
                                          ? AppTextStyle.subheadline
                                          : AppTextStyle.body)
                                      .of(context)
                                      .copyWith(color: colorScheme.onSurface),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  popupBuilder: (_) => PopupMenu(
                    items: [
                      PopupMenuItem(
                        label: l10n.aiHubCopyPlainText,
                        glyph: AppGlyphs.copy,
                        onPressed: () => unawaited(_copyPlainText(context)),
                      ),
                    ],
                  ),
                )
              else
                SizedBox.shrink(key: ValueKey('ai_user_bubble_${message.id}')),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.only(top: 18), child: avatar),
      ],
    );
  }
}

class _AssistantMessageBubble extends ConsumerStatefulWidget {
  const _AssistantMessageBubble({
    super.key,
    required this.message,
    required this.persona,
    required this.compact,
    required this.isLastMessage,
    required this.isGenerating,
    required this.onNavigateDeepLink,
    required this.onInvokePluginAction,
    required this.onHarnessAction,
    required this.onOpenHomeworkTask,
  });

  final AiChatTurnMessage message;
  final AiPersona persona;
  final bool compact;
  final bool isLastMessage;
  final bool isGenerating;
  final ValueChanged<AiDeepLinkCard> onNavigateDeepLink;
  final ValueChanged<AiPluginActionCard> onInvokePluginAction;
  final void Function(AiHarnessCard card, String action)? onHarnessAction;
  final AiHomeworkTaskOpener? onOpenHomeworkTask;

  @override
  ConsumerState<_AssistantMessageBubble> createState() =>
      _AssistantMessageBubbleState();
}

class _AssistantMessageBubbleState
    extends ConsumerState<_AssistantMessageBubble> {
  bool _reasoningExpanded = false;
  bool _userToggledReasoning = false;
  bool _toolsExpanded = false;
  DateTime? _liveThinkingStart;
  Timer? _liveThinkingTimer;
  double _liveThinkingSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    final msg = widget.message;
    if (msg.isStreaming && msg.reasoning.isNotEmpty && msg.text.isEmpty) {
      _reasoningExpanded = true;
      _startLiveThinkingClock();
    }
  }

  @override
  void didUpdateWidget(covariant _AssistantMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMsg = oldWidget.message;
    final newMsg = widget.message;

    // 触觉反馈：首字到达。
    if (oldMsg.text.isEmpty && newMsg.text.isNotEmpty && newMsg.isStreaming) {
      unawaited(HapticFeedback.selectionClick());
    }
    // 触觉反馈：工具调用完成。
    if (oldMsg.toolNames.isNotEmpty && newMsg.toolNames.isEmpty) {
      unawaited(HapticFeedback.lightImpact());
    }

    final isLiveThinking =
        newMsg.isStreaming &&
        newMsg.reasoning.trim().isNotEmpty &&
        newMsg.text.isEmpty;
    final wasLiveThinking =
        oldMsg.isStreaming &&
        oldMsg.reasoning.trim().isNotEmpty &&
        oldMsg.text.isEmpty;

    if (isLiveThinking) {
      _startLiveThinkingClock();
      if (!_userToggledReasoning && !_reasoningExpanded) {
        _reasoningExpanded = true;
      }
    } else {
      _stopLiveThinkingClock();
      // 正文开始输出或流结束时自动平滑收起（若用户未手动点击过）。
      if (wasLiveThinking && !_userToggledReasoning && _reasoningExpanded) {
        _reasoningExpanded = false;
      }
    }
  }

  void _startLiveThinkingClock() {
    if (_liveThinkingStart != null) return;
    _liveThinkingStart = DateTime.now();
    _liveThinkingSeconds = 0.0;
    _liveThinkingTimer?.cancel();
    _liveThinkingTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) {
        _stopLiveThinkingClock();
        return;
      }
      if (!TickerMode.valuesOf(context).enabled || context.disableAnimations) {
        return;
      }
      final start = _liveThinkingStart;
      if (start == null) return;
      final secs = DateTime.now().difference(start).inMilliseconds / 1000.0;
      if ((secs - _liveThinkingSeconds).abs() >= 0.1) {
        setState(() => _liveThinkingSeconds = secs);
      }
    });
  }

  void _stopLiveThinkingClock() {
    _liveThinkingTimer?.cancel();
    _liveThinkingTimer = null;
    _liveThinkingStart = null;
  }

  @override
  void dispose() {
    _stopLiveThinkingClock();
    super.dispose();
  }

  Future<void> _confirmDeleteTurn(String replyId) async {
    final sessionId = ref
        .read(aiAssistantControllerProvider)
        .value
        ?.currentSessionId;
    if (sessionId == null) return;
    final l10n = context.l10n;
    final confirmed = await showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.aiHubTurnDeleteTitle,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.aiHubCancelAction),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.aiHubDeleteAction),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(aiAssistantControllerProvider.notifier)
        .deleteTurn(sessionId, replyId);
  }

  Future<void> _copyMessage({bool plainText = false}) async {
    final l10n = context.l10n;
    final raw = widget.message.text.replaceAll(aiCardReference, '').trim();
    final content = plainText ? _stripMarkdownToPlainText(raw) : raw;
    await Clipboard.setData(ClipboardData(text: content));
    unawaited(HapticFeedback.selectionClick());
    if (!mounted) return;
    showAppToast(context, l10n.aiHubCopied, level: BannerLevel.success);
  }

  Widget _buildCard(AiServiceCard card) {
    if (card is AiHarnessCard) {
      if (card.accountScope != null &&
          ref.watch(appStateProvider.select((state) => state.value?.account)) !=
              card.accountScope) {
        return const SizedBox.shrink();
      }
      if (AiP0CardView.supports(card)) {
        final msg = widget.message;
        return AiP0CardView(
          key: ValueKey('card_${card.cardId}'),
          card: card,
          onOpenHomeworkTask: widget.onOpenHomeworkTask,
          onSelectSemester: widget.isGenerating || msg.isStreaming
              ? null
              : (semester) => unawaited(
                  ref
                      .read(aiAssistantControllerProvider.notifier)
                      .selectGradeSemester(msg.id, card.cardId, semester),
                ),
        );
      }
      final onAction = widget.onHarnessAction;
      final isAvailable =
          widget.isLastMessage &&
          !card.resolved &&
          switch (card.kind) {
            AiHarnessCardKind.approval => widget.isGenerating,
            AiHarnessCardKind.timeQuestion => !widget.isGenerating,
            _ => false,
          };
      return AiHarnessCardView(
        key: ValueKey('card_${card.cardId}'),
        card: card,
        onAction: isAvailable && onAction != null
            ? (action) => onAction(card, action)
            : null,
      );
    }
    return AiServiceCardView(
      key: ValueKey('service_${card.cardId}'),
      messageId: widget.message.id,
      cards: [card],
      onNavigateDeepLink: widget.onNavigateDeepLink,
      onInvokePluginAction: widget.onInvokePluginAction,
      compact: widget.compact,
    );
  }

  Iterable<Widget> _replyContent(AiChatTurnMessage msg) sync* {
    var toolsShown = false;
    final hasActiveTools = msg.isStreaming && msg.toolNames.isNotEmpty;
    final hasCompletedTools =
        !msg.isStreaming && msg.completedToolNames.isNotEmpty;

    for (final block in msg.replyBlocks) {
      if (block is AiThinkingBlock) {
        if (block.text.trim().isNotEmpty) yield _thinking(msg, block.text);
        continue;
      }
      if (!toolsShown && (hasActiveTools || hasCompletedTools)) {
        toolsShown = true;
        yield _toolCapsule(msg);
      }
      switch (block) {
        case AiPresetCardBlock(:final card):
          yield _buildCard(card);
        case AiMarkdownBlock(:final text):
          final body = text
              .replaceAll(aiCardReference, '')
              .replaceFirst(_partialCardReference, '')
              .trim();
          if (body.isNotEmpty) yield _replyText(body);
        default:
      }
    }
    if (!toolsShown && (hasActiveTools || hasCompletedTools)) {
      yield _toolCapsule(msg);
    }
  }

  Widget _toolCapsule(AiChatTurnMessage msg) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final active = msg.isStreaming && msg.toolNames.isNotEmpty;
    final tools = active ? msg.toolNames : msg.completedToolNames;

    if (active) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: _ShimmerCapsule(
          key: ValueKey('tool_active_${msg.id}'),
          label: l10n.aiHubToolInProgress,
          leading: const ActivityIndicator(size: 13),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        PressRegion(
          key: ValueKey('tool_completed_${msg.id}'),
          shape: AppShape.full,
          onTap: () => setState(() => _toolsExpanded = !_toolsExpanded),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: context.raisedSurfaceLevel.colorOf(colorScheme),
              shape: AppShape.full,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  GlyphIcon(
                    AppGlyphs.checkCircle,
                    size: 13,
                    color: colorScheme.success,
                  ),
                  Text(
                    l10n.aiHubToolsCompleted(tools.length),
                    style: AppTextStyle.caption1
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  GlyphIcon(
                    _toolsExpanded
                        ? AppGlyphs.chevronUp
                        : AppGlyphs.chevronDown,
                    size: 13,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        ReducibleAnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topLeft,
          child: _toolsExpanded
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    border: BorderDirectional(
                      start: BorderSide(
                        width: 2,
                        color: colorScheme.onSurface.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 10,
                      top: 2,
                      bottom: 2,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Text(
                          l10n.aiHubToolDetailsTitle,
                          style: AppTextStyle.caption2
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        for (final tool in tools)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              GlyphIcon(
                                AppGlyphs.bolt,
                                size: 12,
                                color: colorScheme.primary,
                              ),
                              Text(
                                tool,
                                style: AppTextStyle.caption1
                                    .of(context)
                                    .copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontFamily: 'monospace',
                                    ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _thinking(AiChatTurnMessage msg, String reasoning) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final live = msg.isStreaming && msg.text.isEmpty;

    final String headerTitle;
    if (live) {
      headerTitle = _liveThinkingSeconds >= 0.1
          ? l10n.aiHubThinkingDurationLive(
              _liveThinkingSeconds.toStringAsFixed(1),
            )
          : l10n.aiHubThinkingInProgress;
    } else if (msg.thinkingDurationMs != null && msg.thinkingDurationMs! > 0) {
      final seconds = (msg.thinkingDurationMs! / 1000.0).toStringAsFixed(1);
      headerTitle = l10n.aiHubThinkingDurationDone(seconds);
    } else {
      headerTitle = l10n.aiHubThinkingLabel;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Semantics(
          button: true,
          expanded: _reasoningExpanded,
          child: PressRegion(
            key: ValueKey('thinking_${msg.id}'),
            onTap: () => setState(() {
              _userToggledReasoning = true;
              _reasoningExpanded = !_reasoningExpanded;
            }),
            shape: AppShape.sm,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  GlyphIcon(
                    AppGlyphs.bolt,
                    size: 14,
                    color: live
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  Flexible(
                    child: live
                        ? _ShimmerText(
                            text: headerTitle,
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .toTabular
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          )
                        : Text(
                            headerTitle,
                            style: AppTextStyle.caption1
                                .of(context, emphasized: true)
                                .toTabular
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                  ),
                  GlyphIcon(
                    _reasoningExpanded
                        ? AppGlyphs.chevronUp
                        : AppGlyphs.chevronDown,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        ReducibleAnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topLeft,
          child: _reasoningExpanded
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    border: BorderDirectional(
                      start: BorderSide(
                        width: 2,
                        color: live
                            ? colorScheme.primary.withValues(alpha: 0.45)
                            : colorScheme.onSurface.withValues(alpha: 0.16),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 12,
                      top: 2,
                      bottom: 4,
                    ),
                    child: SelectableText(
                      reasoning.trim(),
                      style: AppTextStyle.footnote
                          .of(context)
                          .copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _replyText(String text) => AiMarkdownView(
    key: ValueKey('markdown_${widget.message.id}'),
    text: text,
    compact: widget.compact,
    streaming: widget.message.isStreaming,
    onRendered: widget.message.isStreaming
        ? ref
              .read(aiAssistantControllerProvider.notifier)
              .recordMarkdownRenderTime
        : null,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final msg = widget.message;
    final hasReasoning = msg.reasoning.trim().isNotEmpty;
    final hasTools = msg.isStreaming && msg.toolNames.isNotEmpty;
    final hasText = msg.text.isNotEmpty;
    final isSettingsGuideOnly =
        msg.isError &&
        msg.text.trim().isEmpty &&
        msg.cards.any(
          (c) => c is AiDeepLinkCard && c.target == AiDeepLinkTarget.aiSettings,
        );
    final aiConfigured = ref.watch(
      aiSettingsProvider.select((s) => s.value?.isConfigured ?? false),
    );
    final showCanRetry =
        widget.isLastMessage &&
        !widget.isGenerating &&
        (!isSettingsGuideOnly || aiConfigured);
    final showActionBar = !msg.isStreaming;
    final canOpenLongPressMenu =
        !msg.isStreaming && (hasText || !widget.isGenerating);

    PopupOpen? openAssistantMenu;
    final headerRow = Row(
      spacing: 8,
      children: [
        AiPersonaAvatar(persona: widget.persona, size: 22),
        Expanded(
          child: Text(
            widget.persona.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.caption1
                .of(context, emphasized: true)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );

    final bodyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: widget.compact ? 8 : 12,
      children: [
        // 顶部轻量身份行（无框文档流），同时作为长按菜单锚点，不拦截消息内按钮点击。
        if (!canOpenLongPressMenu)
          headerRow
        else
          PopupAnchor(
            key: ValueKey('assistant_menu_anchor_${msg.id}'),
            bare: true,
            placement: PopupPlacement.belowPoint,
            targetBuilder: (open) {
              openAssistantMenu = open;
              return headerRow;
            },
            popupBuilder: (_) => PopupMenu(
              items: [
                if (hasText) ...[
                  PopupMenuItem(
                    label: l10n.aiHubCopyPlainText,
                    glyph: AppGlyphs.copy,
                    onPressed: () => unawaited(_copyMessage(plainText: true)),
                  ),
                  PopupMenuItem(
                    label: l10n.aiHubCopyMarkdown,
                    glyph: AppGlyphs.code,
                    onPressed: () => unawaited(_copyMessage(plainText: false)),
                  ),
                ],
                if (!widget.isGenerating)
                  PopupMenuItem(
                    label: l10n.aiHubRegenerateAction,
                    glyph: AppGlyphs.refresh,
                    onPressed: () => unawaited(
                      ref
                          .read(aiAssistantControllerProvider.notifier)
                          .regenerateMessage(msg.id),
                    ),
                  ),
                if (!widget.isGenerating)
                  PopupMenuItem(
                    label: l10n.aiHubForkSession,
                    glyph: AppGlyphs.split,
                    onPressed: () => unawaited(
                      ref
                          .read(aiAssistantControllerProvider.notifier)
                          .forkSessionAt(msg.id),
                    ),
                  ),
                if (!widget.isGenerating && widget.isLastMessage)
                  PopupMenuItem(
                    label: l10n.aiHubDeleteAction,
                    glyph: AppGlyphs.delete,
                    danger: true,
                    onPressed: () => unawaited(_confirmDeleteTurn(msg.id)),
                  ),
              ],
            ),
          ),
        if (msg.isStreaming && !hasText && !hasReasoning && !hasTools)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: _FirstTokenBreathingDot(),
          ),
        ..._replyContent(msg),
        if (msg.isError)
          Semantics(
            liveRegion: true,
            child: Card(
              key: ValueKey('error_card_${msg.id}'),
              radius: AppCorner.md,
              inert: true,
              isError: true,
              padding: figureCardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      GlyphIcon(
                        AppGlyphs.error,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      Expanded(
                        child: Text(
                          msg.errorMessage != null &&
                                  msg.errorMessage!.trim().isNotEmpty
                              ? (hasText
                                    ? '${l10n.aiHubStreamInterrupted} · ${msg.errorMessage!.trim()}'
                                    : l10n.aiHubRequestFailed(
                                        msg.errorMessage!.trim(),
                                      ))
                              : l10n.commonErrorRetry,
                          style: AppTextStyle.footnote
                              .of(context, emphasized: true)
                              .copyWith(color: colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                  if (showCanRetry)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (hasText)
                          FilledButton(
                            key: ValueKey('continue_${msg.id}'),
                            onPressed: () => unawaited(
                              ref
                                  .read(aiAssistantControllerProvider.notifier)
                                  .continueLastTurn(),
                            ),
                            child: Text(l10n.aiHubContinueGenerate),
                          ),
                        TextButton(
                          key: ValueKey('error_retry_${msg.id}'),
                          onPressed: () => unawaited(
                            ref
                                .read(aiAssistantControllerProvider.notifier)
                                .retryLastTurn(),
                          ),
                          child: Text(l10n.aiHubRetry),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        AnimatedOpacity(
          opacity: showActionBar ? 1.0 : 0.0,
          duration: context.motionDuration(const Duration(milliseconds: 180)),
          curve: Curves.easeOutCubic,
          child: showActionBar
              ? Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (hasText)
                      IconButton(
                        key: ValueKey('copy_${msg.id}'),
                        tooltip: l10n.aiHubCopyMessage,
                        icon: const GlyphIcon(AppGlyphs.copy, size: 15),
                        onPressed: () => unawaited(_copyMessage()),
                      ),
                    if (showCanRetry)
                      IconButton(
                        key: ValueKey('retry_${msg.id}'),
                        tooltip: l10n.aiHubRetry,
                        icon: const GlyphIcon(AppGlyphs.refresh, size: 15),
                        onPressed: () => unawaited(
                          ref
                              .read(aiAssistantControllerProvider.notifier)
                              .retryLastTurn(),
                        ),
                      ),
                    if (!widget.isGenerating && widget.isLastMessage)
                      IconButton(
                        key: ValueKey('delete_${msg.id}'),
                        tooltip: l10n.aiHubTurnDeleteTitle,
                        icon: const GlyphIcon(AppGlyphs.delete, size: 15),
                        onPressed: () => unawaited(_confirmDeleteTurn(msg.id)),
                      ),
                    if (!widget.isGenerating)
                      IconButton(
                        key: ValueKey('fork_${msg.id}'),
                        tooltip: l10n.aiHubForkSession,
                        icon: const GlyphIcon(AppGlyphs.split, size: 15),
                        onPressed: () => unawaited(
                          ref
                              .read(aiAssistantControllerProvider.notifier)
                              .forkSessionAt(msg.id),
                        ),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );

    if (!canOpenLongPressMenu) {
      return bodyColumn;
    }

    return GestureDetector(
      key: ValueKey('assistant_menu_${msg.id}'),
      behavior: HitTestBehavior.translucent,
      onLongPress: () {
        unawaited(HapticFeedback.mediumImpact());
        openAssistantMenu?.call();
      },
      child: bodyColumn,
    );
  }
}

/// 首 token 到达前的柔和缩放呼吸圆点（受 TickerMode & disableAnimations 双门控）。
class _FirstTokenBreathingDot extends StatefulWidget {
  const _FirstTokenBreathingDot();

  @override
  State<_FirstTokenBreathingDot> createState() =>
      _FirstTokenBreathingDotState();
}

class _FirstTokenBreathingDotState extends State<_FirstTokenBreathingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  void _syncPulse() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final reduceMotion = context.disableAnimations;
    if (tickerEnabled && !reduceMotion) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.onSurface;
    final reduceMotion = context.disableAnimations;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = reduceMotion
              ? 1.0
              : Curves.easeInOut.transform(_controller.value);
          final scale = 0.72 + 0.28 * t;
          final opacity = 0.35 + 0.55 * t;
          return Transform.scale(
            scale: scale,
            child: SizedBox.square(
              key: const ValueKey('ai_first_token_breathing_dot'),
              dimension: 11,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: opacity),
                  shape: AppShape.circle,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 轻量流光文字（用于思考中标题与流光胶囊，受 TickerMode & disableAnimations 双门控）。
class _ShimmerText extends StatefulWidget {
  const _ShimmerText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<_ShimmerText> createState() => _ShimmerTextState();
}

class _ShimmerTextState extends State<_ShimmerText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncShimmer();
  }

  void _syncShimmer() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final reduceMotion = context.disableAnimations;
    if (tickerEnabled && !reduceMotion) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.disableAnimations) {
      return Text(widget.text, style: widget.style);
    }
    final baseColor =
        widget.style.color ?? context.colorScheme.onSurfaceVariant;
    final highlightColor = context.colorScheme.onSurface;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = _controller.value * 2.0 - 0.5;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 0.5, 0),
            end: Alignment(slide + 0.5, 0),
            colors: [baseColor, highlightColor, baseColor],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(bounds),
          child: child,
        );
      },
      child: Text(widget.text, style: widget.style),
    );
  }
}

/// 工具调用态轻量流光胶囊。
class _ShimmerCapsule extends StatelessWidget {
  const _ShimmerCapsule({
    super.key,
    required this.label,
    required this.leading,
  });

  final String label;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(colorScheme),
        shape: AppShape.full,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            leading,
            _ShimmerText(
              text: label,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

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
        (snapshot) => snapshot.whenData(
          (state) => (
            sessionId: state.currentSession.id,
            count: state.messages.length,
            persona: state.selectedPersona,
            isGenerating: state.isGenerating,
          ),
        ),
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
          bottomInset: bottomInset,
          builder: (controller) => ListView.separated(
            controller: controller,
            padding: EdgeInsets.fromLTRB(
              compact ? 12 : 16,
              compact ? 12 : 18,
              compact ? 12 : 16,
              (compact ? 12 : 18) + bottomInset,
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
                return Align(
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
    required this.bottomInset,
    required this.builder,
  });

  final ScrollController? controller;
  final bool generating;
  final double bottomInset;
  final Widget Function(ScrollController) builder;

  @override
  State<_ChatScrollFrame> createState() => _ChatScrollFrameState();
}

class _ChatScrollFrameState extends State<_ChatScrollFrame> {
  final _internalController = ScrollController();
  bool _showButton = false;
  bool _checkScheduled = false;
  bool _returning = false;
  bool _following = false;
  bool _followingAnimation = false;

  @override
  void initState() {
    super.initState();
    if (widget.generating) _startFollowing();
  }

  @override
  void didUpdateWidget(covariant _ChatScrollFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.generating && !oldWidget.generating) ||
        (widget.bottomInset != oldWidget.bottomInset &&
            (_position?.extentAfter ?? double.infinity) <= 1)) {
      _startFollowing();
    }
  }

  void _startFollowing() {
    _following = true;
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
      if (_following &&
          !_returning &&
          !_followingAnimation &&
          position.extentAfter > 1 &&
          TickerMode.valuesOf(context).enabled) {
        if (MediaQuery.disableAnimationsOf(context)) {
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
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
          child: widget.builder(widget.controller ?? _internalController),
        ),
        if (_showButton)
          Positioned(
            right: 16,
            bottom: widget.bottomInset + 2,
            child: IconButton.filled(
              key: const ValueKey('ai_chat_return_to_bottom'),
              tooltip: context.l10n.aiHubScrollToBottom,
              icon: const GlyphIcon(AppGlyphs.chevronDown),
              onPressed: () => unawaited(_returnToBottom()),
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

class _MessageSide extends StatelessWidget {
  const _MessageSide({
    required this.name,
    required this.child,
    this.isUser = false,
    this.profile,
    this.assistant,
  });

  final String name;
  final Widget child;
  final bool isUser;
  final LocalProfile? profile;
  final AiPersona? assistant;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final avatar = Padding(
      padding: EdgeInsets.only(top: isUser ? 20 : 0),
      child: assistant != null
          ? AiPersonaAvatar(persona: assistant!, size: 36)
          : profile != null
          ? LocalProfileAvatar(profile: profile!, size: 36)
          : SizedBox.square(
              dimension: 36,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: AppShape.circle,
                ),
                child: Center(
                  child: GlyphIcon(
                    isUser ? AppGlyphs.account : AppGlyphs.sparkle,
                    size: 19,
                    color: colors.primary,
                  ),
                ),
              ),
            ),
    );
    return Row(
      mainAxisAlignment: isUser
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (!isUser) avatar,
        Flexible(
          child: Column(
            crossAxisAlignment: isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.caption1
                    .of(context, emphasized: true)
                    .copyWith(color: colors.onSurfaceVariant),
              ),
              child,
            ],
          ),
        ),
        if (isUser) avatar,
      ],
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxWidth = (screenWidth * (compact ? 0.82 : 0.76)).clamp(
      200.0,
      520.0,
    );
    final thumbSide = compact ? 88.0 : 112.0;

    final nickname = profile?.nickname.trim();
    return _MessageSide(
      name: nickname == null || nickname.isEmpty
          ? l10n.aiHubUserRoleLabel
          : nickname,
      isUser: true,
      profile: profile,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (message.attachments.isNotEmpty)
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final att in message.attachments)
                        if (att.isDocument)
                          AiDocumentTile(attachment: att)
                        else
                          DecoratedBox(
                            key: ValueKey('user_att_${att.id}'),
                            decoration: ShapeDecoration(
                              color: context.raisedSurfaceLevel.colorOf(
                                colorScheme,
                              ),
                              shape: AppShape.md,
                            ),
                            child: ClipPath.shape(
                              shape: AppShape.md,
                              child: SizedBox.square(
                                dimension: thumbSide,
                                child: Image.file(
                                  File(att.path),
                                  cacheWidth: 240,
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
                                              .copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                if (message.text.trim().isNotEmpty)
                  SelectionArea(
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
              ],
            ),
          ),
        ),
      ),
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

  Future<void> _copyMessage() async {
    final l10n = context.l10n;
    await Clipboard.setData(
      ClipboardData(
        text: widget.message.text.replaceAll(aiCardReference, '').trim(),
      ),
    );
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
    var toolsPending = msg.isStreaming && msg.toolNames.isNotEmpty;
    for (final block in msg.replyBlocks) {
      if (block is AiThinkingBlock) {
        if (block.text.trim().isNotEmpty) yield _thinking(msg, block.text);
        continue;
      }
      if (toolsPending) {
        toolsPending = false;
        yield _toolProgress();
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
    if (toolsPending) yield _toolProgress();
  }

  Widget _toolProgress() {
    final colorScheme = context.colorScheme;
    return Row(
      spacing: 8,
      children: [
        const ActivityIndicator(size: 14),
        Flexible(
          child: Text(
            context.l10n.aiHubToolInProgress,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _thinking(AiChatTurnMessage msg, String reasoning) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final live = msg.isStreaming && msg.text.isEmpty;
    final caption = AppTextStyle.caption1.of(context);
    return Surface(
      color: context.raisedSurfaceLevel.colorOf(colorScheme),
      shape: AppShape.md,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            expanded: _reasoningExpanded,
            child: PressRegion(
              key: ValueKey('thinking_${msg.id}'),
              onTap: () =>
                  setState(() => _reasoningExpanded = !_reasoningExpanded),
              shape: AppShape.md,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  spacing: 6,
                  children: [
                    if (live)
                      const ActivityIndicator(size: 14)
                    else
                      GlyphIcon(
                        AppGlyphs.bolt,
                        size: 14,
                        color: colorScheme.primary,
                      ),
                    Expanded(
                      child: Text(
                        live
                            ? l10n.aiHubThinkingInProgress
                            : l10n.aiHubThinkingLabel,
                        style: AppTextStyle.caption1
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ),
                    Text(
                      _reasoningExpanded
                          ? l10n.aiHubCollapseAction
                          : l10n.aiHubExpandAction,
                      style: caption.copyWith(color: colorScheme.primary),
                    ),
                    GlyphIcon(
                      _reasoningExpanded
                          ? AppGlyphs.chevronUp
                          : AppGlyphs.chevronDown,
                      size: 14,
                      color: colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_reasoningExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: SelectableText(
                reasoning.trim(),
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
              ),
            ),
        ],
      ),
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

    return _MessageSide(
      name: widget.persona.name,
      assistant: widget.persona,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: widget.compact ? 10 : 14,
        children: [
          if (msg.isStreaming && !hasText && !hasReasoning && !hasTools)
            Row(
              spacing: 8,
              children: [
                const ActivityIndicator(size: 16),
                Text(
                  l10n.aiHubThinkingInProgress,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ..._replyContent(msg),
          if (msg.isError)
            Semantics(
              liveRegion: true,
              child: Card(
                radius: AppCorner.md,
                inert: true,
                isError: true,
                padding: figureCardPadding,
                child: Row(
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
                            ? l10n.aiHubRequestFailed(msg.errorMessage!.trim())
                            : l10n.commonErrorRetry,
                        style: AppTextStyle.footnote
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              if (msg.isStreaming)
                IconButton(
                  key: ValueKey('stop_${msg.id}'),
                  tooltip: l10n.aiHubStopGenerating,
                  icon: const GlyphIcon(AppGlyphs.block, size: 18),
                  onPressed: () => ref
                      .read(aiAssistantControllerProvider.notifier)
                      .stopGenerating(),
                ),
              if (!msg.isStreaming && hasText)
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
              if (!widget.isGenerating &&
                  !msg.isStreaming &&
                  widget.isLastMessage)
                IconButton(
                  key: ValueKey('delete_${msg.id}'),
                  tooltip: l10n.aiHubTurnDeleteTitle,
                  icon: const GlyphIcon(AppGlyphs.delete, size: 15),
                  onPressed: () => unawaited(_confirmDeleteTurn(msg.id)),
                ),
              if (!widget.isGenerating && !msg.isStreaming)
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
          ),
        ],
      ),
    );
  }
}

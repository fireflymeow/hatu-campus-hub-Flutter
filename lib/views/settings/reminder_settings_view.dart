import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/reminder/reminder_models.dart';
import 'package:hatucampushub/data/reminder/reminder_ports.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/settings/settings_list.dart';
import 'package:prism_ui/prism_ui.dart';

/// 快捷节点，其余取值走自定义输入。
const reminderQuickNodes = [30, 15, 10, 5];

enum ReminderNodeIssue { minuteRange, limit, duplicate, empty }

final _reminderNodePattern = RegExp(r'^[0-9]{1,3}$');

/// 把自定义输入并入节点列表。只接受 1–120 的整数分钟，最多 4 个不同节点。
({List<int>? nodes, ReminderNodeIssue? issue}) addReminderNode(
  List<int> current,
  String input,
) {
  final text = input.trim();
  final minutes = _reminderNodePattern.hasMatch(text) ? int.parse(text) : null;
  if (minutes == null || minutes < 1 || minutes > 120) {
    return (nodes: null, issue: ReminderNodeIssue.minuteRange);
  }
  if (current.contains(minutes)) {
    return (nodes: null, issue: ReminderNodeIssue.duplicate);
  }
  final next = [...current, minutes]..sort((a, b) => b.compareTo(a));
  if (next.length > 4) return (nodes: null, issue: ReminderNodeIssue.limit);
  return (nodes: next, issue: null);
}

class ReminderSettingsView extends ConsumerStatefulWidget {
  const ReminderSettingsView({super.key});

  @override
  ConsumerState<ReminderSettingsView> createState() =>
      _ReminderSettingsViewState();
}

class _ReminderSettingsViewState extends ConsumerState<ReminderSettingsView>
    with WidgetsBindingObserver {
  final _menuRefresh = ValueNotifier<int>(0);
  ReminderSettings? _settings;
  String? _message;
  var _whyOpen = false;
  var _persistEpoch = 0;
  var _settledEpoch = 0;

  /// 仍有写入未落盘；此时界面保留乐观值。
  bool get _persisting => _settledEpoch < _persistEpoch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _menuRefresh.dispose();
    super.dispose();
  }

  /// 系统设置或授权对话框关闭回来时，权限状态与已保存节点都会变。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref
      ..invalidate(reminderSettingsProvider)
      ..invalidate(reminderDiagnosticsProvider);
    // 在途写入的乐观值先保留，否则界面会闪回旧设置再跳回来。
    if (_settings != null && !_persisting) setState(() => _settings = null);
  }

  void _apply(ReminderSettings next) {
    setState(() {
      _settings = next;
      _message = null;
    });
    // 多选菜单 keepsOpen 常驻，靠它刷新勾选态。
    _menuRefresh.value++;
    unawaited(_persist(next));
  }

  Future<void> _persist(ReminderSettings next) async {
    final epoch = ++_persistEpoch;
    final failed = context.l10n.reminderSettingsSaveFailed;
    try {
      final controller = await ref.read(reminderControllerProvider.future);
      await controller.updateSettings(next);
      if (epoch > _settledEpoch) _settledEpoch = epoch;
    } on Object {
      if (epoch > _settledEpoch) _settledEpoch = epoch;
      // 过期请求的失败不覆盖更新的乐观值，也不把正确设置标红。
      if (!mounted || epoch != _persistEpoch) return;
      setState(() {
        // 落盘失败时回到已保存的值，避免界面显示未生效的设置。
        _settings = null;
        _message = failed;
      });
    }
  }

  void _toggleNode(int minutes) {
    final l10n = context.l10n;
    final settings = _settings ?? ref.read(reminderSettingsProvider).value;
    if (settings == null) return;
    final selected = settings.nodesMinutes.contains(minutes);
    if (selected && settings.nodesMinutes.length == 1) {
      setState(() => _message = l10n.reminderNodeEmpty);
      return;
    }
    final nodes = [...settings.nodesMinutes];
    if (selected) {
      nodes.remove(minutes);
    } else {
      if (nodes.length >= 4) {
        setState(() => _message = l10n.reminderNodeLimit);
        return;
      }
      nodes.add(minutes);
    }
    _apply(
      ReminderSettings(
        enabled: settings.enabled,
        nodesMinutes: nodes,
        liveUpdatesEnabled: settings.liveUpdatesEnabled,
        hideLockScreenDetails: settings.hideLockScreenDetails,
      ),
    );
  }

  Future<void> _openPermission(ReminderPermission permission) async {
    final l10n = context.l10n;
    try {
      final controller = await ref.read(reminderControllerProvider.future);
      await controller.openPermissionSettings(permission);
    } on Object {
      if (!mounted) return;
      setState(() => _message = l10n.reminderSystemSettingsUnavailable);
    }
    if (mounted) ref.invalidate(reminderDiagnosticsProvider);
  }

  Future<void> _requestNotifications() async {
    try {
      await ref.read(reminderPlatformProvider).requestNotificationPermission();
    } on Object {
      // 系统对话框拒绝或通道不可用都不该打断设置页，状态由诊断面板反映。
    }
    if (mounted) ref.invalidate(reminderDiagnosticsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settingsAsync = ref.watch(reminderSettingsProvider);
    final diagnostics = ref.watch(reminderDiagnosticsProvider).value;
    final settings = _settings ?? settingsAsync.value;
    return PageScaffold(
      title: l10n.settingsEntryReminders,
      body: settings == null
          ? settingsAsync.hasError
                ? _RetryBody(
                    message: l10n.reminderSettingsLoadFailed,
                    onRetry: () => ref.invalidate(reminderSettingsProvider),
                  )
                : const Center(child: ActivityIndicator())
          : SettingsList(
              children: [
                _masterCard(context, settings),
                const SizedBox(height: infoSectionSpacing),
                Semantics(
                  enabled: settings.enabled,
                  child: ExcludeFocus(
                    excluding: !settings.enabled,
                    child: IgnorePointer(
                      ignoring: !settings.enabled,
                      child: Opacity(
                        opacity: settings.enabled ? 1 : 0.38,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _nodesSection(context, settings),
                            _displaySection(context, settings),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (diagnostics != null)
                  generateSection(
                    title: l10n.reminderPermissionsTitle,
                    items: _permissionRows(diagnostics, settings),
                  ),
                _helpEntry(context, diagnostics),
              ],
            ),
    );
  }

  Widget _masterCard(BuildContext context, ReminderSettings settings) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final hint = settings.enabled
        ? l10n.reminderMasterEnabledHint
        : l10n.reminderMasterDisabledHint;

    void toggle() => _apply(
      ReminderSettings(
        enabled: !settings.enabled,
        nodesMinutes: settings.nodesMinutes,
        liveUpdatesEnabled: settings.liveUpdatesEnabled,
        hideLockScreenDetails: settings.hideLockScreenDetails,
      ),
    );

    return Card(
      key: const ValueKey('reminder-master-card'),
      radius: AppCorner.lg,
      padding: figureCardPadding,
      onPressed: toggle,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: GlyphIcon(HatuGlyphs.bell, color: colorScheme.primary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  l10n.reminderMasterSwitch,
                  style: AppTextStyle.headline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                Text(
                  l10n.reminderMasterSubtitle,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: GlyphIcon(
                          settings.enabled
                              ? AppGlyphs.checkCircle
                              : AppGlyphs.block,
                          size: footnoteGlyphSize,
                          color: settings.enabled
                              ? colorScheme.success
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          hint,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Switch(
              value: settings.enabled,
              onChanged: (_) => toggle(),
              semanticLabel: l10n.reminderMasterSwitch,
            ),
          ),
        ],
      ),
    );
  }

  Widget _nodesSection(BuildContext context, ReminderSettings settings) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListHeader(
          title: l10n.reminderNodesTitle,
          caption: l10n.reminderNodesSubtitle,
          atTop: true,
        ),
        _nodeSelector(context, settings),
        if (_message != null)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: context.listInsets.leading,
              end: context.listInsets.leading,
              top: 8,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _message!,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: context.colorScheme.error),
              ),
            ),
          ),
      ],
    );
  }

  /// 节点多选下拉：收起态行内展示已选摘要，展开为锚定弹出菜单。
  /// 菜单项常驻开启（keepsOpen）以连续多选；最少 1 个、最多 4 个节点的
  /// 约束通过禁用不可选项前置拦截，自定义输入的重复/超范围/超上限错误
  /// 则在输入弹窗内联提示。
  Widget _nodeSelector(BuildContext context, ReminderSettings settings) {
    final l10n = context.l10n;
    PopupOpen? openMenu;
    return generateGroup([
      DecorationListItem(
        key: const ValueKey('reminder-nodes-selector'),
        title: Text(
          l10n.reminderNodesSelectedTemplate(
            settings.nodesMinutes
                .map(l10n.scheduleReminderBeforeTemplate)
                .join(l10n.reminderNodesSeparator),
          ),
        ),
        onPressed: () => openMenu?.call(),
        trailing: PopupAnchor(
          targetBuilder: (open) {
            openMenu = open;
            return TextButton(
              key: const ValueKey('reminder-nodes-picker'),
              onPressed: open,
              style: ButtonStyle.from(
                foregroundColor: context.colorScheme.onSurfaceVariant,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const GlyphIcon(Glyphs.picker),
            );
          },
          popupBuilder: (_) => ValueListenableBuilder<int>(
            valueListenable: _menuRefresh,
            builder: (context, _, _) =>
                PopupMenu(maxVisibleItems: 8, items: _nodeMenuItems(context)),
          ),
        ),
      ),
    ]);
  }

  List<PopupMenuItem> _nodeMenuItems(BuildContext context) {
    final l10n = context.l10n;
    final settings = _settings ?? ref.read(reminderSettingsProvider).value;
    if (settings == null) return const [];
    final nodes = settings.nodesMinutes;
    // 预设节点与已添加的自定义节点合并降序，自定义节点同样以勾选项呈现。
    final minutes = [
      ...reminderQuickNodes,
      ...nodes.where((minute) => !reminderQuickNodes.contains(minute)),
    ]..sort((a, b) => b.compareTo(a));
    return [
      for (final minute in minutes)
        PopupMenuItem(
          label: l10n.scheduleReminderBeforeTemplate(minute),
          checked: nodes.contains(minute),
          keepsOpen: true,
          onPressed: _canToggleNode(nodes, minute)
              ? () => _toggleNode(minute)
              : null,
        ),
      PopupMenuItem(
        label: l10n.reminderNodeCustomLabel,
        section: const PopupMenuSection(),
        onPressed: _openCustomNodeDialog,
      ),
    ];
  }

  bool _canToggleNode(List<int> nodes, int minute) {
    if (nodes.contains(minute)) return nodes.length > 1;
    return nodes.length < 4;
  }

  Future<void> _openCustomNodeDialog() async {
    final settings = _settings ?? ref.read(reminderSettingsProvider).value;
    if (settings == null || !mounted) return;
    final minutes = await showFloatingDialog<int>(
      context: context,
      child: _CustomMinuteDialog(current: settings.nodesMinutes),
    );
    if (minutes == null || !mounted) return;
    // 弹窗打开期间节点可能已变，按最新值复验；极端冲突时静默放弃即可，
    // 因为输入校验已在弹窗内对快照完成。
    final latest = _settings ?? ref.read(reminderSettingsProvider).value;
    if (latest == null) return;
    final (:nodes, :issue) = addReminderNode(latest.nodesMinutes, '$minutes');
    if (nodes == null || issue != null) return;
    _apply(
      ReminderSettings(
        enabled: latest.enabled,
        nodesMinutes: nodes,
        liveUpdatesEnabled: latest.liveUpdatesEnabled,
        hideLockScreenDetails: latest.hideLockScreenDetails,
      ),
    );
  }

  Widget _displaySection(BuildContext context, ReminderSettings settings) {
    final l10n = context.l10n;
    return generateSection(
      title: l10n.reminderDisplaySectionTitle,
      items: [
        DecorationListItem(
          leading: const GlyphIcon(AppGlyphs.bolt),
          title: Text(l10n.reminderLiveUpdates),
          subtitle: Text(l10n.reminderLiveUpdatesSubtitle),
          onPressed: () => _apply(
            ReminderSettings(
              enabled: settings.enabled,
              nodesMinutes: settings.nodesMinutes,
              liveUpdatesEnabled: !settings.liveUpdatesEnabled,
              hideLockScreenDetails: settings.hideLockScreenDetails,
            ),
          ),
          trailing: Switch(
            value: settings.liveUpdatesEnabled,
            onChanged: (enabled) => _apply(
              ReminderSettings(
                enabled: settings.enabled,
                nodesMinutes: settings.nodesMinutes,
                liveUpdatesEnabled: enabled,
                hideLockScreenDetails: settings.hideLockScreenDetails,
              ),
            ),
            semanticLabel: l10n.reminderLiveUpdates,
          ),
        ),
        DecorationListItem(
          leading: const GlyphIcon(AppGlyphs.lock),
          title: Text(l10n.reminderHideDetails),
          subtitle: Text(l10n.reminderHideDetailsSubtitle),
          onPressed: () => _apply(
            ReminderSettings(
              enabled: settings.enabled,
              nodesMinutes: settings.nodesMinutes,
              liveUpdatesEnabled: settings.liveUpdatesEnabled,
              hideLockScreenDetails: !settings.hideLockScreenDetails,
            ),
          ),
          trailing: Switch(
            value: settings.hideLockScreenDetails,
            onChanged: (hidden) => _apply(
              ReminderSettings(
                enabled: settings.enabled,
                nodesMinutes: settings.nodesMinutes,
                liveUpdatesEnabled: settings.liveUpdatesEnabled,
                hideLockScreenDetails: hidden,
              ),
            ),
            semanticLabel: l10n.reminderHideDetails,
          ),
        ),
      ],
    );
  }

  Widget _helpEntry(BuildContext context, ReminderDiagnostics? diagnostics) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    return Padding(
      key: const ValueKey('reminder-help-entry'),
      padding: const EdgeInsets.only(top: infoSectionSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('reminder-help-toggle'),
              onPressed: () => setState(() => _whyOpen = !_whyOpen),
              style: ButtonStyle.from(
                foregroundColor: colorScheme.onSurfaceVariant,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Text(l10n.reminderWhyTitle),
                  GlyphIcon(
                    _whyOpen ? AppGlyphs.chevronUp : AppGlyphs.chevronForward,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          if (_whyOpen) ...[
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: context.listInsets.leading,
                end: context.listInsets.leading,
                top: 4,
              ),
              child: Text(
                l10n.reminderWhyBody,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ),
            if (diagnostics != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: generateGroup([
                  _StatusRow(
                    label: l10n.reminderChannelLabel,
                    value: diagnostics.channelEnabled
                        ? l10n.reminderChannelEnabled
                        : l10n.reminderChannelDisabled,

                    warning: !diagnostics.channelEnabled,
                  ),
                  _StatusRow(
                    label: l10n.reminderScheduleChannelLabel,
                    value: diagnostics.scheduleChannelEnabled
                        ? l10n.reminderScheduleChannelEnabled
                        : l10n.reminderScheduleChannelDisabled,

                    warning: !diagnostics.scheduleChannelEnabled,
                  ),
                  _StatusRow(
                    label: l10n.reminderPromotableLabel,
                    value: switch (diagnostics.promotable) {
                      true => l10n.reminderPromotableYes,
                      false => l10n.reminderPromotableNo,
                      null => l10n.reminderPromotableUnknown,
                    },

                    warning: diagnostics.promotable == false,
                  ),
                  _StatusRow(
                    label: l10n.reminderPromotedLabel,
                    value: diagnostics.actuallyPromoted
                        ? l10n.reminderPromotedYes
                        : l10n.reminderPromotedNo,
                  ),
                ]),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _permissionRows(
    ReminderDiagnostics diagnostics,
    ReminderSettings settings,
  ) {
    final l10n = context.l10n;
    final dataIssue = switch (diagnostics.dataIssue) {
      ReminderDataIssue.noAccount => l10n.reminderDataNoAccount,
      ReminderDataIssue.noSnapshot => l10n.reminderDataNoSnapshot,
      ReminderDataIssue.noSemester => l10n.reminderDataNoSemester,
      ReminderDataIssue.todayNotCovered => l10n.reminderDataTodayNotCovered,
      null => null,
    };
    return [
      _ActionRow(
        label: l10n.reminderNotificationsLabel,
        status: diagnostics.notificationsAllowed
            ? l10n.reminderNotificationsAllowed
            : l10n.reminderNotificationsDenied,
        warning: !diagnostics.notificationsAllowed,
        action: diagnostics.notificationsAllowed
            ? l10n.reminderNotificationsSettings
            : l10n.reminderNotificationsAllow,
        onAction: diagnostics.notificationsAllowed
            ? () => _openPermission(ReminderPermission.notifications)
            : _requestNotifications,
      ),
      _ActionRow(
        label: l10n.reminderExactAlarmLabel,
        status: diagnostics.exactAlarmsAllowed
            ? l10n.reminderExactAlarmAllowed
            : l10n.reminderExactAlarmDenied,
        warning: !diagnostics.exactAlarmsAllowed,
        action: l10n.reminderExactAlarmSettings,
        onAction: () => _openPermission(ReminderPermission.exactAlarms),
      ),
      _ActionRow(
        label: l10n.reminderLiveLabel,
        status: switch ((settings.enabled, settings.liveUpdatesEnabled)) {
          (false, _) => l10n.reminderLiveMasterOff,
          (true, false) => l10n.reminderLiveDisabled,
          (true, true) when !diagnostics.promotionSupported =>
            l10n.reminderLiveUnsupported,
          (true, true) when !diagnostics.promotionAllowed =>
            l10n.reminderLiveNotAllowed,
          _ => l10n.reminderLiveAllowed,
        },
        warning:
            settings.enabled &&
            settings.liveUpdatesEnabled &&
            (!diagnostics.promotionSupported || !diagnostics.promotionAllowed),
        action: diagnostics.promotionSupported
            ? l10n.reminderLiveSettings
            : null,
        onAction: diagnostics.promotionSupported
            ? () => _openPermission(ReminderPermission.promotion)
            : null,
      ),
      if (dataIssue != null)
        _StatusRow(
          label: l10n.reminderDataLabel,
          value: dataIssue,
          warning: true,
        ),
      if (diagnostics.missingTimeCount > 0)
        _StatusRow(
          label: l10n.reminderMissingTimeLabel,
          value: l10n.reminderMissingTimeTemplate(diagnostics.missingTimeCount),
          warning: true,
        ),
    ];
  }
}

/// 权限行：左侧标题与状态说明，右侧 trailing tonal 入口，整行也可点。
///
/// 尾槽高度受限（56dp），大字号下按钮会被截断，窄屏下按钮又会挤压状态文本，
/// 因此降级为状态说明下方堆叠；降级布局仍属于同一行，不回退为松散链接。
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    required this.status,
    this.warning = false,
    this.action,
    this.onAction,
  });

  final String label, status;
  final bool warning;
  final String? action;
  final VoidCallback? onAction;

  /// 低于此宽度或超出此字号倍率时按钮进入副标题堆叠区。
  static const _stackedMaxWidth = 350.0;
  static const _trailingMaxScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final width = MediaQuery.sizeOf(context).width;
    final stacked = width < _stackedMaxWidth || textScale > _trailingMaxScale;
    final statusText = Text(
      status,
      style: AppTextStyle.footnote
          .of(context, emphasized: warning)
          .copyWith(
            color: warning
                ? context.colorScheme.warning
                : context.colorScheme.onSurfaceVariant,
          ),
    );
    final actionButton = action == null
        ? null
        : TonalButton(
            size: TonalButtonSize.section,
            label: action!,
            onPressed: onAction,
          );
    return DecorationListItem(
      title: Text(label),
      subtitle: !stacked
          ? statusText
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                statusText,
                if (actionButton != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: actionButton,
                  ),
              ],
            ),
      trailing: stacked ? null : actionButton,
      onPressed: onAction,
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    this.warning = false,
  });

  final String label, value;

  /// 失效态用 warning 强调色与加粗字重，正常态保持克制。
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return DecorationListItem(
      title: Text(label),
      subtitle: Text(
        value,
        style: AppTextStyle.footnote
            .of(context, emphasized: warning)
            .copyWith(
              color: warning
                  ? context.colorScheme.warning
                  : context.colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

/// 自定义节点输入弹窗：回车或右侧动作提交，校验错误在弹窗内联提示，
/// 成功后该分钟值并入下拉选项且保持选中。
class _CustomMinuteDialog extends StatefulWidget {
  const _CustomMinuteDialog({required this.current});

  final List<int> current;

  @override
  State<_CustomMinuteDialog> createState() => _CustomMinuteDialogState();
}

class _CustomMinuteDialogState extends State<_CustomMinuteDialog> {
  late final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = context.l10n;
    final (:nodes, :issue) = addReminderNode(widget.current, _controller.text);
    if (nodes == null) {
      setState(() {
        _errorText = switch (issue!) {
          ReminderNodeIssue.minuteRange => l10n.reminderNodeMinuteRange,
          ReminderNodeIssue.limit => l10n.reminderNodeLimit,
          ReminderNodeIssue.duplicate => l10n.reminderNodeDuplicate,
          ReminderNodeIssue.empty => l10n.reminderNodeEmpty,
        };
      });
      return;
    }
    Navigator.of(context).pop(int.parse(_controller.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: l10n.reminderNodeAdd,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.uiCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.reminderNodeAdd)),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          TextField(
            key: const ValueKey('reminder-custom-minute-field'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(hintText: l10n.reminderNodeCustomLabel),
            onSubmitted: (_) => _submit(),
          ),
          if (_errorText != null)
            Text(
              _errorText!,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: context.colorScheme.error),
            ),
        ],
      ),
    );
  }
}

class _RetryBody extends StatelessWidget {
  const _RetryBody({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(message),
          TextButton(
            onPressed: onRetry,
            child: Text(context.l10n.settingsAppearanceRetry),
          ),
        ],
      ),
    );
  }
}

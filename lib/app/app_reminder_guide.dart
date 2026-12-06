import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/reminder/reminder_providers.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:prism_ui/prism_ui.dart';

/// 首次同步成功后询问通知授权，挂在应用根层。
///
/// 引导状态与「未授权」判定都在提醒数据层完成；这里只负责显示一次，
/// 并把用户的选择交回 [ReminderController.finishPermissionGuide]。
class AppReminderGuide extends ConsumerStatefulWidget {
  const AppReminderGuide({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppReminderGuide> createState() => _AppReminderGuideState();
}

class _AppReminderGuideState extends ConsumerState<AppReminderGuide> {
  String? _offeredAccount;
  var _inProgress = false;
  var _scheduled = false;
  ModalRoute<dynamic>? _dialogRoute;
  var _dismissed = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(reminderPermissionGuideProvider, (_, next) {
      // 引导被消费后才允许换账号再弹一次。
      if (next.value != true) _offeredAccount = null;
      _schedule();
    }, fireImmediately: true);
    ref.listenManual(
      appStateProvider.select((s) {
        final a = s.value;
        return a == null ? null : (a.webLoginOpen, a.authenticated, a.account);
      }),
      (_, next) {
        if (next == null) return;
        final (webLoginOpen, authenticated, account) = next;
        // 登出、账号清空或网页登录时收起残留的说明框。
        if (webLoginOpen || !authenticated || account.isEmpty) {
          _dismiss();
        }
      },
    );
  }

  /// 用户没作答就关掉弹窗：不消费引导，登录后仍可再提示。
  void _dismiss() {
    final route = _dialogRoute;
    if (route == null || !route.isActive) return;
    _dialogRoute = null;
    _dismissed = true;
    _offeredAccount = null;
    final navigator = route.navigator;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) navigator?.removeRoute(route);
    });
  }

  void _schedule() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _reconcile();
    });
    binding.ensureVisualUpdate();
  }

  void _reconcile() {
    if (_inProgress) return;
    if (ref.read(reminderPermissionGuideProvider).value != true) return;
    final account = ref.read(appStateProvider).value?.account ?? '';
    if (account.isEmpty || account == _offeredAccount) return;
    unawaited(_ask(account));
  }

  Future<void> _ask(String account) async {
    _inProgress = true;
    _offeredAccount = account;
    _dismissed = false;
    final l10n = context.l10n;
    try {
      final allow = await showFloatingDialog<bool>(
        context: context,
        child: Builder(
          builder: (dialogContext) {
            _dialogRoute = ModalRoute.of(dialogContext);
            final colorScheme = dialogContext.colorScheme;
            return AlertDialog(
              title: l10n.reminderGuideTitle,
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(l10n.reminderGuideDecline),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(l10n.reminderGuideAllow),
                ),
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Text(l10n.reminderGuideBody),
                  Text(
                    l10n.reminderGuideNote,
                    style: AppTextStyle.footnote
                        .of(dialogContext)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            );
          },
        ),
      );
      _dialogRoute = null;
      if (!mounted || _dismissed) return;
      final controller = await ref.read(reminderControllerProvider.future);
      await controller.finishPermissionGuide(account, request: allow == true);
      if (mounted) ref.invalidate(reminderPermissionGuideProvider);
    } on Object {
      // 弹窗或写入抛错时清掉已提示账号：后续调度仍可重试，不再整会话沉默。
      _offeredAccount = null;
    } finally {
      _dialogRoute = null;
      _inProgress = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

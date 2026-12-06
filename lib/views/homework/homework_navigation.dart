import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_controller.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_web_session.dart';
import 'package:hatucampushub/data/homework/homework_platform_runner.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/homework_transport.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/ityxb_plugin.dart';
import 'package:hatucampushub/data/ityxb/ityxb_controller.dart';
import 'package:hatucampushub/data/ityxb/ityxb_web_session.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/l10n/security_localizations.dart';
import 'package:prism_ui/prism_ui.dart';

import 'homework_web_view.dart';

/// 通用作业平台插件登录流：支持自动轮询型插件，并为非纯自动插件保留手动确认兜底。
Future<void> openHomeworkPluginLogin(
  BuildContext context,
  HomeworkPlatformSession session,
  HomeworkWebPort port,
) async {
  final manifest = session.manifest;
  final accept = session.beginLoginCallback();
  final token = CancelToken();
  final autoOnly = manifest.id == chaoxingPluginId;
  final l10n = context.l10n;
  Future<void>? preparation;
  final String? rawSession;
  try {
    rawSession = await BaseNavigator.push<String>(
      context,
      HomeworkWebView(
        title: manifest.loginTitle,
        uri: Uri.parse(manifest.loginUrl),
        userAgent: manifest.userAgent,
        loginHint: switch (manifest.id) {
          chaoxingPluginId => l10n.homeworkCxLoginHint,
          ityxbPluginId => l10n.homeworkItyxbLoginHint,
          _ => manifest.loginHint,
        },
        prepare: () => preparation = session.prepareWebLogin(port),
        waitForLogin: (address) =>
            _waitForPluginLogin(session, port, address, token),
        capture: autoOnly ? null : () => session.captureWebSession(port),
        allowedHttpHostSuffixes: manifest.trustedHttpHosts,
      ),
    );
  } finally {
    token.cancel();
    try {
      // 关闭后等旧清理退出，再允许同一入口打开新的登录页。
      await preparation;
    } on Exception {
      // 网页宿主已显示清理失败。
    }
  }
  if (rawSession == null || !context.mounted) return;
  final accepted = rawSession;
  final refreshing = runHomeworkRequest(() => accept(accepted));
  if (manifest.supports(HomeworkPluginCapability.postLoginCredentialPrompt)) {
    // 弹窗等待期间刷新可能失败，先挂载错误处理，避免成为未处理的异步异常；
    // 原 Future 仍保留错误，弹窗结束后照旧抛出。
    unawaited(refreshing.catchError((Object _) {}));
    final credentials =
        await showFloatingDialog<({String user, String password})>(
          context: context,
          child: _PlatformCredentialSaveDialog(manifest: manifest),
        );
    if (credentials != null && context.mounted) {
      await runHomeworkRequest(
        () => session.saveCredentials(credentials.user, credentials.password),
      );
    }
  }
  await refreshing;
}

Future<String> _waitForPluginLogin(
  HomeworkPlatformSession session,
  HomeworkWebPort port,
  Uri? Function() address,
  CancelToken token,
) async {
  final result = await session.waitForWebLogin(port, address, token);
  if (result != null) return result;
  // 该插件采用手动点击「登录完成」模式，保持轮询挂起直至页面关闭并取消 token。
  final completer = Completer<String>();
  unawaited(
    token.whenCancel.then((error) {
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
    }),
  );
  return completer.future;
}

Future<void> openChaoxingLogin(
  BuildContext context,
  ChaoxingController controller,
  HomeworkWebPort port,
) async {
  final accept = controller.loginCallback();
  final token = CancelToken();
  final session = ChaoxingWebSession(port);
  final l10n = context.l10n;
  Future<void>? preparation;
  final String? cookie;
  try {
    cookie = await BaseNavigator.push<String>(
      context,
      HomeworkWebView(
        title: l10n.homeworkCxLogin,
        uri: Uri.parse(cxLoginUrl),
        userAgent: homeworkDesktopUa,
        loginHint: l10n.homeworkCxLoginHint,
        prepare: () => preparation = session.prepareLogin(),
        waitForLogin: (address) => session.waitForLogin(address, token),
        allowedHttpHostSuffixes: chaoxingTrustedHttpHostSuffixes,
      ),
    );
  } finally {
    token.cancel();
    try {
      // 关闭后等旧清理退出，再允许同一入口打开新的登录页。
      await preparation;
    } on Exception {
      // 网页宿主已显示清理失败。
    }
  }
  if (cookie case final accepted? when context.mounted) {
    await runHomeworkRequest(() => accept(accepted));
  }
}

Future<void> openItyxbLogin(
  BuildContext context,
  ItyxbController controller,
  HomeworkWebPort port,
) async {
  final accept = controller.loginCallback();
  final token = CancelToken();
  final session = ItyxbWebSession(port);
  final l10n = context.l10n;
  Future<void>? preparation;
  final String? cookie;
  try {
    cookie = await BaseNavigator.push<String>(
      context,
      HomeworkWebView(
        title: l10n.homeworkItyxbLogin,
        uri: ItyxbWebSession.loginUri,
        userAgent: homeworkDesktopUa,
        loginHint: l10n.homeworkItyxbLoginHint,
        prepare: () => preparation = session.prepareLogin(),
        waitForLogin: (address) => session.waitForLogin(
          address,
          token,
          validateSession: controller.repo.validateSession,
        ),
        allowedHttpHostSuffixes: ityxbTrustedHttpHostSuffixes,
        capture: () async {
          final cookie = await session.capture();
          return cookie != null && controller.validCookie(cookie)
              ? cookie
              : null;
        },
      ),
    );
  } finally {
    token.cancel();
    try {
      await preparation;
    } on Exception {
      // 网页宿主已显示清理失败。
    }
  }
  if (cookie case final accepted? when context.mounted) {
    final refreshing = runHomeworkRequest(() => accept(accepted));
    // 弹窗等待期间刷新可能失败，先挂载错误处理，避免成为未处理的异步异常；
    // 原 Future 仍保留错误，弹窗结束后照旧按复验得到的 Cookie 抛出。
    unawaited(refreshing.catchError((Object _) {}));
    final credentials =
        await showFloatingDialog<({String user, String password})>(
          context: context,
          child: _PlatformCredentialSaveDialog(manifest: ityxbPluginManifest),
        );
    if (credentials != null && context.mounted) {
      await runHomeworkRequest(
        () => controller.saveAccount(credentials.user, credentials.password),
      );
    }
    await refreshing;
  }
}

Future<void> runHomeworkRequest(Future<void> Function() action) async {
  try {
    await action();
  } on DioException catch (error) {
    if (!CancelToken.isCancel(error)) rethrow;
  }
}

class _PlatformCredentialSaveDialog extends StatefulWidget {
  const _PlatformCredentialSaveDialog({required this.manifest});

  final HomeworkPluginManifest manifest;

  @override
  State<_PlatformCredentialSaveDialog> createState() =>
      _PlatformCredentialSaveDialogState();
}

class _PlatformCredentialSaveDialogState
    extends State<_PlatformCredentialSaveDialog> {
  String _user = '';
  String _password = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final manifest = widget.manifest;
    final canSave = _user.isNotEmpty && _password.trim().isNotEmpty;
    final isItyxb = manifest.id == ityxbPluginId;
    final body = isItyxb
        ? l10n.ityxbCredentialSaveBody()
        : (manifest.passwordGuide ??
              l10n.homeworkCredentialSaveFallbackBodyTemplate(manifest.name));
    final accountHint = isItyxb
        ? l10n.coreHomeworkItyxbAccount
        : manifest.accountHint;

    return AlertDialog(
      title: l10n.coreHomeworkItyxbSaveTitle,
      hasFields: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.coreActionDontSave),
        ),
        TextButton(
          key: ValueKey(canSave),
          onPressed: canSave
              ? () => Navigator.pop(context, (user: _user, password: _password))
              : null,
          child: Text(l10n.coreActionSave),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: infoSectionContentGap,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(body),
          TextField(
            decoration: InputDecoration(hintText: accountHint),
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onChanged: (value) => setState(() => _user = value.trim()),
          ),
          TextField(
            decoration: InputDecoration(
              hintText: l10n.coreHomeworkItyxbPassword,
            ),
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            onChanged: (value) => setState(() => _password = value),
          ),
        ],
      ),
    );
  }
}

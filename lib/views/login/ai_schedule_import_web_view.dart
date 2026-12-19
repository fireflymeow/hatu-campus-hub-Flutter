import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/core/school_clock.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/data/login/school_origin.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/plugins/runtime/ai_schedule_extractor.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_js_sandbox.dart';
import 'package:hatucampushub/data/plugins/runtime/plugin_timetable_store.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/ui/page/web_view_bootstrap.dart';
import 'package:hatucampushub/ui/page/web_view_open_in_browser.dart';
import 'package:prism_ui/prism_ui.dart';

/// 判断 `aischedule_js` WebView 的子资源/XHR/Fetch 请求是否应被拦截。
///
/// - 提取期间（[extracting] 为 `true`）：严格仅放行命中 [allowedHosts] 的合法 `https://` 请求，
///   彻底阻断恶意 `jsProvider` / `jsTimer` 在已登录教务页将 Cookie 或 DOM 外传；
/// - 非提取阶段：拒绝 `http://`、`file://`、`content://` 子资源请求。
@visibleForTesting
bool shouldBlockAiScheduleSubresourceRequest({
  required String url,
  required List<String> allowedHosts,
  required bool extracting,
}) {
  final trimmed = url.trim();
  if (extracting) {
    return !isValidHttpsUrl(trimmed) ||
        !isAllowedSchoolUrl(
          trimmed,
          allowedHosts: allowedHosts,
          isMainFrame: true,
        );
  }
  // 普通浏览阶段的 HTTPS 不属于禁用协议，无须解析路径、查询串和片段。
  if (trimmed.startsWith('https://')) return false;
  final scheme = Uri.tryParse(trimmed)?.scheme.toLowerCase() ?? '';
  return scheme == 'http' || scheme == 'file' || scheme == 'content';
}

class AiScheduleImportWebView extends ConsumerStatefulWidget {
  const AiScheduleImportWebView({super.key, required this.suite});

  final HatuPluginSuite suite;

  @override
  ConsumerState<AiScheduleImportWebView> createState() =>
      _AiScheduleImportWebViewState();
}

class _AiScheduleImportWebViewState
    extends ConsumerState<AiScheduleImportWebView> {
  late final SchoolOriginPolicy _policy = SchoolOriginPolicy.fromSuite(
    widget.suite,
  );
  InAppWebViewController? _webView;
  final _openInBrowserUrl = ValueNotifier<String?>(null);
  var _bootstrapStarted = false;
  var _ready = false;
  var _browserAvailable = false;
  var _loading = true;
  var _extracting = false;
  var _failedLoad = false;
  var _closed = false;
  String? _errorMessage;

  TimetableProviderSpec? get _timetableSpec =>
      widget.suite.contributes.timetable;

  @override
  void initState() {
    super.initState();
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    _openInBrowserUrl.value = _resolveInitialUri().toString();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_bootstrapStarted) {
      _bootstrapStarted = true;
      unawaited(_bootstrap());
    }
  }

  @override
  void dispose() {
    _closed = true;
    _openInBrowserUrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      await prepareWebView(context);
      if (_closed || !mounted) return;
      setState(() {
        _browserAvailable = true;
        _ready = true;
      });
    } on Exception {
      if (_closed || !mounted) return;
      setState(() {
        _ready = true;
        _loading = false;
        _errorMessage = context.l10n.loginErrorLoadFailed;
      });
    }
  }

  Uri _resolveInitialUri() {
    final tt = _timetableSpec;
    final candidates = <String>[
      if (tt != null && tt.webLoginUrl.isNotEmpty) tt.webLoginUrl,
      if (tt != null && tt.apiBaseUrl.isNotEmpty) tt.apiBaseUrl,
      for (final host in _policy.allowedHosts)
        'https://${host.startsWith('*.') ? host.substring(2) : host}/',
      _policy.defaultLoginUrl,
    ];
    for (final raw in candidates) {
      final parsed = httpsWebLoginUrl(raw);
      if (parsed != null && _policy.allowsUrl(parsed.toString())) {
        return parsed;
      }
    }
    return Uri.parse(webLoginDefaultUrl);
  }

  Future<void> _stopWebView(InAppWebViewController controller) async {
    try {
      await controller.stopLoading();
    } on Exception {
      // 忽略页面提前销毁时的停止加载异常。
    }
  }

  Future<void> _reload() async {
    final webView = _webView;
    if (webView == null || _extracting || _closed) return;
    setState(() {
      _failedLoad = false;
      _loading = true;
      _errorMessage = null;
    });
    try {
      await webView.reload();
    } on Exception {
      if (_closed || !mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = context.l10n.loginErrorLoadFailed;
      });
    }
  }

  String _resolveParserScript() {
    final tt = _timetableSpec;
    final parser = tt?.jsParser?.trim() ?? '';
    if (parser.isNotEmpty) return parser;
    return tt?.jsScript?.trim() ?? '';
  }

  String _defaultSemesterId(DateTime now) {
    final academicStartYear = now.month >= 8 ? now.year : now.year - 1;
    final term = (now.month >= 8 || now.month == 1) ? 1 : 2;
    return '$academicStartYear-${academicStartYear + 1}-$term';
  }

  ({String html, Object? timerResult}) _decodeBridgeResult(Object? raw) {
    Object? current = raw;
    for (var depth = 0; depth < 2 && current is String; depth++) {
      final trimmed = current.trim();
      if (trimmed.isEmpty) return (html: '', timerResult: null);
      if (!trimmed.startsWith('{') && !trimmed.startsWith('"')) {
        return (html: current, timerResult: null);
      }
      try {
        current = jsonDecode(trimmed);
      } on FormatException {
        return (html: current.toString(), timerResult: null);
      }
    }
    if (current is Map) {
      return (
        html: current['html']?.toString() ?? '',
        timerResult: current['timerResult'],
      );
    }
    return (html: current?.toString() ?? '', timerResult: null);
  }

  TimetableSpecPayload _buildPayloadFromReport({
    required TimetableValidationReport report,
    required TimetableProviderSpec tt,
    required Object? timerResult,
    required DateTime now,
  }) {
    final meta = AiScheduleExtractor.convertAiScheduleOutput(
      parserResult: null,
      timerResult: timerResult,
      semesterId: report.semesterId,
      schoolName: tt.schoolName,
      overrideSemesterStartMonday: tt.semesterStartMonday,
      overrideMaxWeek: report.maxWeek,
      overrideSectionTimes: tt.sectionTimes,
      now: now,
    );

    final seenIds = <String>{};
    final courses = <TimetableCourseDraft>[];
    final periods = <int>{for (final slot in meta.sectionTimes) slot.period};
    final explicitWeekDates = <int, List<WeekDate>>{};

    for (final entry in report.tables.entries) {
      final table = entry.value;
      periods.addAll(table.periods);
      if (report.hasCalendarDates && table.dates.length == 7) {
        explicitWeekDates[entry.key] = table.dates;
      }
      for (final course in table.courses) {
        if (!seenIds.add(course.id)) continue;
        courses.add(
          TimetableCourseDraft(
            id: course.id,
            courseId: course.courseId,
            name: course.name,
            teacher: course.teacher,
            location: course.location,
            dayOfWeek: course.dayOfWeek,
            periods: course.periods,
            weekNumbers: course.weekNumbers,
            teachingWeeks: course.teachingWeeks,
            startTime: course.startTime.isEmpty ? null : course.startTime,
            endTime: course.endTime.isEmpty ? null : course.endTime,
          ),
        );
      }
    }

    final firstWeekDates = report.tables[1]?.dates ?? const <WeekDate>[];
    final resolvedMonday =
        meta.semesterStartMonday ??
        (report.hasCalendarDates && firstWeekDates.isNotEmpty
            ? firstWeekDates.first.date
            : null);

    return TimetableSpecPayload(
      semesterId: report.semesterId,
      currentWeek: report.currentWeek,
      maxWeek: report.maxWeek,
      semesterStartMonday: resolvedMonday,
      explicitWeekDates: explicitWeekDates,
      sectionTimes: meta.sectionTimes,
      periods: periods.toList()..sort(),
      courses: courses,
      notes: meta.notes,
    );
  }

  Future<void> _showRejectedDialog(List<String> errors) async {
    final l10n = context.l10n;
    await showFloatingDialog<void>(
      context: context,
      child: Builder(
        builder: (dialogContext) => AlertDialog(
          title: l10n.aiScheduleRejectedTitle,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.coreActionGotIt),
            ),
          ],
          child: Text(errors.join('\n')),
        ),
      ),
    );
  }

  Future<void> _extractTimetable() async {
    final l10n = context.l10n;
    final webView = _webView;
    final tt = _timetableSpec;
    if (webView == null || _extracting || _closed || tt == null) return;

    final parserScript = _resolveParserScript();
    if (parserScript.isEmpty) {
      setState(() => _errorMessage = l10n.aiScheduleErrorNoParser);
      showAppToast(
        context,
        l10n.aiScheduleErrorNoParser,
        level: BannerLevel.warning,
      );
      return;
    }

    setState(() {
      _extracting = true;
      _errorMessage = null;
    });

    try {
      final bridgeJs = AiScheduleExtractor.buildProviderAndTimerBridgeJs(
        providerScript: tt.jsProvider,
        timerScript: tt.jsTimer,
      );
      final rawBridge = await webView.evaluateJavascript(source: bridgeJs);
      if (!mounted || _closed) return;

      final bridge = _decodeBridgeResult(rawBridge);
      final now = shanghaiTime(DateTime.now());
      final semesterId = _defaultSemesterId(now);
      final sandbox = WebViewPluginJsSandbox();
      final TimetableValidationReport report;
      try {
        report = await AiScheduleExtractor.extractAndValidate(
          sandbox: sandbox,
          parserScript: parserScript,
          html: bridge.html,
          timerScript: tt.jsTimer,
          precomputedTimerResult: bridge.timerResult,
          semesterId: semesterId,
          schoolName: tt.schoolName,
          overrideSemesterStartMonday: tt.semesterStartMonday,
          overrideMaxWeek: tt.maxWeek,
          overrideSectionTimes: tt.sectionTimes,
          now: now,
        );
      } finally {
        await sandbox.dispose();
      }
      if (!mounted || _closed) return;

      if (report.isRejected) {
        setState(() {
          _errorMessage = report.errors.isNotEmpty
              ? report.errors.first
              : l10n.aiScheduleRejectedTitle;
        });
        await _showRejectedDialog(report.errors);
        return;
      }

      final payload = _buildPayloadFromReport(
        report: report,
        tt: tt,
        timerResult: bridge.timerResult,
        now: now,
      );
      final saved = await ref
          .read(pluginTimetableProvider.notifier)
          .savePayload(widget.suite.id, payload, now: now);
      if (!mounted || _closed) return;

      if (saved.isRejected) {
        setState(() {
          _errorMessage = saved.errors.isNotEmpty
              ? saved.errors.first
              : l10n.aiScheduleRejectedTitle;
        });
        await _showRejectedDialog(saved.errors);
        return;
      }

      showAppToast(
        context,
        saved.isFullLive
            ? l10n.aiScheduleSavedFullLiveToast(
                saved.currentWeek,
                saved.maxWeek,
              )
            : l10n.aiScheduleSavedStaticOnlyToast(
                saved.missingRequirements.join('\uFF1B'),
              ),
        level: saved.isFullLive ? BannerLevel.success : BannerLevel.warning,
      );
      Navigator.of(context).pop(true);
    } on Object {
      if (!mounted || _closed) return;
      setState(() => _errorMessage = l10n.aiScheduleExtractFailed);
      showAppToast(
        context,
        l10n.aiScheduleExtractFailed,
        level: BannerLevel.error,
      );
    } finally {
      _extracting = false;
      if (mounted && !_closed) {
        setState(() {});
      }
    }
  }

  late final Widget _browser = _buildWebView();

  Widget _buildWebView() {
    final initialUri = _resolveInitialUri();
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri.uri(initialUri)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        javaScriptBridgeEnabled: false,
        thirdPartyCookiesEnabled: false,
        javaScriptCanOpenWindowsAutomatically: false,
        supportMultipleWindows: false,
        allowFileAccess: false,
        allowContentAccess: false,
        allowFileAccessFromFileURLs: false,
        allowUniversalAccessFromFileURLs: false,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: true,
        regexToCancelSubFramesLoading: r'(?i)^(http|file|content):',
      ),
      onWebViewCreated: (controller) => _webView = controller,
      shouldInterceptRequest: (_, request) async {
        final blocked = shouldBlockAiScheduleSubresourceRequest(
          url: request.url.toString(),
          allowedHosts: _policy.allowedHosts,
          extracting: _extracting,
        );
        if (!blocked) return null;
        return WebResourceResponse(
          contentType: 'text/plain',
          contentEncoding: 'utf-8',
          data: Uint8List(0),
          statusCode: 403,
          reasonPhrase: 'Forbidden',
        );
      },
      shouldOverrideUrlLoading: (_, action) async {
        final url = action.request.url?.toString();
        final allowed = isAllowedSchoolUrl(
          url,
          allowedHosts: _policy.allowedHosts,
          isMainFrame: action.isForMainFrame,
        );
        if (!_closed && allowed) {
          if (action.isForMainFrame && mounted) {
            setState(() {
              _failedLoad = false;
              _loading = true;
              _errorMessage = null;
            });
          }
          return NavigationActionPolicy.ALLOW;
        }
        if (action.isForMainFrame && mounted) {
          setState(() {
            _loading = false;
            _errorMessage = context.l10n.aiScheduleErrorBlockedHost;
          });
        }
        return NavigationActionPolicy.CANCEL;
      },
      onLoadStart: (controller, url) async {
        if (_closed) return;
        if (!_policy.allowsUrl(url?.toString())) {
          if (mounted) {
            setState(() {
              _failedLoad = true;
              _loading = false;
              _errorMessage = context.l10n.aiScheduleErrorBlockedHost;
            });
          }
          await _stopWebView(controller);
          return;
        }
        if (mounted) {
          setState(() {
            _failedLoad = false;
            _loading = true;
            _openInBrowserUrl.value = url?.toString();
          });
        }
      },
      onLoadStop: (_, url) {
        if (_closed || _failedLoad || !_policy.allowsUrl(url?.toString())) {
          return;
        }
        if (mounted) {
          setState(() {
            _loading = false;
            _openInBrowserUrl.value = url?.toString();
          });
        }
      },
      onUpdateVisitedHistory: (_, url, _) {
        if (_closed || !mounted || !_policy.allowsUrl(url?.toString())) return;
        _openInBrowserUrl.value = url?.toString();
      },
      onReceivedError: (_, request, _) {
        if (_closed || request.isForMainFrame != true || !mounted) return;
        setState(() {
          _failedLoad = true;
          _loading = false;
          _errorMessage = context.l10n.loginErrorLoadFailed;
        });
      },
      onReceivedServerTrustAuthRequest: (_, _) async {
        if (!_closed && mounted) {
          setState(() {
            _failedLoad = true;
            _loading = false;
            _errorMessage = context.l10n.loginErrorCertificate;
          });
        }
        return ServerTrustAuthResponse(
          action: ServerTrustAuthResponseAction.CANCEL,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final canReload = _webView != null && !_extracting;
    final canExtract =
        _ready && _browserAvailable && !_extracting && _webView != null;
    final bannerText = _extracting
        ? l10n.aiScheduleExtracting
        : (_errorMessage ?? l10n.aiScheduleHintReady);

    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _closed = true;
      },
      child: PageScaffold(
        title: l10n.aiScheduleTitle(
          _timetableSpec?.schoolName ?? widget.suite.name,
        ),
        floatingBar: false,
        isLoading: (_loading && _ready && _browserAvailable) || _extracting,
        actions: [
          TonalButtonGroup(
            children: [
              WebViewOpenInBrowserButton(
                currentUrl: _openInBrowserUrl,
                readUrl: () async => (await _webView?.getUrl())?.toString(),
              ),
              IconButton(
                key: ValueKey(('aiScheduleReload', canReload)),
                tooltip: l10n.loginReload,
                onPressed: canReload ? () => unawaited(_reload()) : null,
                icon: const BarItemGlyph(child: GlyphIcon(AppGlyphs.refresh)),
              ),
            ],
          ),
        ],
        body: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: context.contentTopPadding),
                  child: !_ready
                      ? const Center(child: ActivityIndicator())
                      : _browserAvailable
                      ? _browser
                      : const SizedBox.shrink(),
                ),
              ),
              if (!keyboardVisible)
                Padding(
                  padding: context.listInsets.page(
                    top: infoSectionContentGap,
                    bottom: context.bottomInset + infoSectionContentGap,
                  ),
                  child: Row(
                    spacing: infoSectionContentGap,
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            bannerText,
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(
                                  color: _errorMessage == null || _extracting
                                      ? colorScheme.onSurfaceVariant
                                      : colorScheme.error,
                                ),
                          ),
                        ),
                      ),
                      FilledButton(
                        key: ValueKey(canExtract),
                        onPressed: canExtract
                            ? () => unawaited(_extractTimetable())
                            : null,
                        child: Text(l10n.aiScheduleExtractAction),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

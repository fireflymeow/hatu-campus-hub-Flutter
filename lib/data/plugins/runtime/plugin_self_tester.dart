import 'dart:ui' show Locale;

import 'package:dio/dio.dart';

import '../../../l10n/l10n.dart';

import '../../core/school_clock.dart';
import '../plugin_package.dart';

AppLocalizations get _l10n => lookupAppLocalizations(const Locale('zh'));

/// 单条插件自检结果项。
class PluginSelfTestItem {
  const PluginSelfTestItem({
    required this.label,
    required this.passed,
    required this.detail,
    this.warningOnly = false,
  });

  final String label;
  final bool passed;
  final String detail;
  final bool warningOnly;
}

/// 完整的插件套组自检报告。
class PluginSelfTestReport {
  const PluginSelfTestReport({
    required this.suiteId,
    required this.items,
    required this.allPassed,
    required this.testedAt,
  });

  final String suiteId;
  final List<PluginSelfTestItem> items;
  final bool allPassed;
  final DateTime testedAt;

  bool get hasWarnings => items.any((item) => !item.passed || item.warningOnly);
}

/// 插件套组安装前后五项静态+轻量探测自检器。
class PluginSelfTester {
  PluginSelfTester({Dio? dio, DateTime Function()? clock})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 4),
              receiveTimeout: const Duration(seconds: 4),
              followRedirects: false,
            ),
          ),
      _clock = clock ?? DateTime.now;

  final Dio _dio;
  final DateTime Function() _clock;

  Future<PluginSelfTestReport> run(
    HatuPluginSuite suite, {
    bool skipNetworkProbe = false,
  }) async {
    final items = <PluginSelfTestItem>[];

    // 1. 套组 Schema 与元数据检查。
    final roundtrip = HatuPluginSuite.tryParseMap(suite.toJson());
    final schemaOk =
        roundtrip.error == null &&
        roundtrip.suite != null &&
        suite.contributes.isNotEmpty;
    items.add(
      PluginSelfTestItem(
        label: _l10n.pluginSelfTestSchemaLabel,
        passed: schemaOk,
        detail: schemaOk
            ? _l10n.pluginSelfTestSchemaPassDetail(
                suite.schemaVersion,
                suite.effectiveAllowedHosts.length,
              )
            : (roundtrip.error ?? _l10n.pluginSelfTestSchemaRoundTripFailed),
      ),
    );

    // 2. 课表能力与实时合规预测（若包含 timetable）。
    final tt = suite.contributes.timetable;
    if (tt != null) {
      final inspection = TimetableSpecValidator.inspectProviderSpec(tt);
      var driverValid = true;
      var driverDetail = '';
      if (tt.driver == 'aischedule_js' &&
          (tt.jsParser?.trim().isEmpty ?? true) &&
          (tt.jsScript?.trim().isEmpty ?? true)) {
        driverValid = false;
        driverDetail = _l10n.pluginSelfTestTimetableMissingJsParser;
      } else if (tt.driver == 'static' && tt.staticData == null) {
        driverValid = false;
        driverDetail = _l10n.pluginSelfTestTimetableMissingStaticData;
      }
      if (!driverValid) {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestTimetableProviderLabel(tt.driver),
            passed: false,
            detail: driverDetail,
          ),
        );
      } else if (inspection.isRejected) {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestTimetableProviderLabel(tt.driver),
            passed: false,
            detail: inspection.errors.join('；'),
          ),
        );
      } else if (inspection.predictedLevel ==
          TimetableComplianceLevel.fullLive) {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestTimetableProviderLabel(tt.driver),
            passed: true,
            detail: _l10n.pluginSelfTestTimetableRealtimeReady,
          ),
        );
      } else {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestTimetableProviderLabel(tt.driver),
            passed: true,
            warningOnly: true,
            detail: _l10n.pluginSelfTestTimetableStaticOnly(
              inspection.missingRequirements.join('；'),
            ),
          ),
        );
      }
    }

    // 3. 功能区节点唯一性与模板配置检查。
    if (suite.contributes.featureSections.isNotEmpty) {
      final seenNodes = <String>{};
      var duplicateNode = '';
      var invalidNodeConfig = '';
      for (final section in suite.contributes.featureSections) {
        for (final node in section.nodes) {
          if (!seenNodes.add(node.id)) {
            duplicateNode = node.id;
            break;
          }
          if (node.template == FeatureTemplateKind.webview &&
              node.driver == null) {
            final rawUrl = node.config['url']?.toString().trim() ?? '';
            if (rawUrl.isEmpty || !isValidHttpsUrl(rawUrl)) {
              invalidNodeConfig = _l10n.pluginSelfTestWebNodeInvalidUrl(
                node.id,
              );
              break;
            }
          }
          if (node.template == FeatureTemplateKind.externalLink) {
            final deep = node.config['deepLinkUrl']?.toString().trim() ?? '';
            final fallback =
                (node.config['fallbackUrl'] ?? node.config['url'])
                    ?.toString()
                    .trim() ??
                '';
            if (deep.isEmpty && fallback.isEmpty) {
              invalidNodeConfig = _l10n.pluginSelfTestExternalNodeMissingUrl(
                node.id,
              );
              break;
            }
          }
        }
        if (duplicateNode.isNotEmpty || invalidNodeConfig.isNotEmpty) break;
      }

      if (duplicateNode.isNotEmpty) {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestFeatureNodesLabel(
              suite.featureNodeCount,
            ),
            passed: false,
            detail: _l10n.pluginSelfTestDuplicateFeatureNode(duplicateNode),
          ),
        );
      } else if (invalidNodeConfig.isNotEmpty) {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestFeatureNodesLabel(
              suite.featureNodeCount,
            ),
            passed: false,
            detail: invalidNodeConfig,
          ),
        );
      } else {
        items.add(
          PluginSelfTestItem(
            label: _l10n.pluginSelfTestFeatureNodesLabel(
              suite.featureNodeCount,
            ),
            passed: true,
            detail: _l10n.pluginSelfTestFeatureNodesPassDetail(
              suite.contributes.featureSections.length,
              suite.featureNodeCount,
            ),
          ),
        );
      }
    }

    // 4. 作业供应商配置检查。
    if (suite.contributes.homeworkProviders.isNotEmpty) {
      final seenHwIds = <String>{};
      String? hwError;
      for (final hw in suite.contributes.homeworkProviders) {
        if (!seenHwIds.add(hw.id)) {
          hwError = _l10n.pluginSelfTestDuplicateHomeworkProvider(hw.id);
          break;
        }
        if (hw.driver == HomeworkDriverKind.declarative &&
            !isValidHttpsUrl(hw.coursesEndpoint)) {
          hwError = _l10n.pluginSelfTestDeclarativeMissingCoursesEndpoint(
            hw.id,
          );
          break;
        }
        if (hw.driver == HomeworkDriverKind.js &&
            (hw.jsScript?.trim().isEmpty ?? true)) {
          hwError = _l10n.pluginSelfTestJsMissingScript(hw.id);
          break;
        }
      }
      items.add(
        PluginSelfTestItem(
          label: _l10n.pluginSelfTestHomeworkProvidersLabel(
            suite.contributes.homeworkProviders.length,
          ),
          passed: hwError == null,
          detail: hwError ?? _l10n.pluginSelfTestHomeworkConfigPass,
        ),
      );
    }

    // 5. 轻量化 HTTPS 端点可达性探测（不自动跨站重定向，区分离线环境）。
    final probeUrls = _collectProbeUrls(suite);
    if (skipNetworkProbe || probeUrls.isEmpty) {
      items.add(
        PluginSelfTestItem(
          label: _l10n.pluginSelfTestHttpsProbeLabel,
          passed: true,
          warningOnly: true,
          detail: probeUrls.isEmpty
              ? _l10n.pluginSelfTestHttpsProbeNoEndpoint
              : _l10n.pluginSelfTestHttpsProbeSkipped,
        ),
      );
    } else {
      items.add(await _probeEndpoints(suite, probeUrls));
    }

    final allPassed = items.every((item) => item.passed || item.warningOnly);
    return PluginSelfTestReport(
      suiteId: suite.id,
      items: List.unmodifiable(items),
      allPassed: allPassed,
      testedAt: shanghaiTime(_clock()),
    );
  }

  List<String> _collectProbeUrls(HatuPluginSuite suite) {
    final urls = <String>{};
    void addIfHttps(String? raw) {
      if (raw != null && isValidHttpsUrl(raw)) {
        urls.add(raw.trim());
      }
    }

    final tt = suite.contributes.timetable;
    if (tt != null) {
      addIfHttps(tt.webLoginUrl);
      addIfHttps(tt.apiBaseUrl);
    }
    for (final hw in suite.contributes.homeworkProviders) {
      addIfHttps(hw.loginUrl);
    }
    for (final ext in suite.contributes.extensions) {
      addIfHttps(ext.webUrl);
    }
    for (final section in suite.contributes.featureSections) {
      for (final node in section.nodes) {
        addIfHttps(node.config['url']?.toString());
        addIfHttps(node.config['fallbackUrl']?.toString());
      }
    }
    if (urls.isEmpty) {
      for (final host in suite.effectiveAllowedHosts) {
        final clean = host.startsWith('*.') ? host.substring(2) : host;
        if (isValidHostName(clean)) {
          urls.add('https://$clean/');
        }
      }
    }
    return urls.take(3).toList(growable: false);
  }

  Future<PluginSelfTestItem> _probeEndpoints(
    HatuPluginSuite suite,
    List<String> urls,
  ) async {
    final allowedHosts = suite.effectiveAllowedHosts
        .map((h) => h.toLowerCase())
        .toSet();
    final target = urls.first;
    try {
      var response = await _dio.head<Object?>(
        target,
        options: Options(
          followRedirects: false,
          validateStatus: (_) => true,
          sendTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
        ),
      );
      if (response.statusCode == 405) {
        response = await _dio.get<Object?>(
          target,
          options: Options(
            followRedirects: false,
            responseType: ResponseType.plain,
            validateStatus: (_) => true,
            sendTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );
      }
      final code = response.statusCode ?? 0;
      if (code >= 300 && code < 400) {
        final location = response.headers.value('location')?.trim() ?? '';
        final redirectHost = Uri.tryParse(location)?.host.toLowerCase() ?? '';
        final trustedRedirect =
            redirectHost.isEmpty ||
            allowedHosts.any(
              (allowed) =>
                  redirectHost == allowed ||
                  (allowed.startsWith('*.') &&
                      redirectHost.endsWith(allowed.substring(1))) ||
                  redirectHost.endsWith('.$allowed'),
            );
        return PluginSelfTestItem(
          label: _l10n.pluginSelfTestHttpsProbeLabel,
          passed: true,
          warningOnly: !trustedRedirect,
          detail: trustedRedirect
              ? _l10n.pluginSelfTestProbeRedirectSameSite(target, code)
              : _l10n.pluginSelfTestProbeRedirectOutsideAllowlist(
                  target,
                  redirectHost,
                  code,
                ),
        );
      }
      if (code >= 200 && code < 500) {
        return PluginSelfTestItem(
          label: _l10n.pluginSelfTestHttpsProbeLabel,
          passed: true,
          detail: _l10n.pluginSelfTestProbeHttpError(target, code),
        );
      }
      return PluginSelfTestItem(
        label: _l10n.pluginSelfTestHttpsProbeLabel,
        passed: true,
        warningOnly: true,
        detail: _l10n.pluginSelfTestProbeServerError(target, code),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.unknown) {
        return PluginSelfTestItem(
          label: _l10n.pluginSelfTestHttpsProbeLabel,
          passed: true,
          warningOnly: true,
          detail: _l10n.pluginSelfTestProbeOffline(target),
        );
      }
      return PluginSelfTestItem(
        label: _l10n.pluginSelfTestHttpsProbeLabel,
        passed: false,
        detail: _l10n.pluginSelfTestProbeNetworkError(
          target,
          e.message ?? e.type.name,
        ),
      );
    }
  }
}

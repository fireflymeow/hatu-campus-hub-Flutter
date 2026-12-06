import 'dart:ui' show Locale;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../app/app_controller.dart';
import '../app/app_providers.dart';
import '../core/feature_response.dart';
import '../core/school_endpoints.dart';
import '../core/school_errors.dart';
import '../core/school_parser.dart';
import '../grade/grades.dart';

enum AiHarnessSchoolStatus { ok, requiresLogin, unavailable }

/// 含本地数据的查询快照。调用者应按本轮用户授权决定是否向供应商回传明细。
class AiHarnessSchoolSnapshot {
  const AiHarnessSchoolSnapshot(
    this.status, {
    this.fetchedAt,
    this.fromCache = false,
    this.data = const {},
    this.rows = const [],
  });

  final AiHarnessSchoolStatus status;
  final DateTime? fetchedAt;
  final bool fromCache;
  final Map<String, Object?> data;
  final List<String> rows;
}

class AiHarnessSchoolData {
  AiHarnessSchoolData(this.ref, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Ref ref;
  final DateTime Function() _now;

  Future<AiHarnessSchoolSnapshot> account({
    CancelToken? cancelToken,
  }) => _readFeature(
    SchoolEndpoints.accountProfile,
    const {},
    cancelToken: cancelToken,
    validate: (body, account) => SchoolParser.profile(body, account),
    present: (body, account, fetchedAt, fromCache) {
      final profile = SchoolParser.profile(body, account);
      final l10n = lookupAppLocalizations(const Locale('zh'));
      return AiHarnessSchoolSnapshot(
        AiHarnessSchoolStatus.ok,
        fetchedAt: fetchedAt,
        fromCache: fromCache,
        data: Map.unmodifiable({
          'account': account,
          'name': profile.name,
          'school': profile.school,
          'department': profile.department,
          'major': profile.major,
          'className': profile.className,
          'enrollmentYear': profile.enrollmentYear,
        }),
        rows: List.unmodifiable([
          if (profile.name.isNotEmpty) profile.name,
          profile.school,
          '${l10n.coreProfileFieldAccount}：$account',
          if (profile.department.isNotEmpty)
            '${l10n.coreProfileFieldDepartment}：${profile.department}',
          if (profile.major.isNotEmpty)
            '${l10n.coreProfileFieldMajor}：${profile.major}',
          if (profile.className.isNotEmpty)
            '${l10n.coreProfileFieldClass}：${profile.className}',
          if (profile.enrollmentYear.isNotEmpty)
            '${l10n.coreProfileFieldEnrollmentYear}：${profile.enrollmentYear}',
        ]),
      );
    },
  );

  Future<AiHarnessSchoolSnapshot> grades({
    String semester = '',
    String keyword = '',
    bool includeSemesters = false,
    CancelToken? cancelToken,
  }) async {
    final query = (semester: semester.trim(), mode: GradeMode.best);
    final selected = await _readFeature(
      '/student/termGPA',
      query.params,
      cancelToken: cancelToken,
      validate: (body, _) => parseGrades(body),
      present: (body, _, fetchedAt, fromCache) {
        final filtered = searchGrades(parseGrades(body), keyword.trim());
        final l10n = lookupAppLocalizations(const Locale('zh'));
        return AiHarnessSchoolSnapshot(
          AiHarnessSchoolStatus.ok,
          fetchedAt: fetchedAt,
          fromCache: fromCache,
          data: Map.unmodifiable({
            'averageGpa': filtered.averageGpa,
            'semesterFilter': query.semester,
            'totalCount': filtered.courses.length,
            'courses': List<Map<String, Object?>>.unmodifiable(
              filtered.courses.map(
                (course) => Map<String, Object?>.unmodifiable({
                  'name': course.name,
                  'code': course.code,
                  'score': course.score,
                  'credit': course.credit,
                  'semester': course.semester,
                  'attribute': course.attribute,
                  'nature': course.nature,
                  'examination': course.examination,
                }),
              ),
            ),
          }),
          rows: List.unmodifiable([
            if (filtered.averageGpa case final gpa?)
              '${l10n.gradesAverageGpa}：$gpa',
            for (final course in filtered.courses)
              [
                if (course.name.isNotEmpty) course.name,
                if (course.score.isNotEmpty) course.score,
                if (course.credit.isNotEmpty)
                  l10n.gradesCreditTemplate(course.credit),
              ].join(' · '),
          ]),
        );
      },
    );
    if (!includeSemesters || selected.status != AiHarnessSchoolStatus.ok) {
      return selected;
    }
    final picker = await _readFeature(
      '/semesterList',
      const {},
      cancelToken: cancelToken,
      validate: (body, _) => gradeSemesters(body),
      present: (body, _, _, _) => AiHarnessSchoolSnapshot(
        AiHarnessSchoolStatus.ok,
        data: {'terms': gradeSemesters(body)},
      ),
    );
    final terms = picker.data['terms'] as List<GradeSemester>? ?? const [];
    final summaries = <Map<String, Object?>>[];
    final all = query.semester.isEmpty
        ? selected
        : await grades(keyword: keyword, cancelToken: cancelToken);
    for (final term in terms) {
      final snapshot = term.id == query.semester
          ? selected
          : await grades(
              semester: term.id,
              keyword: keyword,
              cancelToken: cancelToken,
            );
      summaries.add({
        'id': term.id,
        'name': term.name,
        'status': snapshot.status.name,
        'fromCache': snapshot.fromCache,
        'rows': snapshot.rows,
        'fetchedAt': snapshot.fetchedAt?.toIso8601String(),
        ...snapshot.data,
      });
    }
    final ordered = List.of(summaries)
      ..sort(
        (a, b) => compareGradeTerms(
          a['name'] as String,
          b['name'] as String,
          leftId: a['id'] as String,
          rightId: b['id'] as String,
        ),
      );
    return AiHarnessSchoolSnapshot(
      selected.status,
      fetchedAt: selected.fetchedAt,
      fromCache: selected.fromCache,
      rows: selected.rows,
      data: {
        ...selected.data,
        'semesters': summaries,
        'allGrades': {
          ...all.data,
          'rows': all.rows,
          'fromCache': all.fromCache,
          'fetchedAt': all.fetchedAt?.toIso8601String(),
        },
        'trend': [
          for (final term in ordered)
            if (term['averageGpa'] case final String raw)
              if (double.tryParse(raw) case final double gpa when gpa.isFinite)
                {'semester': term['id'], 'gpa': gpa},
        ],
      },
    );
  }

  Future<AiHarnessSchoolSnapshot> _readFeature(
    String path,
    Map<String, String> params, {
    required CancelToken? cancelToken,
    required void Function(JsonObject, String) validate,
    required AiHarnessSchoolSnapshot Function(
      JsonObject,
      String,
      DateTime?,
      bool,
    )
    present,
  }) async {
    final app = await ref.read(appControllerProvider.future);
    final generation = app.featureGeneration;
    final account = app.state.account;
    void checkScope() =>
        _checkScope(app, generation, account, cancelToken: cancelToken);
    checkScope();
    if (app.state.restoring) {
      return const AiHarnessSchoolSnapshot(AiHarnessSchoolStatus.unavailable);
    }
    if (account.isEmpty) {
      return const AiHarnessSchoolSnapshot(AiHarnessSchoolStatus.requiresLogin);
    }

    void validateAccount(JsonObject body) => validate(body, account);
    FeatureResponse? response;
    DateTime? receivedAt;
    var requiresLogin = !app.state.authenticated;
    if (!requiresLogin) {
      try {
        response = await app.requestFeature(
          path,
          params,
          validate: validateAccount,
          allowFallback: false,
          cancelToken: cancelToken,
        );
        checkScope();
        receivedAt = _now();
      } on SchoolRequestCancelled {
        rethrow;
      } on SchoolAuthenticationException {
        checkScope();
        requiresLogin = true;
      } on Exception {
        checkScope();
      }
    }

    response ??= await app.cachedFeature(
      path,
      params,
      validate: validateAccount,
    );
    checkScope();
    if (response == null) {
      return AiHarnessSchoolSnapshot(
        requiresLogin
            ? AiHarnessSchoolStatus.requiresLogin
            : AiHarnessSchoolStatus.unavailable,
      );
    }
    final fromCache = response.meta.cachedAt > 0;
    return present(
      response.body,
      account,
      fromCache
          ? DateTime.fromMillisecondsSinceEpoch(response.meta.cachedAt)
          : receivedAt,
      fromCache,
    );
  }

  void _checkScope(
    AppController app,
    int generation,
    String account, {
    CancelToken? cancelToken,
  }) {
    if (!ref.mounted ||
        cancelToken?.isCancelled == true ||
        app.accountTransitioning ||
        app.featureGeneration != generation ||
        app.state.account != account ||
        !identical(ref.read(appControllerProvider).value, app)) {
      throw const SchoolRequestCancelled();
    }
  }
}

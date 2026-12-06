import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_errors.dart';
import 'execution_plan.dart';

class ExecutionController
    extends FeatureQuery<String, List<ExecutionCourse>, String> {
  ExecutionController(
    FeatureReader reader, {
    String initialQuery = '',
    int initialReloadVersion = 0,
  }) : super(reader, initialQuery, initialReloadVersion) {
    initialize();
  }
  @override
  String failureMessage(AppLocalizations strings) {
    final reason = cause;
    final schoolMessage = switch (reason) {
      SchoolAuthenticationException() => strings.schoolErrorSessionExpired,
      SchoolNetworkException() => strings.schoolErrorNetwork,
      SchoolRateLimitException() => strings.schoolErrorRateLimited,
      SchoolLoginException(:final needsCaptcha) =>
        needsCaptcha
            ? strings.schoolErrorLoginCaptcha
            : strings.schoolErrorLoginFailed,
      SchoolResponseException(:final problem) => switch (problem) {
        SchoolResponseProblem.incomplete => strings.coreSchoolErrorIncomplete,
        SchoolResponseProblem.unavailable => strings.coreSchoolErrorUnavailable,
        SchoolResponseProblem.profileMismatch =>
          strings.coreSchoolErrorProfileMismatch,
        SchoolResponseProblem.missingLoginSession =>
          strings.coreSchoolErrorLoginNoSession,
        SchoolResponseProblem.studentsOnly =>
          strings.coreSchoolErrorStudentsOnly,
      },
      _ => null,
    };
    if (schoolMessage != null) return schoolMessage;
    if (reason is Exception && reason.toString().startsWith('Exception: ')) {
      final message = reason.toString().substring('Exception: '.length).trim();
      if (message.isNotEmpty) return message;
    }
    return strings.planReadFailed;
  }

  @override
  String get path => '/student/executionPlan';
  @override
  Map<String, String> parameters(String selection) => {'semester': selection};
  @override
  List<ExecutionCourse> parse(JsonObject body) => executionCourses(body);
  @override
  List<String> Function(JsonObject) get parseSemesters => executionSemesters;
  @override
  bool get pickerAuthRequiresLogin => true;
}

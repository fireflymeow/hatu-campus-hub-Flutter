import 'feature_error.dart';
import 'school_errors.dart';

FeatureError toFeatureError(Object error) => switch (error) {
  SchoolAuthenticationException() => const AuthFailed(),
  SchoolResponseException(:final problem) => Unknown(
    textKey: switch (problem) {
      SchoolResponseProblem.incomplete => 'coreSchoolErrorIncomplete',
      SchoolResponseProblem.unavailable => 'coreSchoolErrorUnavailable',
      SchoolResponseProblem.profileMismatch => 'coreSchoolErrorProfileMismatch',
      SchoolResponseProblem.missingLoginSession =>
        'coreSchoolErrorLoginNoSession',
      SchoolResponseProblem.studentsOnly => 'coreSchoolErrorStudentsOnly',
    },
  ),
  SchoolNetworkException() => const Unknown(textKey: 'schoolErrorNetwork'),
  SchoolRateLimitException() => const Unknown(
    textKey: 'schoolErrorRateLimited',
  ),
  SchoolLoginException(:final needsCaptcha) => Unknown(
    textKey: needsCaptcha
        ? 'schoolErrorLoginCaptcha'
        : 'schoolErrorLoginFailed',
  ),
  BorrowRejectedException(authentication: true) => const AuthFailed(),
  BorrowRejectedException() => const Unknown(
    textKey: 'coreBorrowErrorRejected',
  ),
  BorrowSubmissionUnknownException() => const Unknown(
    textKey: 'coreBorrowErrorSubmissionUnknown',
  ),
  _ => const Unknown(),
};

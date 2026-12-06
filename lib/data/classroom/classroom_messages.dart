import '../../l10n/generated/app_localizations.dart';
import '../core/feature_error.dart';
import '../core/feature_error_mapping.dart';
import '../core/school_errors.dart';
import 'classroom_parser.dart';

/// 筛选条件自己的失败。文案键交给本地化，不把中文写进异常。
final class ClassroomTextException implements Exception {
  const ClassroomTextException(this.textKey);

  final String textKey;
}

sealed class ClassroomQueryFailure {
  const ClassroomQueryFailure();
}

final class ClassroomDateOutOfRange extends ClassroomQueryFailure {
  const ClassroomDateOutOfRange();
}

final class ClassroomSyncFailure extends ClassroomQueryFailure {
  const ClassroomSyncFailure(this.error);

  final FeatureError error;
}

sealed class ClassroomRecordsFailure {
  const ClassroomRecordsFailure();
}

final class ClassroomRecordsCachedOnly extends ClassroomRecordsFailure {
  const ClassroomRecordsCachedOnly();
}

final class ClassroomRecordsSync extends ClassroomRecordsFailure {
  const ClassroomRecordsSync(this.error);

  final FeatureError error;
}

FeatureError classroomFeatureError(Object error) {
  if (error is ClassroomPayloadException) {
    return const Unknown(textKey: 'classroomMalformed');
  }
  if (error is ClassroomTextException) return Unknown(textKey: error.textKey);
  final mapped = toFeatureError(error);
  if (mapped is Unknown && mapped.textKey == null && mapped.userText == null) {
    final message = _plainMessage(error);
    if (message != null) return Unknown(userText: message);
  }
  return mapped;
}

bool classroomAuthFailure(Object error) =>
    error is SchoolAuthenticationException || error is SchoolLoginException;

String? classroomQueryMessage(
  ClassroomQueryFailure? failure,
  AppLocalizations strings,
) => switch (failure) {
  null => null,
  ClassroomDateOutOfRange() => strings.classroomDateOutOfRange,
  ClassroomSyncFailure(:final error) => _featureMessage(
    error,
    strings,
    strings.classroomSyncFailed,
  ),
};

String? classroomFilterMessage(FeatureError? error, AppLocalizations strings) =>
    _featureMessage(error, strings, strings.classroomFiltersFailed);

String? classroomBuildingMessage(
  FeatureError? error,
  AppLocalizations strings,
) => _featureMessage(error, strings, strings.classroomBuildingsFailed);

String? classroomRecordsMessage(
  ClassroomRecordsFailure? failure,
  AppLocalizations strings,
) => switch (failure) {
  null => null,
  ClassroomRecordsCachedOnly() => strings.classroomRecordsStale,
  ClassroomRecordsSync(:final error) => _featureMessage(
    error,
    strings,
    strings.classroomRecordsFailed,
  ),
};

String? _featureMessage(
  FeatureError? error,
  AppLocalizations strings,
  String fallback,
) {
  if (error == null) return null;
  if (error is AuthFailed) return strings.schoolErrorSessionExpired;
  if (error is Unknown) {
    final user = error.userText;
    if (user != null && user.trim().isNotEmpty) return user;
    return _keyText(strings, error.textKey) ?? fallback;
  }
  return fallback;
}

String? _keyText(AppLocalizations strings, String? key) => switch (key) {
  'classroomNoValidNodes' => strings.classroomNoValidNodes,
  'classroomMalformed' => strings.classroomMalformed,
  'schoolErrorLoginFailed' => strings.schoolErrorLoginFailed,
  'schoolErrorLoginCaptcha' => strings.schoolErrorLoginCaptcha,
  'schoolErrorNetwork' => strings.schoolErrorNetwork,
  'schoolErrorRateLimited' => strings.schoolErrorRateLimited,
  'coreSchoolErrorIncomplete' => strings.coreSchoolErrorIncomplete,
  'coreSchoolErrorUnavailable' => strings.coreSchoolErrorUnavailable,
  'coreSchoolErrorProfileMismatch' => strings.coreSchoolErrorProfileMismatch,
  'coreSchoolErrorLoginNoSession' => strings.coreSchoolErrorLoginNoSession,
  'coreSchoolErrorStudentsOnly' => strings.coreSchoolErrorStudentsOnly,
  'coreBorrowErrorRejected' => strings.coreBorrowErrorRejected,
  'coreBorrowErrorSubmissionUnknown' =>
    strings.coreBorrowErrorSubmissionUnknown,
  _ => null,
};

String? _plainMessage(Object error) {
  // Exception('msg') 的运行时类型是 _Exception，不能用 runtimeType == Exception。
  // 只有工厂 Exception 的 toString 以这个前缀开头；学校异常走各自的文案键。
  const prefix = 'Exception: ';
  final text = error.toString();
  if (!text.startsWith(prefix)) return null;
  final message = text.substring(prefix.length).trim();
  return message.isEmpty ? null : message;
}

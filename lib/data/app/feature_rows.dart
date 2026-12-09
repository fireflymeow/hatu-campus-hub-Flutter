import '../core/feature_response.dart';
import '../core/school_errors.dart';
import '../core/school_parser.dart';

List<Object?> featureArray(JsonObject response) {
  if (!SchoolParser.isSuccess(response)) {
    final detail = SchoolParser.message(response);
    if (SchoolParser.isDirectAuthenticationMessage(detail)) {
      throw const SchoolAuthenticationException();
    }
    if (SchoolParser.isUnauthorizedMessage(detail)) {
      throw const SchoolAuthenticationException(requiresSessionProbe: true);
    }
    throw const SchoolResponseException.unavailable();
  }
  return requireArray(response['data']);
}

List<Object?> requireArray(Object? value) => value is List<Object?>
    ? value
    : throw const SchoolResponseException.incomplete();
JsonObject requireRow(Object? value) => value is JsonObject
    ? value
    : throw const SchoolResponseException.incomplete();

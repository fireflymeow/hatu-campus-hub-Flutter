import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'student_status.dart';

class StudentRollController extends FeatureQuery<int, StudentRollInfo?, Never> {
  StudentRollController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.studentRollReadFailed,
  );

  @override
  String get path => '/student/xsXjxx_ck';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  StudentRollInfo? parse(JsonObject body) => parseStudentRollInfo(body);
}

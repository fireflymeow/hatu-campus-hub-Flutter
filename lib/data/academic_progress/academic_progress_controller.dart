import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'academic_progress.dart';

class AcademicProgressController
    extends FeatureQuery<int, AcademicProgressReport, Never> {
  AcademicProgressController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.academicProgressReadFailed,
  );

  @override
  String get path => '/student/getAcademicProgress';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  AcademicProgressReport parse(JsonObject body) => parseAcademicProgress(body);
}

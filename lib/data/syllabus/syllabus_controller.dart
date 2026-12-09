import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../grade/grades.dart';
import 'syllabus.dart';

class SyllabusController
    extends FeatureQuery<String, List<SyllabusWeekItem>, GradeSemester> {
  SyllabusController(FeatureReader reader, {String initialSemester = ''})
    : super(reader, initialSemester) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.syllabusReadFailed,
  );

  @override
  String get path => '/student/teachingProgress';

  @override
  Map<String, String> parameters(String selection) => {'semester': selection};

  @override
  List<SyllabusWeekItem> parse(JsonObject body) => parseSyllabusWeeks(body);

  @override
  List<GradeSemester> Function(JsonObject) get parseSemesters => gradeSemesters;
}

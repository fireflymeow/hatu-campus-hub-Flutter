import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'exam_schedule.dart';

class ExamController extends FeatureQuery<int, List<ExamArrangement>, Never> {
  ExamController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.examScheduleReadFailed,
  );

  @override
  String get path => '/student/examinationArrangement';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<ExamArrangement> parse(JsonObject body) => parseExamArrangements(body);
}

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'level_exam.dart';

class LevelExamScoresController
    extends FeatureQuery<int, List<LevelExamScore>, Never> {
  LevelExamScoresController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.levelExamScoresReadFailed,
  );

  @override
  String get path => '/student/socialTestScores';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<LevelExamScore> parse(JsonObject body) => parseLevelExamScores(body);
}

class LevelExamApplicationsController
    extends FeatureQuery<int, List<LevelExamApplication>, Never> {
  LevelExamApplicationsController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.levelExamAppsReadFailed,
  );

  @override
  String get path => '/student/myExamination';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<LevelExamApplication> parse(JsonObject body) =>
      parseLevelExamApplications(body);
}

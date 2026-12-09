import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import '../grade/grades.dart';
import 'grade_ranking.dart';

class GradeRankingController
    extends FeatureQuery<String, List<GradeRankingItem>, GradeSemester> {
  GradeRankingController(FeatureReader reader, {String initialSemester = ''})
    : super(reader, initialSemester) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.gradeRankingReadFailed,
  );

  @override
  String get path => '/student/ScoreRanking';

  @override
  Map<String, String> parameters(String selection) => {'xnxq01id': selection};

  @override
  List<GradeRankingItem> parse(JsonObject body) => parseGradeRankings(body);

  @override
  List<GradeSemester> Function(JsonObject) get parseSemesters =>
      parseRankingSemesters;
}

class AdditionalPointsController
    extends FeatureQuery<int, List<AdditionalPointItem>, Never> {
  AdditionalPointsController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.gradeRankingPointsReadFailed,
  );

  @override
  String get path => '/student/additionalPoints';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<AdditionalPointItem> parse(JsonObject body) =>
      parseAdditionalPoints(body);
}

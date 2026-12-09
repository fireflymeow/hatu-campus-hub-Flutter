import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'cultivate_plan.dart';

class CultivateCoursesController
    extends FeatureQuery<int, List<CultivateCourseItem>, Never> {
  CultivateCoursesController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.cultivateCoursesReadFailed,
  );

  @override
  String get path => '/student/guidanceTeaching';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<CultivateCourseItem> parse(JsonObject body) =>
      parseCultivateCourses(body);
}

class CultivateOverviewController
    extends FeatureQuery<int, CultivateOverview?, Never> {
  CultivateOverviewController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.cultivateOverviewReadFailed,
  );

  @override
  String get path => '/student/targetAndExplain';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  CultivateOverview? parse(JsonObject body) => parseCultivateOverview(body);
}

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'resit_relearn.dart';

class RelearnController extends FeatureQuery<int, List<RelearnCourse>, Never> {
  RelearnController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) =>
      mapSchoolReadFailure(strings, cause, fallback: strings.relearnReadFailed);

  @override
  String get path => '/student/getRelearn';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<RelearnCourse> parse(JsonObject body) => parseRelearnCourses(body);
}

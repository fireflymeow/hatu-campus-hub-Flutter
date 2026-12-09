import 'package:dio/dio.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'status_alerts.dart';

class StatusWarningsController
    extends FeatureQuery<StatusWarningScope, List<StatusWarningItem>, Never> {
  StatusWarningsController(
    FeatureReader reader, {
    StatusWarningScope initialScope = StatusWarningScope.current,
  }) : super(reader, initialScope) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.statusWarningsReadFailed,
  );

  @override
  String get path => '/student/statueWaring';

  @override
  Map<String, String> parameters(StatusWarningScope selection) => {
    'isCurrent': selection.paramValue,
  };

  @override
  List<StatusWarningItem> parse(JsonObject body) => parseStatusWarnings(body);

  Future<StatusWarningDetail?> loadDetail(
    StatusWarningItem item, {
    CancelToken? cancelToken,
  }) async {
    final response = await reader.requestFeature(
      '/student/warningDetail',
      {'warningId': item.warningId, 'dxid': item.targetId},
      validate: parseStatusWarningDetail,
      cancelToken: cancelToken,
    );
    return parseStatusWarningDetail(response.body);
  }
}

class StatusAlienationsController
    extends FeatureQuery<int, List<StatusAlienationItem>, Never> {
  StatusAlienationsController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.statusAlienationsReadFailed,
  );

  @override
  String get path => '/student/statueAlienation';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<StatusAlienationItem> parse(JsonObject body) =>
      parseStatusAlienations(body);

  Future<StatusAlienationDetail?> loadDetail(
    StatusAlienationItem item, {
    CancelToken? cancelToken,
  }) async {
    final response = await reader.requestFeature(
      '/student/alinationDetail',
      {'alienationId': item.alienationId},
      validate: parseStatusAlienationDetail,
      cancelToken: cancelToken,
    );
    return parseStatusAlienationDetail(response.body);
  }
}

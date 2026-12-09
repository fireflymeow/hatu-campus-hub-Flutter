import 'package:dio/dio.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';
import 'announcement.dart';

class AnnouncementsController
    extends FeatureQuery<int, List<AnnouncementItem>, Never> {
  AnnouncementsController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.announcementsReadFailed,
  );

  @override
  String get path => '/sys/getYfgggd';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  List<AnnouncementItem> parse(JsonObject body) => parseAnnouncements(body);

  Future<AnnouncementDetail?> loadDetail(
    AnnouncementItem item, {
    CancelToken? cancelToken,
  }) async {
    final response = await reader.requestFeature(
      '/sys/getYfggck',
      {'ggid': item.id},
      validate: parseAnnouncementDetail,
      cancelToken: cancelToken,
    );
    return parseAnnouncementDetail(response.body);
  }
}

class MessageSummaryController
    extends FeatureQuery<int, MessageCenterSummary?, Never> {
  MessageSummaryController(FeatureReader reader) : super(reader, 0) {
    initialize();
  }

  @override
  String failureMessage(AppLocalizations strings) => mapSchoolReadFailure(
    strings,
    cause,
    fallback: strings.messageSummaryReadFailed,
  );

  @override
  String get path => '/msgCenter';

  @override
  Map<String, String> parameters(int selection) => const {};

  @override
  MessageCenterSummary? parse(JsonObject body) =>
      parseMessageCenterSummary(body);
}

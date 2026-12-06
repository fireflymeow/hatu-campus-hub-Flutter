import '../../l10n/generated/app_localizations.dart';
import '../app/feature_query.dart';
import '../app/feature_reader.dart';
import '../core/feature_response.dart';
import 'notices.dart';

class NoticeController
    extends FeatureQuery<NoticeCategory, List<SchoolNotice>, Never> {
  NoticeController(
    FeatureReader reader, {
    NoticeCategory initialQuery = NoticeCategory.unread,
    int initialReloadVersion = 0,
  }) : super(reader, initialQuery, initialReloadVersion) {
    initialize();
  }
  @override
  String failureMessage(AppLocalizations strings) => strings.noticeReadFailed;
  @override
  String get path => '/noticeList';
  @override
  Map<String, String> parameters(NoticeCategory selection) => {
    'msgType': selection.value,
  };
  @override
  List<SchoolNotice> parse(JsonObject body) => parseNotices(body);
}

import '../app/feature_rows.dart';
import '../core/feature_response.dart';
import '../core/school_read_helpers.dart';

class AnnouncementItem {
  const AnnouncementItem({
    required this.id,
    required this.title,
    required this.category,
    required this.publisher,
    required this.publishedAt,
    required this.pinned,
    required this.unread,
  });

  final String id;
  final String title;
  final String category;
  final String publisher;
  final String publishedAt;
  final bool pinned;
  final bool unread;
}

class AnnouncementDetail {
  const AnnouncementDetail({
    required this.title,
    required this.category,
    required this.publisher,
    required this.publishedAt,
    required this.validFrom,
    required this.validUntil,
    required this.bodyText,
    required this.attachmentName,
  });

  final String title;
  final String category;
  final String publisher;
  final String publishedAt;
  final String validFrom;
  final String validUntil;
  final String bodyText;
  final String attachmentName;
}

class MessageCenterSummary {
  const MessageCenterSummary({
    required this.pendingCount,
    required this.unreadCount,
    required this.readCount,
    required this.unreadNoticeCount,
    required this.unreadAnnouncementCount,
    required this.warningCount,
  });

  final String pendingCount;
  final String unreadCount;
  final String readCount;
  final String unreadNoticeCount;
  final String unreadAnnouncementCount;
  final String warningCount;
}

List<AnnouncementItem> parseAnnouncements(JsonObject body) => [
  for (final item in featureArray(body)) _parseAnnouncement(item),
];

AnnouncementItem _parseAnnouncement(Object? item) {
  final row = requireRow(item);
  return AnnouncementItem(
    id: readScalar(row, 'ggid').trim(),
    title: readScalar(row, 'ggbt').trim(),
    category: readScalar(row, 'gglbname').trim(),
    publisher: readScalar(row, 'cjr').trim(),
    publishedAt: readScalar(row, 'ggfbsj').trim(),
    pinned: readScalar(row, 'sfzd').trim() == '1',
    unread: readScalar(row, 'isck').trim() == '0',
  );
}

AnnouncementDetail? parseAnnouncementDetail(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return AnnouncementDetail(
    title: readScalar(row, 'ggbt').trim(),
    category: readScalar(row, 'gglbname').trim(),
    publisher: readScalar(row, 'ggfsr').trim(),
    publishedAt: readScalar(row, 'ggfbsj').trim(),
    validFrom: readScalar(row, 'ggkssj').trim(),
    validUntil: readScalar(row, 'ggjssj').trim(),
    bodyText: stripHtmlText(readScalar(row, 'ggnr')),
    attachmentName: readScalar(row, 'fjname').trim(),
  );
}

MessageCenterSummary? parseMessageCenterSummary(JsonObject body) {
  final row = readFirstObjectData(body);
  if (row == null) return null;
  return MessageCenterSummary(
    pendingCount: readScalar(row, 'pendingMsg').trim(),
    unreadCount: readScalar(row, 'unReadNum').trim(),
    readCount: readScalar(row, 'readNum').trim(),
    unreadNoticeCount: readScalar(row, 'unReadNum').trim(),
    unreadAnnouncementCount: readScalar(body, 'gglyNbData').trim(),
    warningCount: readScalar(row, 'xjyj').trim(),
  );
}

import '../../l10n/generated/app_localizations_zh.dart';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import '../app/feature_rows.dart';
import '../core/feature_response.dart';

enum NoticeCategory {
  unread('1'),
  read('2');

  const NoticeCategory(this.value);
  final String value;
}

typedef SchoolNotice = ({
  String id,
  String title,
  String bodyHtml,
  String time,
});

/// 为通知生成稳定的持久标识，用于跨会话记录已浏览的未读通知。
String noticeStableId(SchoolNotice notice) {
  final id = notice.id.trim();
  if (id.isNotEmpty) {
    return 'id:$id';
  }
  return 'row:${notice.title.length}:${notice.title}:'
      '${notice.time.length}:${notice.time}:'
      '${notice.bodyHtml.length}:${notice.bodyHtml}';
}

List<SchoolNotice> parseNotices(JsonObject body) => List.unmodifiable(
  featureArray(body).map(requireRow).map((row) {
    String text(String key) {
      final v = row[key]?.toString();
      return v == null || v == 'null' ? '' : v;
    }

    final title = text('msgTitle');
    return (
      id: text('msgId'),
      title: title.trim().isEmpty ? AppLocalizationsZh().noticeUntitled : title,
      bodyHtml: text('msgDes'),
      time: text('msgTime'),
    );
  }),
);

String noticeBodyText(String source) {
  final fragment = html.parseFragment(source);
  for (final element in fragment.querySelectorAll('script, style')) {
    element.remove();
  }
  final buffer = StringBuffer();
  void visit(Node node) {
    if (node is Text) {
      buffer.write(node.data);
      return;
    }
    for (final child in node.nodes) {
      visit(child);
    }
    if (node is Element &&
        const {'br', 'p', 'div', 'li', 'tr'}.contains(node.localName)) {
      buffer.writeln();
    }
  }

  visit(fragment);
  return buffer.toString().trim();
}

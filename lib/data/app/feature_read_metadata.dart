import 'package:intl/intl.dart';

import '../core/response_meta.dart';
import '../core/school_clock.dart';

class FeatureReadMetadata {
  FeatureReadMetadata(ResponseMeta meta, {required DateTime readAt})
    : cached = meta.cachedAt > 0,
      timestamp = DateFormat('yyyy/MM/dd HH:mm', 'en_US').format(
        shanghaiTime(
          meta.cachedAt > 0
              ? DateTime.fromMillisecondsSinceEpoch(meta.cachedAt, isUtc: true)
              : readAt,
        ),
      );

  final bool cached;
  final String timestamp;

  String label({required String onlineLabel, required String cacheLabel}) =>
      '${cached ? cacheLabel : onlineLabel} · $timestamp';
}

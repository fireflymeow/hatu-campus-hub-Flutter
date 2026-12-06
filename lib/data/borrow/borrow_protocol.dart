import '../app/feature_rows.dart';
import '../classroom/classroom_query.dart';
import '../core/borrow_submission_payload.dart';
import '../core/feature_response.dart';
import '../core/school_parser.dart';
import '../core/week_date.dart';

typedef BorrowReviewer = ({String id, String name});

enum BorrowProblem {
  invalidPeriods,
  permissionDenied,
  roomUnavailable,
  reviewersChanged,
  pending,
  busy,
  storage,
}

final class BorrowException implements Exception {
  const BorrowException(this.problem);
  final BorrowProblem problem;
}

final class BorrowValidationException implements Exception {
  const BorrowValidationException(this.problem);
  final BorrowInputProblem problem;
}

class BorrowDraft {
  BorrowDraft({
    required this.roomId,
    required this.roomLabel,
    required this.date,
    required this.start,
    required this.end,
    this.phone = '',
    this.reason = '',
    this.attendance = '',
    Iterable<String> reviewerIds = const [],
  }) : reviewerIds = List.unmodifiable(reviewerIds);

  final String roomId;
  final String roomLabel;
  final WeekDate date;
  final int start;
  final int end;
  final String phone;
  final String reason;
  final String attendance;
  final List<String> reviewerIds;
}

class BorrowConfirmation {
  BorrowConfirmation._(this.draft, this.payload);

  factory BorrowConfirmation.create(
    BorrowDraft draft,
    List<BorrowReviewer> reviewers, {
    required WeekDate today,
  }) {
    final selected = draft.reviewerIds.toSet();
    if (selected.length != draft.reviewerIds.length ||
        selected.any((id) => id.contains(','))) {
      throw const BorrowValidationException(
        BorrowInputProblem.invalidReviewers,
      );
    }
    final ordered = <String>[
      for (final reviewer in reviewers)
        if (selected.contains(reviewer.id)) reviewer.id,
    ];
    if (ordered.toSet().length != selected.length) {
      throw const BorrowValidationException(
        BorrowInputProblem.invalidReviewers,
      );
    }
    final normalized = BorrowDraft(
      roomId: draft.roomId,
      roomLabel: draft.roomLabel,
      date: draft.date,
      start: draft.start,
      end: draft.end,
      phone: draft.phone,
      reason: draft.reason,
      attendance: draft.attendance,
      reviewerIds: ordered,
    );
    return BorrowConfirmation._(
      normalized,
      borrowSubmissionBody(normalized, today: today),
    );
  }

  final BorrowDraft draft;
  final Map<String, String> payload;
}

enum BorrowOutcome { accepted, rejected, authenticationRejected, unconfirmed }

/// 审批人顺序跟草稿走。确认对象会先按学校返回的顺序排好，再调用这里。
Map<String, String> borrowSubmissionBody(
  BorrowDraft draft, {
  required WeekDate today,
}) {
  if (draft.start < 1 || draft.end < draft.start || draft.end > 99) {
    throw const BorrowValidationException(BorrowInputProblem.invalidPeriods);
  }
  final payload = <String, String>{
    'classroomIds': draft.roomId,
    'week': '',
    'weekday': '',
    'applyReason': draft.reason.trim(),
    'nodeNumber': classroomNodeNumber(draft.start, draft.end),
    'phone': draft.phone.trim(),
    'userIds': '${draft.reviewerIds.join(',')},',
    'hdrs': draft.attendance.trim(),
    'jyyt': '8',
    'sfdmt': '0',
    'borrwdata': draft.date.date,
  };
  final problem = borrowPayloadProblem(payload, today);
  if (problem != null) throw BorrowValidationException(problem);
  return Map.unmodifiable(payload);
}

abstract final class BorrowProtocol {
  static const reviewersPath = '/selectReviewer';

  static Map<String, String> reviewerQuery(String roomId) {
    if (roomId.trim().isEmpty) {
      throw const BorrowValidationException(BorrowInputProblem.missingRoom);
    }
    return {'jsbh': roomId, 'ywcode': '007', 'ywid': ''};
  }

  static List<BorrowReviewer> reviewers(JsonObject envelope) {
    final rows = featureArray(envelope);
    final seen = <String>{};
    final result = <BorrowReviewer>[];
    for (final row in rows.whereType<JsonObject>()) {
      final id = SchoolParser.text(row, 'userid');
      final name = SchoolParser.text(row, 'userrealname');
      if (id.trim().isEmpty ||
          id == 'null' ||
          name.trim().isEmpty ||
          name == 'null' ||
          !seen.add(id)) {
        continue;
      }
      result.add((id: id, name: name));
    }
    return List.unmodifiable(result);
  }
}

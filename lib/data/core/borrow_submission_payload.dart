import 'week_date.dart';

final _phone = RegExp(r'^(?:1[3-9][0-9]{9}|0[0-9]{2,3}-[0-9]{7,8})$');
final _attendance = RegExp(r'^[0-9]+$');

enum BorrowInputProblem {
  invalidFields,
  missingRoom,
  pastDate,
  invalidPeriods,
  invalidPhone,
  missingReason,
  invalidAttendance,
  invalidReviewers,
}

void validateBorrowSubmissionPayload(
  Map<String, String> payload,
  WeekDate today,
) {
  final problem = borrowPayloadProblem(payload, today);
  if (problem != null) {
    throw ArgumentError('Invalid borrow field: ${problem.name}');
  }
}

BorrowInputProblem? borrowPayloadProblem(
  Map<String, String> payload,
  WeekDate today,
) {
  const expected = {
    'classroomIds',
    'week',
    'weekday',
    'applyReason',
    'nodeNumber',
    'phone',
    'userIds',
    'hdrs',
    'jyyt',
    'sfdmt',
    'borrwdata',
  };
  if (payload.length != expected.length ||
      !expected.every(payload.containsKey)) {
    return BorrowInputProblem.invalidFields;
  }
  final reviewerIds = payload['userIds']!;
  final attendance = payload['hdrs']!;
  if (payload['week'] != '' ||
      payload['weekday'] != '' ||
      payload['jyyt'] != '8' ||
      payload['sfdmt'] != '0') {
    return BorrowInputProblem.invalidFields;
  }
  if (payload['classroomIds']!.trim().isEmpty) {
    return BorrowInputProblem.missingRoom;
  }
  try {
    if (WeekDate.parse(payload['borrwdata']!).compareTo(today) < 0) {
      return BorrowInputProblem.pastDate;
    }
  } on FormatException {
    return BorrowInputProblem.invalidFields;
  }
  if (!_validNodes(payload['nodeNumber']!)) {
    return BorrowInputProblem.invalidPeriods;
  }
  if (!_phone.hasMatch(payload['phone']!.trim())) {
    return BorrowInputProblem.invalidPhone;
  }
  if (payload['applyReason']!.trim().isEmpty) {
    return BorrowInputProblem.missingReason;
  }
  if (!_validAttendance(attendance)) {
    return BorrowInputProblem.invalidAttendance;
  }
  if (!reviewerIds.endsWith(',') ||
      reviewerIds
          .substring(0, reviewerIds.length - 1)
          .split(',')
          .any((id) => id.trim().isEmpty)) {
    return BorrowInputProblem.invalidReviewers;
  }
  return null;
}

bool _validAttendance(String text) {
  if (text.trim().isEmpty) return true;
  if (!_attendance.hasMatch(text)) return false;
  final count = int.tryParse(text);
  return count != null && count > 0 && count <= 2147483647;
}

bool _validNodes(String text) {
  if (text.length < 2 || text.length > 4) return false;
  for (var split = 1; split < text.length; split++) {
    final first = text.substring(0, split);
    final last = text.substring(split);
    final start = int.tryParse(first);
    final end = int.tryParse(last);
    if (start != null &&
        end != null &&
        start.toString() == first &&
        end.toString() == last &&
        start >= 1 &&
        end >= start &&
        end <= 99) {
      return true;
    }
  }
  return false;
}

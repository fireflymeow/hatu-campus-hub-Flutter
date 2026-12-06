import 'package:flutter_test/flutter_test.dart';
import 'package:hatucampushub/data/borrow/borrow_protocol.dart';
import 'package:hatucampushub/data/core/borrow_submission_payload.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';

void main() {
  final today = WeekDate.parse('2026-11-24');

  BorrowDraft draft({
    String phone = '13800000000',
    int end = 2,
    String attendance = '12',
    WeekDate? date,
    List<String> reviewerIds = const ['reviewer-a', 'reviewer-b'],
  }) => BorrowDraft(
    roomId: 'synthetic-room',
    roomLabel: '测试教室',
    date: date ?? today.addDays(1),
    start: 1,
    end: end,
    phone: phone,
    reason: '合成申请测试，不提交',
    attendance: attendance,
    reviewerIds: reviewerIds,
  );

  test('studentSharedProtocolPreservesOfficialFieldsAndReviewerIds', () {
    final payload = borrowSubmissionBody(draft(), today: today);
    validateBorrowSubmissionPayload(payload, today);
    expect(payload['nodeNumber'], '12');
    expect(payload['userIds'], 'reviewer-a,reviewer-b,');
    expect(payload['week'], '');
    expect(payload['weekday'], '');
    expect(payload['jyyt'], '8');
    expect(payload.keys, isNot(contains('isStudentBorrw')));
    expect(payload.length, 11);
    expect(BorrowProtocol.reviewerQuery('synthetic-room'), {
      'jsbh': 'synthetic-room',
      'ywcode': '007',
      'ywid': '',
    });
  });

  test('confirmationOrdersReviewersAsTheSchoolReturnedThem', () {
    final confirmation = BorrowConfirmation.create(
      draft(reviewerIds: ['reviewer-b', 'reviewer-a']),
      const [(id: 'reviewer-a', name: '甲'), (id: 'reviewer-b', name: '乙')],
      today: today,
    );
    expect(confirmation.payload['userIds'], 'reviewer-a,reviewer-b,');
    expect(
      borrowSubmissionBody(
        draft(reviewerIds: ['reviewer-b', 'reviewer-a']),
        today: today,
      )['userIds'],
      'reviewer-b,reviewer-a,',
    );
  });

  test('malformedDraftIsRejectedBeforeSubmission', () {
    expect(
      () => borrowSubmissionBody(draft(phone: '13800000000junk'), today: today),
      throwsA(isA<BorrowValidationException>()),
    );
    expect(
      () => borrowSubmissionBody(draft(end: 0), today: today),
      throwsA(
        isA<BorrowValidationException>().having(
          (error) => error.problem,
          'problem',
          BorrowInputProblem.invalidPeriods,
        ),
      ),
    );
    expect(
      () => borrowSubmissionBody(draft(reviewerIds: const []), today: today),
      throwsA(isA<BorrowValidationException>()),
    );
    expect(
      () => borrowSubmissionBody(draft(date: today.addDays(-1)), today: today),
      throwsA(isA<BorrowValidationException>()),
    );
    expect(
      () => borrowSubmissionBody(draft(attendance: '0'), today: today),
      throwsA(
        isA<BorrowValidationException>().having(
          (error) => error.problem,
          'problem',
          BorrowInputProblem.invalidAttendance,
        ),
      ),
    );
  });

  test('changedFixedFieldsOrExtraParametersAreRefused', () {
    final changed = Map<String, String>.of(
      borrowSubmissionBody(draft(), today: today),
    )..['jyyt'] = '999';
    expect(
      () => validateBorrowSubmissionPayload(changed, today),
      throwsArgumentError,
    );
    final extra = Map<String, String>.of(
      borrowSubmissionBody(draft(), today: today),
    )..['other'] = 'unsafe';
    expect(
      () => validateBorrowSubmissionPayload(extra, today),
      throwsArgumentError,
    );
  });

  test('reviewerParserOmitsIncompleteRowsAndDeduplicatesIds', () {
    final reviewers = BorrowProtocol.reviewers(const {
      'code': '1',
      'data': [
        {'userid': 'a', 'userrealname': '审批人'},
        {'userid': 'a', 'userrealname': '重复'},
        {'userid': 'b'},
        {'userid': 'null', 'userrealname': '空'},
      ],
    });
    expect(reviewers, [(id: 'a', name: '审批人')]);
  });

  test('审批人只接受成功码，失败响应不能当成空列表', () {
    expect(BorrowProtocol.reviewers(const {'code': 1, 'data': []}), isEmpty);
    expect(
      () => BorrowProtocol.reviewers(const {'code': 0, 'data': []}),
      throwsA(isA<SchoolResponseException>()),
    );
    expect(
      () => BorrowProtocol.reviewers(const {'code': 1, 'data': {}}),
      throwsA(isA<SchoolResponseException>()),
    );
  });
}

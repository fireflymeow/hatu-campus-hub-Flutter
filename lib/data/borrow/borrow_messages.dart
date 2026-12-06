import '../../l10n/generated/app_localizations.dart';
import '../core/borrow_submission_payload.dart';
import 'borrow_protocol.dart';

String borrowProblemMessage(BorrowProblem problem, AppLocalizations strings) =>
    switch (problem) {
      BorrowProblem.invalidPeriods => strings.borrowNodesChanged,
      BorrowProblem.permissionDenied => strings.borrowPermissionDenied,
      BorrowProblem.roomUnavailable => strings.borrowRoomUnavailable,
      BorrowProblem.reviewersChanged => strings.borrowReviewersChanged,
      BorrowProblem.pending => strings.borrowPending,
      BorrowProblem.busy => strings.borrowBusy,
      BorrowProblem.storage => strings.borrowStorage,
    };

String borrowInputMessage(
  BorrowInputProblem problem,
  AppLocalizations strings,
) => switch (problem) {
  BorrowInputProblem.invalidFields => strings.borrowInvalidFields,
  BorrowInputProblem.missingRoom => strings.borrowMissingRoom,
  BorrowInputProblem.pastDate => strings.borrowPastDate,
  BorrowInputProblem.invalidPeriods => strings.borrowInvalidPeriods,
  BorrowInputProblem.invalidPhone => strings.borrowInvalidPhone,
  BorrowInputProblem.missingReason => strings.borrowMissingReason,
  BorrowInputProblem.invalidAttendance => strings.borrowInvalidAttendance,
  BorrowInputProblem.invalidReviewers => strings.borrowInvalidReviewers,
};

String borrowOutcomeMessage(BorrowOutcome outcome, AppLocalizations strings) =>
    switch (outcome) {
      BorrowOutcome.accepted => '',
      BorrowOutcome.rejected => strings.borrowRejected,
      BorrowOutcome.authenticationRejected => strings.schoolErrorSessionExpired,
      BorrowOutcome.unconfirmed => strings.borrowSubmissionUnknown,
    };

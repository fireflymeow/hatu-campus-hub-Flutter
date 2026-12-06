import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/data/app/app_providers.dart';
import 'package:hatucampushub/data/borrow/borrow_messages.dart';
import 'package:hatucampushub/data/borrow/borrow_protocol.dart';
import 'package:hatucampushub/data/borrow/borrow_provider.dart';
import 'package:hatucampushub/data/borrow/borrow_submission.dart';
import 'package:hatucampushub/data/core/school_errors.dart';
import 'package:hatucampushub/data/core/week_date.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/page_scaffold.dart';
import 'package:hatucampushub/views/features/borrow_records_view.dart';
import 'package:hatucampushub/views/features/feature_common.dart';
import 'package:prism_ui/prism_ui.dart';

class BorrowRoomSelection {
  const BorrowRoomSelection({
    required this.roomId,
    required this.name,
    required this.building,
    required this.capacity,
    required this.number,
    required this.date,
    required this.start,
    required this.end,
    required this.campus,
  });

  final String roomId;
  final String name;
  final String building;
  final String capacity;
  final String number;
  final WeekDate date;
  final int start;
  final int end;
  final String campus;

  String get roomLabel => [
    campus,
    building,
    name,
    number,
  ].where((part) => part.trim().isNotEmpty).join(' ');
}

enum _FeedbackTone { info, success, warning, error }

class _BorrowFeedback {
  const _BorrowFeedback({
    required this.tone,
    required this.message,
    this.detail,
    this.authFailure = false,
    this.showRecordsAction = false,
    this.showReloadReviewersAction = false,
  });

  final _FeedbackTone tone;
  final String Function(AppLocalizations l10n) message;
  final String? detail;
  final bool authFailure;
  final bool showRecordsAction;
  final bool showReloadReviewersAction;
}

sealed class _DialogSubmitResult {
  const _DialogSubmitResult();
}

final class _DialogOutcomeResult extends _DialogSubmitResult {
  const _DialogOutcomeResult(this.outcome, this.rejectionReason);

  final BorrowOutcome outcome;
  final String? rejectionReason;
}

final class _DialogErrorResult extends _DialogSubmitResult {
  const _DialogErrorResult(this.error);

  final Object error;
}

class BorrowApplicationView extends ConsumerStatefulWidget {
  const BorrowApplicationView({super.key, required this.selection});

  final BorrowRoomSelection selection;

  @override
  ConsumerState<BorrowApplicationView> createState() =>
      _BorrowApplicationViewState();
}

class _BorrowApplicationViewState extends ConsumerState<BorrowApplicationView> {
  final _phoneController = TextEditingController();
  final _reasonController = TextEditingController();
  final _attendanceController = TextEditingController();

  BorrowSubmission? _boundSubmission;
  CancelToken? _setupToken;
  var _setupSerial = 0;
  var _loadingSetup = true;
  var _setupReady = false;
  var _setupAuthFailure = false;
  String Function(AppLocalizations l10n)? _setupError;
  var _reviewers = const <BorrowReviewer>[];
  var _selectedReviewerIds = <String>{};
  var _completed = false;
  var _resolvingUnlock = false;
  var _reviewDialogOpen = false;
  var _pendingBindSync = false;
  var _accountSerial = 0;
  Route<dynamic>? _reviewDialogRoute;
  _BorrowFeedback? _feedback;

  @override
  void dispose() {
    _setupToken?.cancel();
    _boundSubmission?.removeListener(_onSubmissionChanged);
    _boundSubmission = null;
    _phoneController.dispose();
    _reasonController.dispose();
    _attendanceController.dispose();
    super.dispose();
  }

  void _onSubmissionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _scheduleBind(BorrowSubmission submission) {
    if (_pendingBindSync) {
      return;
    }
    _pendingBindSync = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingBindSync = false;
      if (!mounted) {
        return;
      }
      final current = ref.read(borrowSubmissionProvider).value;
      if (current != null && !identical(_boundSubmission, current)) {
        _bindSubmission(current);
      }
    });
  }

  void _bindSubmission(BorrowSubmission next) {
    _boundSubmission?.removeListener(_onSubmissionChanged);
    _boundSubmission = next;
    next.addListener(_onSubmissionChanged);
    unawaited(_loadSetup(next));
  }

  Future<void> _loadSetup(BorrowSubmission submission) async {
    _setupToken?.cancel();
    final token = _setupToken = CancelToken();
    final serial = ++_setupSerial;
    if (mounted) {
      setState(() {
        _loadingSetup = true;
        _setupReady = false;
        _setupAuthFailure = false;
        _setupError = null;
        _reviewers = const [];
        _selectedReviewerIds = {};
      });
    }
    try {
      final setup = await submission.prepare(
        widget.selection.roomId,
        cancelToken: token,
      );
      if (!mounted || serial != _setupSerial || token.isCancelled) {
        return;
      }
      final validPeriods =
          setup.nodes.contains(widget.selection.start) &&
          setup.nodes.contains(widget.selection.end) &&
          widget.selection.start <= widget.selection.end;
      if (!validPeriods) {
        setState(() {
          _loadingSetup = false;
          _setupReady = false;
          _setupError = (l10n) => l10n.borrowPeriodsUnavailable;
        });
        return;
      }
      setState(() {
        _loadingSetup = false;
        _setupReady = true;
        _reviewers = setup.reviewers;
        _selectedReviewerIds = setup.defaultReviewerIds.toSet();
      });
    } on SchoolRequestCancelled {
      return;
    } on Object catch (error) {
      if (!mounted || serial != _setupSerial || token.isCancelled) {
        return;
      }
      final mapped = _mapSetupError(error);
      setState(() {
        _loadingSetup = false;
        _setupReady = false;
        _setupAuthFailure = mapped.authFailure;
        _setupError = mapped.message;
      });
    }
  }

  ({String Function(AppLocalizations l10n) message, bool authFailure})
  _mapSetupError(Object error) {
    if (error is BorrowException) {
      return (
        message: (l10n) => borrowProblemMessage(error.problem, l10n),
        authFailure: false,
      );
    }
    if (error is BorrowValidationException) {
      return (
        message: (l10n) => borrowInputMessage(error.problem, l10n),
        authFailure: false,
      );
    }
    if (error is SchoolAuthenticationException) {
      return (
        message: (l10n) => l10n.schoolErrorSessionExpired,
        authFailure: true,
      );
    }
    if (error is SchoolLoginException) {
      return (
        message: (l10n) => error.needsCaptcha
            ? l10n.schoolErrorLoginCaptcha
            : l10n.schoolErrorLoginFailed,
        authFailure: true,
      );
    }
    if (error is SchoolNetworkException) {
      return (message: (l10n) => l10n.schoolErrorNetwork, authFailure: false);
    }
    if (error is SchoolRateLimitException) {
      return (
        message: (l10n) => l10n.schoolErrorRateLimited,
        authFailure: false,
      );
    }
    if (error is SchoolResponseException) {
      return (
        message: (l10n) => _schoolResponseMessage(error.problem, l10n),
        authFailure: false,
      );
    }
    return (
      message: (l10n) => l10n.borrowReviewersLoadFailed,
      authFailure: false,
    );
  }

  String _schoolResponseMessage(
    SchoolResponseProblem problem,
    AppLocalizations l10n,
  ) => switch (problem) {
    SchoolResponseProblem.incomplete => l10n.coreSchoolErrorIncomplete,
    SchoolResponseProblem.unavailable => l10n.coreSchoolErrorUnavailable,
    SchoolResponseProblem.profileMismatch =>
      l10n.coreSchoolErrorProfileMismatch,
    SchoolResponseProblem.missingLoginSession =>
      l10n.coreSchoolErrorLoginNoSession,
    SchoolResponseProblem.studentsOnly => l10n.coreSchoolErrorStudentsOnly,
  };

  void _onDraftEdited(BorrowSubmission submission) {
    submission.clearConfirmation();
    if (_feedback != null) {
      setState(() => _feedback = null);
    }
  }

  /// 换号后旧账号的表单和核对弹窗都不能带进新账号。
  void _resetForAccountChange() {
    _phoneController.clear();
    _reasonController.clear();
    _attendanceController.clear();
    final route = _reviewDialogRoute;
    _reviewDialogRoute = null;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
  }

  void _toggleReviewer(BorrowSubmission submission, String reviewerId) {
    submission.clearConfirmation();
    setState(() {
      if (!_selectedReviewerIds.remove(reviewerId)) {
        _selectedReviewerIds.add(reviewerId);
      }
      _feedback = null;
    });
  }

  Future<void> _openBorrowRecords() async {
    await BaseNavigator.push<void>(context, const BorrowRecordsView());
  }

  Future<void> _confirmUnlock(BorrowSubmission submission) async {
    if (_resolvingUnlock ||
        !submission.armed ||
        !submission.pending ||
        submission.busy) {
      return;
    }
    setState(() {
      _resolvingUnlock = true;
      _feedback = null;
    });
    try {
      final unlocked = await submission.confirmUnlock();
      if (!mounted) {
        return;
      }
      setState(() {
        _feedback = unlocked
            ? _BorrowFeedback(
                tone: _FeedbackTone.success,
                message: (l10n) => l10n.borrowUnlockSucceeded,
              )
            : _BorrowFeedback(
                tone: _FeedbackTone.error,
                message: (l10n) => l10n.borrowUnlockFailed,
              );
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => l10n.borrowUnlockFailed,
        );
      });
    } finally {
      if (mounted) {
        setState(() => _resolvingUnlock = false);
      }
    }
  }

  Future<void> _reviewAndConfirm(
    BorrowSubmission submission,
    bool isPending,
  ) async {
    if (_loadingSetup ||
        !_setupReady ||
        submission.busy ||
        isPending ||
        _completed ||
        _reviewDialogOpen) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final orderedReviewers = [
      for (final reviewer in _reviewers)
        if (_selectedReviewerIds.contains(reviewer.id)) reviewer.id,
    ];
    final draft = BorrowDraft(
      roomId: widget.selection.roomId,
      roomLabel: widget.selection.roomLabel,
      date: widget.selection.date,
      start: widget.selection.start,
      end: widget.selection.end,
      phone: _phoneController.text,
      reason: _reasonController.text,
      attendance: _attendanceController.text,
      reviewerIds: orderedReviewers,
    );
    final BorrowConfirmation confirmation;
    try {
      confirmation = submission.confirmDraft(draft, _reviewers);
    } on BorrowValidationException catch (error) {
      setState(() {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => borrowInputMessage(error.problem, l10n),
        );
      });
      return;
    }

    setState(() {
      _reviewDialogOpen = true;
      _feedback = null;
    });

    final dialogSerial = _accountSerial;
    final _DialogSubmitResult? result;
    try {
      result = await showFloatingDialog<_DialogSubmitResult>(
        context: context,
        dismissible: false,
        child: Builder(
          builder: (dialogContext) {
            _reviewDialogRoute = ModalRoute.of(dialogContext);
            return _BorrowConfirmDialog(
              submission: submission,
              confirmation: confirmation,
              selection: widget.selection,
              reviewers: _reviewers,
            );
          },
        ),
      );
    } finally {
      _reviewDialogRoute = null;
      if (mounted) {
        setState(() => _reviewDialogOpen = false);
      }
    }

    if (!mounted) {
      return;
    }
    // 弹窗期间换过账号：旧账号的核对结果一律丢弃。
    if (result == null || dialogSerial != _accountSerial) {
      submission.clearConfirmation();
      return;
    }
    switch (result) {
      case _DialogOutcomeResult(:final outcome, :final rejectionReason):
        _applyOutcome(outcome, rejectionReason);
      case _DialogErrorResult(:final error):
        _applyPrecheckError(error);
    }
  }

  void _applyOutcome(BorrowOutcome outcome, String? rejectionReason) {
    setState(() {
      switch (outcome) {
        case BorrowOutcome.accepted:
          _completed = true;
          _feedback = _BorrowFeedback(
            tone: _FeedbackTone.success,
            message: (l10n) => l10n.borrowOutcomeAccepted,
            showRecordsAction: true,
          );
        case BorrowOutcome.rejected:
          final reason = rejectionReason?.trim();
          _feedback = _BorrowFeedback(
            tone: _FeedbackTone.error,
            message: (l10n) => reason != null && reason.isNotEmpty
                ? l10n.borrowRejectedTitle
                : l10n.borrowRejected,
            detail: reason != null && reason.isNotEmpty ? reason : null,
          );
        case BorrowOutcome.authenticationRejected:
          _feedback = _BorrowFeedback(
            tone: _FeedbackTone.warning,
            message: (l10n) => l10n.schoolErrorSessionExpired,
            authFailure: true,
          );
        case BorrowOutcome.unconfirmed:
          _feedback = _BorrowFeedback(
            tone: _FeedbackTone.warning,
            message: (l10n) => l10n.borrowSubmissionUnknown,
            showRecordsAction: true,
          );
      }
    });
  }

  void _applyPrecheckError(Object error) {
    setState(() {
      if (error is BorrowException) {
        _feedback = _BorrowFeedback(
          tone: error.problem == BorrowProblem.pending
              ? _FeedbackTone.warning
              : _FeedbackTone.error,
          message: (l10n) => borrowProblemMessage(error.problem, l10n),
          showRecordsAction: error.problem == BorrowProblem.pending,
          showReloadReviewersAction:
              error.problem == BorrowProblem.reviewersChanged,
        );
        return;
      }
      if (error is BorrowValidationException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => borrowInputMessage(error.problem, l10n),
        );
        return;
      }
      if (error is SchoolAuthenticationException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.warning,
          message: (l10n) => l10n.schoolErrorSessionExpired,
          authFailure: true,
        );
        return;
      }
      if (error is SchoolLoginException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.warning,
          message: (l10n) => error.needsCaptcha
              ? l10n.schoolErrorLoginCaptcha
              : l10n.schoolErrorLoginFailed,
          authFailure: true,
        );
        return;
      }
      if (error is SchoolNetworkException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => l10n.borrowPrecheckNetworkFailed,
        );
        return;
      }
      if (error is SchoolRateLimitException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => l10n.borrowPrecheckRateLimited,
        );
        return;
      }
      if (error is SchoolResponseException) {
        _feedback = _BorrowFeedback(
          tone: _FeedbackTone.error,
          message: (l10n) => l10n.borrowPrecheckVerifyFailed,
          showReloadReviewersAction: true,
        );
        return;
      }
      if (error is SchoolRequestCancelled) {
        return;
      }
      // 任何未知异常按未确认处理，绝不自动重试。
      _feedback = _BorrowFeedback(
        tone: _FeedbackTone.warning,
        message: (l10n) => l10n.borrowSubmissionUnknown,
        showRecordsAction: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    ref.listen<(String, bool)?>(
      appStateProvider.select((s) {
        final a = s.value;
        return a == null ? null : (a.account, a.authenticated);
      }),
      (previous, next) {
        if (previous == null || next == null) {
          return;
        }
        final submission = _boundSubmission;
        if (submission == null) {
          return;
        }
        final (beforeAccount, beforeAuth) = previous;
        final (afterAccount, afterAuth) = next;
        if (beforeAccount != afterAccount) {
          _accountSerial++;
          _resetForAccountChange();
          setState(() {
            _completed = false;
            _feedback = null;
            _selectedReviewerIds = {};
          });
          if (afterAccount.isNotEmpty) {
            unawaited(_loadSetup(submission));
          }
          return;
        }
        if (!beforeAuth &&
            afterAuth &&
            afterAccount.isNotEmpty &&
            (_setupAuthFailure || (_feedback?.authFailure ?? false))) {
          setState(() => _feedback = null);
          unawaited(_loadSetup(submission));
        }
      },
    );

    final submissionAsync = ref.watch(borrowSubmissionProvider);
    final borrowPending = ref.watch(
      appStateProvider.select((s) => s.value?.borrowSubmissionPending ?? false),
    );

    if (submissionAsync.hasError) {
      return PageScaffold(
        title: l10n.featureEntryBorrowApplication,
        body: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              top: context.contentTopPadding,
              bottom: context.bottomInset,
            ),
            child: NullStatus(
              label: l10n.borrowRestoreFailed,
              illustration: const FeatureIllustration(
                HatuGlyphs.doorOpen,
                isError: true,
              ),
            ),
          ),
        ),
      );
    }

    final submission = submissionAsync.value;
    if (submission != null && !identical(_boundSubmission, submission)) {
      _scheduleBind(submission);
    }

    if (submissionAsync.isLoading || submission == null) {
      return PageScaffold(
        title: l10n.featureEntryBorrowApplication,
        isLoading: true,
        body: const Center(child: ActivityIndicator()),
      );
    }

    final isPending = submission.pending || borrowPending;
    final submitting = submission.busy;
    final editable = !submitting && !_completed;
    final canReview =
        !_loadingSetup &&
        _setupReady &&
        !submitting &&
        !isPending &&
        !_completed &&
        !_reviewDialogOpen &&
        _reviewers.isNotEmpty;

    return PageScaffold(
      title: l10n.featureEntryBorrowApplication,
      isLoading: _loadingSetup || submitting,
      resizeToAvoidBottomInset: true,
      body: Builder(
        builder: (context) => _buildBody(
          context,
          submission: submission,
          isPending: isPending,
          submitting: submitting,
          editable: editable,
          canReview: canReview,
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required BorrowSubmission submission,
    required bool isPending,
    required bool submitting,
    required bool editable,
    required bool canReview,
  }) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final selection = widget.selection;
    final roomLabel = selection.roomLabel.isEmpty
        ? l10n.classroomLocationMissing
        : selection.roomLabel;

    return ListView(
      padding: context.listInsets.page(
        top: context.contentTopPadding,
        bottom: 24 + context.bottomInset,
      ),
      children: [
        Card(
          radius: AppCorner.lg,
          inert: true,
          padding: figureCardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                roomLabel,
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: colorScheme.onSurface),
              ),
              Text(
                l10n.borrowSummaryDatePeriodsTemplate(
                  selection.date.date,
                  selection.start,
                  selection.end,
                ),
                style: AppTextStyle.subheadline
                    .of(context)
                    .toTabular
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
              if (selection.capacity.trim().isNotEmpty)
                Text(
                  l10n.classroomSeatSummaryTemplate(selection.capacity),
                  style: AppTextStyle.footnote
                      .of(context)
                      .toTabular
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              Text(
                l10n.borrowSystemNotice,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (isPending && !submitting) ...[
          const SizedBox(height: 12),
          _PendingLockCard(
            armed: submission.armed,
            resolving: _resolvingUnlock,
            canUnlock: submission.pending && !submitting && !_resolvingUnlock,
            onViewRecords: () => unawaited(_openBorrowRecords()),
            onArmUnlock: submission.armUnlock,
            onConfirmUnlock: () => unawaited(_confirmUnlock(submission)),
          ),
        ],
        if (_feedback case final feedback?) ...[
          const SizedBox(height: 12),
          _FeedbackCard(
            feedback: feedback,
            onRelogin: () => openSchoolWebLogin(ref),
            onViewRecords: () => unawaited(_openBorrowRecords()),
            onReloadReviewers: () => unawaited(_loadSetup(submission)),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          radius: AppCorner.lg,
          inert: true,
          padding: figureCardPadding,
          child: FilledInputTheme(
            borderRadius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                _LabeledField(
                  label: l10n.borrowFieldPhone,
                  child: TextField(
                    controller: _phoneController,
                    enabled: editable,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(hintText: l10n.borrowPhoneHint),
                    onChanged: (_) => _onDraftEdited(submission),
                  ),
                ),
                _LabeledField(
                  label: l10n.borrowFieldReason,
                  child: TextField(
                    controller: _reasonController,
                    enabled: editable,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    decoration: InputDecoration(
                      hintText: l10n.borrowReasonHint,
                    ),
                    onChanged: (_) => _onDraftEdited(submission),
                  ),
                ),
                _LabeledField(
                  label: l10n.borrowFieldAttendanceOptional,
                  child: TextField(
                    controller: _attendanceController,
                    enabled: editable,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: l10n.borrowAttendanceHint,
                    ),
                    onChanged: (_) => _onDraftEdited(submission),
                  ),
                ),
              ],
            ),
          ),
        ),
        ListHeader(
          title: l10n.borrowReviewersHeader,
          trailing: TonalButton(
            size: TonalButtonSize.compact,
            glyph: AppGlyphs.refresh,
            label: l10n.borrowReviewersReload,
            onPressed: !_loadingSetup && !submitting && !_completed
                ? () => unawaited(_loadSetup(submission))
                : null,
          ),
        ),
        if (_loadingSetup)
          Card(
            radius: AppCorner.lg,
            inert: true,
            padding: figureCardPadding,
            child: Row(
              spacing: 10,
              children: [
                const ActivityIndicator(size: 16),
                Expanded(
                  child: Text(
                    l10n.borrowReviewersLoading,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          )
        else if (_setupError != null)
          FeatureStatusCard(
            message: _setupError!(l10n),
            authFailure: _setupAuthFailure,
            loading: _loadingSetup,
            onRelogin: () => openSchoolWebLogin(ref),
            onRetry: () => unawaited(_loadSetup(submission)),
          )
        else if (_reviewers.isEmpty)
          Card(
            radius: AppCorner.lg,
            inert: true,
            padding: figureCardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Text(
                  l10n.borrowReviewersEmpty,
                  style: AppTextStyle.subheadline
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
                TonalButton(
                  size: TonalButtonSize.section,
                  label: l10n.borrowReviewersReload,
                  onPressed: !submitting && !_completed
                      ? () => unawaited(_loadSetup(submission))
                      : null,
                ),
              ],
            ),
          )
        else ...[
          generateGroup([
            for (final reviewer in _reviewers)
              DecorationListItem(
                key: ValueKey('reviewer:${reviewer.id}'),
                leading: Checkbox(
                  value: _selectedReviewerIds.contains(reviewer.id),
                  onChanged: editable
                      ? (_) => _toggleReviewer(submission, reviewer.id)
                      : null,
                ),
                title: Text(reviewer.name),
                onPressed: editable
                    ? () => _toggleReviewer(submission, reviewer.id)
                    : null,
              ),
          ]),
          ListFooter(
            text: l10n.borrowReviewersSelectedTemplate(
              _selectedReviewerIds.length,
            ),
            last: true,
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: canReview
              ? () => unawaited(_reviewAndConfirm(submission, isPending))
              : null,
          child: Text(
            submitting ? l10n.borrowSubmitting : l10n.borrowActionReview,
          ),
        ),
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: true)
              .copyWith(color: context.colorScheme.onSurfaceVariant),
        ),
        child,
      ],
    );
  }
}

class _PendingLockCard extends StatelessWidget {
  const _PendingLockCard({
    required this.armed,
    required this.resolving,
    required this.canUnlock,
    required this.onViewRecords,
    required this.onArmUnlock,
    required this.onConfirmUnlock,
  });

  final bool armed;
  final bool resolving;
  final bool canUnlock;
  final VoidCallback onViewRecords;
  final VoidCallback onArmUnlock;
  final VoidCallback onConfirmUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final unlockLabel = resolving
        ? l10n.borrowUnlocking
        : armed
        ? l10n.borrowConfirmUnlock
        : l10n.borrowAllowResubmit;

    return Semantics(
      liveRegion: true,
      child: Card(
        radius: AppCorner.lg,
        inert: true,
        padding: figureCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: GlyphIcon(
                    AppGlyphs.warning,
                    size: 18,
                    color: colorScheme.warning,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        l10n.borrowPending,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.warning),
                      ),
                      if (armed)
                        Text(
                          l10n.borrowConfirmUnlockHint,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: onViewRecords,
                  child: Text(l10n.borrowViewMyRecords),
                ),
                TonalButton(
                  size: TonalButtonSize.section,
                  label: unlockLabel,
                  onPressed: canUnlock
                      ? (armed ? onConfirmUnlock : onArmUnlock)
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({
    required this.feedback,
    required this.onRelogin,
    required this.onViewRecords,
    required this.onReloadReviewers,
  });

  final _BorrowFeedback feedback;
  final VoidCallback onRelogin;
  final VoidCallback onViewRecords;
  final VoidCallback onReloadReviewers;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final (glyph, toneColor) = switch (feedback.tone) {
      _FeedbackTone.success => (AppGlyphs.checkCircle, colorScheme.success),
      _FeedbackTone.warning => (AppGlyphs.warning, colorScheme.warning),
      _FeedbackTone.error => (AppGlyphs.error, colorScheme.error),
      _FeedbackTone.info => (AppGlyphs.info, colorScheme.primary),
    };
    final hasActions =
        feedback.authFailure ||
        feedback.showRecordsAction ||
        feedback.showReloadReviewersAction;

    return Semantics(
      liveRegion: true,
      child: Card(
        radius: AppCorner.lg,
        inert: true,
        padding: figureCardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: GlyphIcon(glyph, size: 18, color: toneColor),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        feedback.message(l10n),
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: toneColor),
                      ),
                      if (feedback.detail != null)
                        Text(
                          feedback.detail!,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasActions)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (feedback.authFailure)
                    FilledButton(
                      onPressed: onRelogin,
                      child: Text(l10n.coreActionRelogin),
                    ),
                  if (feedback.showRecordsAction)
                    FilledButton(
                      onPressed: onViewRecords,
                      child: Text(l10n.borrowViewMyRecords),
                    ),
                  if (feedback.showReloadReviewersAction)
                    TonalButton(
                      size: TonalButtonSize.section,
                      label: l10n.borrowReviewersReload,
                      onPressed: onReloadReviewers,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _BorrowConfirmDialog extends StatefulWidget {
  const _BorrowConfirmDialog({
    required this.submission,
    required this.confirmation,
    required this.selection,
    required this.reviewers,
  });

  final BorrowSubmission submission;
  final BorrowConfirmation confirmation;
  final BorrowRoomSelection selection;
  final List<BorrowReviewer> reviewers;

  @override
  State<_BorrowConfirmDialog> createState() => _BorrowConfirmDialogState();
}

class _BorrowConfirmDialogState extends State<_BorrowConfirmDialog> {
  var _started = false;

  Future<void> _submitOnce() async {
    if (_started || widget.submission.busy || widget.submission.pending) {
      return;
    }
    setState(() => _started = true);
    try {
      final outcome = await widget.submission.submit();
      if (mounted) {
        Navigator.of(context).pop(
          _DialogOutcomeResult(outcome, widget.submission.lastRejectionReason),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        Navigator.of(context).pop(_DialogErrorResult(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = context.colorScheme;
    final draft = widget.confirmation.draft;
    final reviewerNames = [
      for (final reviewer in widget.reviewers)
        if (draft.reviewerIds.contains(reviewer.id)) reviewer.name,
    ].join(l10n.timetablePeriodSeparator);

    final fields = <(String, String)>[
      (
        l10n.borrowConfirmFieldRoom,
        draft.roomLabel.trim().isEmpty
            ? l10n.classroomLocationMissing
            : draft.roomLabel,
      ),
      (
        l10n.borrowConfirmFieldCapacity,
        widget.selection.capacity.trim().isEmpty
            ? l10n.featureFieldNotProvided
            : widget.selection.capacity,
      ),
      (l10n.borrowConfirmFieldDate, draft.date.date),
      (
        l10n.borrowConfirmFieldPeriods,
        l10n.classroomPeriodRangeTemplate(draft.start, draft.end),
      ),
      (l10n.borrowFieldPhone, draft.phone.trim()),
      (l10n.borrowFieldReason, draft.reason.trim()),
      (
        l10n.borrowConfirmFieldAttendance,
        draft.attendance.trim().isEmpty
            ? l10n.borrowConfirmAttendanceEmpty
            : draft.attendance.trim(),
      ),
      (l10n.borrowConfirmFieldType, l10n.borrowConfirmTypeNonTeaching),
      (l10n.borrowConfirmFieldMultimedia, l10n.borrowConfirmMultimediaNo),
      (l10n.borrowConfirmFieldReviewers, reviewerNames),
    ];

    return ListenableBuilder(
      listenable: widget.submission,
      builder: (context, _) {
        final busy = _started || widget.submission.busy;
        final canSubmit = !busy && !widget.submission.pending;
        return PopScope<void>(
          canPop: !busy,
          child: AlertDialog(
            title: l10n.borrowConfirmTitle,
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.borrowBackToEdit),
              ),
              TextButton(
                onPressed: canSubmit ? () => unawaited(_submitOnce()) : null,
                child: Text(
                  busy ? l10n.borrowSubmitting : l10n.borrowConfirmSubmit,
                ),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final (label, value) in fields)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        label,
                        style: AppTextStyle.caption1
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                      Text(
                        value,
                        style: AppTextStyle.subheadline
                            .of(context)
                            .toTabular
                            .copyWith(color: colorScheme.onSurface),
                      ),
                    ],
                  ),
                if (busy)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      spacing: 8,
                      children: [
                        const ActivityIndicator(size: 14),
                        Expanded(
                          child: Text(
                            l10n.borrowSubmitting,
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

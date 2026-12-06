import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';
import '../classroom/classroom_repository.dart';
import '../core/feature_cache.dart';
import 'borrow_repository.dart';
import 'borrow_submission.dart';

/// 只在账号或会话代际变化时重新绑定。
final borrowSubmissionProvider = FutureProvider<BorrowSubmission>((ref) async {
  final appFuture = ref.watch(appControllerProvider.future);
  final storeFuture = ref.watch(academicStoreProvider.future);
  final app = await appFuture;
  final store = await storeFuture;
  if (!ref.mounted) throw StateError('Borrow submission provider disposed');
  final submission = BorrowSubmission(
    repository: BorrowRepository(app),
    journal: store.borrows,
    submit: (payload, {cancelToken}) =>
        app.submitBorrow(payload, cancelToken: cancelToken),
    onPending: app.setBorrowSubmissionPending,
    onAuthenticationFailure: app.noteBorrowAuthenticationFailure,
    invalidateRecords: () async {
      final account = app.state.account;
      if (account.isEmpty) return;
      await store.features.invalidate(
        FeatureCacheKey(account, ClassroomRepository.borrowRecordsPath),
      );
    },
    generation: () => app.featureGeneration,
    currentAccount: () => app.state.account,
  );
  final subscription = app.changes.listen((_) {
    unawaited(submission.bindAccount(app.state.account));
  });
  ref.onDispose(() {
    unawaited(subscription.cancel());
    submission.dispose();
  });
  await submission.bindAccount(app.state.account);
  return submission;
});

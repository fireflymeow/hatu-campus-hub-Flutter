import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../chaoxing/chaoxing_controller.dart';
import '../ityxb/ityxb_controller.dart';
import 'homework_aggregator.dart';
import 'homework_vault_store.dart';

final homeworkVaultStoreProvider = Provider<HomeworkVaultStore>(
  (_) => HomeworkVaultStore(),
);

Future<void> _initialLoad(Future<void> request) async {
  try {
    await request;
  } on DioException catch (e) {
    if (!CancelToken.isCancel(e)) rethrow;
  }
}

final chaoxingControllerProvider = ChangeNotifierProvider<ChaoxingController>((
  ref,
) {
  final c = ChaoxingController(
    homeworkVault: ref.watch(homeworkVaultStoreProvider),
  );
  unawaited(_initialLoad(c.refresh()));
  return c;
});
final ityxbControllerProvider = ChangeNotifierProvider<ItyxbController>((ref) {
  final c = ItyxbController(
    homeworkVault: ref.watch(homeworkVaultStoreProvider),
  );
  unawaited(_initialLoad(c.refresh()));
  return c;
});
final homeworkDueSoonProvider = Provider<bool>(
  (ref) => ref.watch(homeworkAnyDueSoonProvider),
);

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/app_providers.dart';

enum TimetableView {
  weekGrid('WEEK_GRID'),
  weekTimeline('WEEK_TIMELINE'),
  day('DAY');

  const TimetableView(this.storedName);

  final String storedName;

  static TimetableView fromStored(String? value) =>
      values.where((view) => view.storedName == value).firstOrNull ?? weekGrid;
}

final timetableViewPreferenceProvider =
    AsyncNotifierProvider<TimetableViewPreference, TimetableView>(
      TimetableViewPreference.new,
    );

class TimetableViewPreference extends AsyncNotifier<TimetableView> {
  static const _key = 'timetable-view';
  Future<void> _pendingWrite = Future.value();

  @override
  Future<TimetableView> build() async {
    final store = await ref.watch(appStoreProvider.future);
    return TimetableView.fromStored(await store.readDevicePreference(_key));
  }

  Future<void> select(TimetableView view) {
    final write = _pendingWrite.then((_) async {
      if (!ref.mounted) return;
      await future;
      if (!ref.mounted) return;
      final store = await ref.read(appStoreProvider.future);
      if (!ref.mounted) return;
      await store.writeDevicePreference(_key, view.storedName);
      if (ref.mounted) state = AsyncData(view);
    });
    _pendingWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }
}

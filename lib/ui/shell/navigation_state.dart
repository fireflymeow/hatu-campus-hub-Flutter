import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/ui/shell/destination.dart';

final currentDestinationProvider =
    NotifierProvider<CurrentDestination, AppDestination>(
      CurrentDestination.new,
    );

class CurrentDestination extends Notifier<AppDestination> {
  @override
  AppDestination build() => AppDestination.timetable;

  void select(AppDestination destination) => state = destination;
}

final profileFeatureRequestProvider =
    NotifierProvider<ProfileFeatureRequest, bool>(ProfileFeatureRequest.new);

class ProfileFeatureRequest extends Notifier<bool> {
  @override
  bool build() => false;

  void open() {
    ref
        .read(currentDestinationProvider.notifier)
        .select(AppDestination.profile);
    state = true;
  }

  void consume() => state = false;
}

/// 侧栏展开与否；设置持久化前只存在内存里。
final sidebarExpandedProvider = NotifierProvider<SidebarExpanded, bool>(
  SidebarExpanded.new,
);

class SidebarExpanded extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

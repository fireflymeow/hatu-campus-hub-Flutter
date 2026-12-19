// Derived from chen08209/FlClash (GPL-3.0): lib/pages/home.dart、lib/manager/app_manager.dart（已修改）

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hatucampushub/app/appearance_preferences.dart';
import 'package:hatucampushub/app/brand.dart';
import 'package:hatucampushub/data/ai/ai_assistant_controller.dart';
import 'package:hatucampushub/data/ai/ai_assistant_models.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_launcher.dart';
import 'package:hatucampushub/data/dingtalk/dingtalk_provider.dart';
import 'package:hatucampushub/data/homework/homework_providers.dart';
import 'package:hatucampushub/data/plugins/plugin_manager.dart';
import 'package:hatucampushub/data/plugins/plugin_package.dart';
import 'package:hatucampushub/data/widget/widget_models.dart';
import 'package:hatucampushub/data/widget/widget_sync_connector.dart';
import 'package:hatucampushub/l10n/l10n.dart';
import 'package:hatucampushub/ui/feedback/app_message.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/shell/ai_entry_button.dart';
import 'package:hatucampushub/ui/shell/destination.dart';
import 'package:hatucampushub/ui/shell/homework_badge.dart';
import 'package:hatucampushub/ui/shell/navigation_state.dart';
import 'package:hatucampushub/ui/shell/plugin_floating_ball.dart';
import 'package:hatucampushub/views/ai/ai_assistant_overlay.dart';
import 'package:hatucampushub/views/features/announcement_view.dart';
import 'package:hatucampushub/views/features/classroom_query_view.dart';
import 'package:hatucampushub/views/features/cultivate_plan_view.dart';
import 'package:hatucampushub/views/features/features_view.dart';
import 'package:hatucampushub/views/features/grades_view.dart';
import 'package:hatucampushub/views/homework/homework_view.dart';
import 'package:hatucampushub/views/library/library_web_view.dart';
import 'package:hatucampushub/views/profile_view.dart';
import 'package:hatucampushub/views/schedule/schedule_view.dart';
import 'package:hatucampushub/views/settings/widget_editor_view.dart';
import 'package:hatucampushub/views/timetable/timetable_view.dart';
import 'package:prism_ui/prism_ui.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _drewFirstFrame = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<WidgetConfigureRequest?>(widgetConfigureRequestProvider, (
      _,
      next,
    ) {
      if (next != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _consumeWidgetConfigureRequest(),
        );
      }
    });
    ref.listenManual<WidgetShortcutRequest?>(widgetShortcutRequestProvider, (
      _,
      next,
    ) {
      if (next != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _consumeWidgetShortcutRequest(),
        );
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _drewFirstFrame = true);
      _consumeWidgetConfigureRequest();
      _consumeWidgetShortcutRequest();
    });
  }

  void _consumeWidgetConfigureRequest() {
    if (!mounted) return;
    final req = ref.read(widgetConfigureRequestProvider);
    if (req == null) return;
    ref.read(widgetConfigureRequestProvider.notifier).consume();
    unawaited(
      BaseNavigator.push<void>(
        context,
        WidgetEditorView(
          appWidgetId: req.appWidgetId,
          initialKind: req.widgetKind,
          initialHighlightSlot: req.slotIndex,
        ),
      ),
    );
  }

  void _consumeWidgetShortcutRequest() {
    if (!mounted) return;
    final req = ref.read(widgetShortcutRequestProvider);
    if (req == null) return;
    ref.read(widgetShortcutRequestProvider.notifier).consume();
    unawaited(_dispatchWidgetShortcut(req.shortcutId));
  }

  ResolvedFeatureNode? _findFeatureNodeByDriver(String driver) {
    final sections = ref.read(activeFeatureSectionsProvider);
    for (final section in sections) {
      for (final resolved in section.nodes) {
        if (resolved.node.driver?.trim() == driver) {
          return resolved;
        }
      }
    }
    return null;
  }

  Future<void> _dispatchWidgetShortcut(String shortcutId) async {
    if (!mounted) return;
    switch (shortcutId) {
      case 'timetable':
        ref
            .read(currentDestinationProvider.notifier)
            .select(AppDestination.timetable);
      case 'homework':
        ref
            .read(currentDestinationProvider.notifier)
            .select(AppDestination.homework);
      case 'ai':
        ref
            .read(aiOverlayControllerProvider.notifier)
            .openHalfScreen(
              source: _entrySourceOf(ref.read(currentDestinationProvider)),
            );
      case 'quick_schedule':
        ref
            .read(currentDestinationProvider.notifier)
            .select(AppDestination.schedule);
        await openHookScheduleAdd(context, ref, null);
      case 'classroom':
        final node = _findFeatureNodeByDriver('qiangzhi_classroom_borrow');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          await BaseNavigator.push<void>(context, const ClassroomQueryView());
        }
      case 'grades':
        final node = _findFeatureNodeByDriver('qiangzhi_grades');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          await BaseNavigator.push<void>(context, const GradesView());
        }
      case 'cultivate_plan':
        final node = _findFeatureNodeByDriver('qiangzhi_cultivate_plan');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          await BaseNavigator.push<void>(context, const CultivatePlanView());
        }
      case 'announcement':
        final node = _findFeatureNodeByDriver('qiangzhi_announcement');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          await BaseNavigator.push<void>(context, const AnnouncementView());
        }
      case 'library':
        final node = _findFeatureNodeByDriver('hatu_library_web');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          await BaseNavigator.push<void>(context, const LibraryWebView());
        }
      case 'night_checkin':
        final node = _findFeatureNodeByDriver('dingtalk_night_check_in');
        if (node != null) {
          await activateFeatureNode(context, ref, node);
        } else {
          final result = await ref
              .read(dingTalkLauncherProvider)
              .open(DingTalkService.nightCheckIn);
          if (!mounted) return;
          if (result == DingTalkOpenResult.requested) {
            showAppToast(
              context,
              context.l10n.dingtalkOpenRequested,
              level: BannerLevel.success,
            );
          } else if (result == DingTalkOpenResult.failed) {
            showAppToast(
              context,
              context.l10n.dingtalkOpenFailed,
              level: BannerLevel.warning,
            );
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dueSoon = _drewFirstFrame && ref.watch(homeworkDueSoonProvider);
    return _HomeBackScope(
      child: _SidebarContainer(
        dueSoon: dueSoon,
        child: _HomeShell(dueSoon: dueSoon, child: const _HomePageView()),
      ),
    );
  }
}

Widget _viewOf(AppDestination destination) => switch (destination) {
  AppDestination.timetable => const TimetablePage(),
  AppDestination.schedule => const ScheduleView(),
  AppDestination.homework => const HomeworkView(),
  AppDestination.profile => const ProfileView(),
};

Widget _withHomeworkBadge(bool visible, AppLocalizations l10n, Widget child) =>
    HomeworkBadge(
      visible: visible,
      glyph: AppDestination.homework.glyph,
      label: l10n.homeworkDueSoon,
      child: child,
    );

final _dockDestinationsCache = Expando<List<NavigationDockDestination>>();
final _sidebarDestinationsCache = Expando<List<SidebarDestination>>();

List<NavigationDockDestination> _dockDestinationsOf(AppLocalizations l10n) =>
    _dockDestinationsCache[l10n] ??= List.unmodifiable([
      for (final destination in AppDestination.values)
        NavigationDockDestination(
          glyph: destination.glyph,
          label: destination.labelOf(l10n),
        ),
    ]);

List<SidebarDestination> _sidebarDestinationsOf(AppLocalizations l10n) =>
    _sidebarDestinationsCache[l10n] ??= List.unmodifiable([
      for (final destination in AppDestination.values)
        SidebarDestination(
          glyph: destination.glyph,
          label: destination.labelOf(l10n),
        ),
    ]);

class _HomeShell extends ConsumerWidget {
  const _HomeShell({required this.dueSoon, required this.child});

  final bool dueSoon;

  final Widget child;

  static const _dockedBarHeight = 80.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = ViewScope.isMobileOf(context);
    final l10n = context.l10n;
    final destinations = _dockDestinationsOf(l10n);
    final barStyle = ref.watch(
      appearancePreferenceProvider.select(
        (s) => s.value?.navigationBarStyle ?? NavigationBarStyle.floating,
      ),
    );
    final isDocked = barStyle == NavigationBarStyle.docked;
    final bottomInset = !isMobile
        ? 0.0
        : isDocked
        ? _dockedBarHeight + MediaQuery.paddingOf(context).bottom
        : NavigationDock.insetOf(context);
    final bottomMargin = math.max(21.0, MediaQuery.paddingOf(context).bottom);
    final dockHeight = NavigationDock.heightOf(context);
    return Surface(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Stack(
        children: [
          Positioned.fill(
            child: FocusTraversalGroup(
              policy: PageTraversalPolicy(),
              child: BottomInsetScope(
                inset: bottomInset,
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: isMobile,
                  removeLeft: isMobile,
                  removeRight: isMobile,
                  child: child,
                ),
              ),
            ),
          ),
          if (isDocked)
            PositionedDirectional(
              start: 0,
              end: 0,
              bottom: 0,
              child: AnimatedVisibility.bottomNavigation(
                visible: isMobile,
                child: BarItemPresence.held(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    removeLeft: true,
                    removeRight: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: Divider.createBorderSide(context)),
                      ),
                      child: Surface(
                        color: SurfaceLevel.floatingOf(context.colorScheme)
                            .colorOf(context.colorScheme),
                        child: SafeArea(
                          top: false,
                          child: SizedBox(
                            height: _dockedBarHeight,
                            child: Row(
                              children: [
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 12,
                                    end: 4,
                                  ),
                                  child: Consumer(
                                    builder: (context, ref, _) {
                                      final overlay = ref.watch(
                                        aiOverlayControllerProvider,
                                      );
                                      final isGenerating = ref.watch(
                                        aiAssistantControllerProvider.select(
                                          (s) => s.value?.isGenerating ?? false,
                                        ),
                                      );
                                      final current = ref.watch(
                                        currentDestinationProvider,
                                      );
                                      return AiStandaloneOrbButton(
                                        key: const ValueKey(
                                          'ai_standalone_orb_button',
                                        ),
                                        size: 48,
                                        compactLabel: true,
                                        docked: true,
                                        isOpen: overlay.isOpen,
                                        isGenerating: isGenerating,
                                        onPressed: () => _toggleAiOverlay(
                                          ref,
                                          overlay,
                                          current,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _withHomeworkBadge(
                                    dueSoon && isMobile,
                                    l10n,
                                    Consumer(
                                      builder: (context, ref, _) {
                                        final current = ref.watch(
                                          currentDestinationProvider,
                                        );
                                        return NavigationBar(
                                          selectedIndex: current.index,
                                          onDestinationSelected: (index) => ref
                                              .read(
                                                currentDestinationProvider
                                                    .notifier,
                                              )
                                              .select(
                                                AppDestination.values[index],
                                              ),
                                          destinations: [
                                            for (final (index, destination)
                                                in AppDestination
                                                    .values
                                                    .indexed)
                                              NavigationDestination(
                                                icon: AnimatedGlyph(
                                                  glyph: destination.glyph,
                                                  filled:
                                                      index == current.index,
                                                ),
                                                label: destination.labelOf(
                                                  l10n,
                                                ),
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else ...[
            PositionedDirectional(
              start: 21,
              bottom: bottomMargin,
              child: AnimatedVisibility.bottomNavigation(
                visible: isMobile,
                child: BarItemPresence.held(
                  child: Consumer(
                    builder: (context, ref, _) {
                      final overlay = ref.watch(aiOverlayControllerProvider);
                      final isGenerating = ref.watch(
                        aiAssistantControllerProvider.select(
                          (s) => s.value?.isGenerating ?? false,
                        ),
                      );
                      final current = ref.watch(currentDestinationProvider);
                      return AiStandaloneOrbButton(
                        key: const ValueKey('ai_standalone_orb_button'),
                        isOpen: overlay.isOpen,
                        isGenerating: isGenerating,
                        onPressed: () =>
                            _toggleAiOverlay(ref, overlay, current),
                      );
                    },
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: dockHeight + 10,
              end: 0,
              bottom: 0,
              child: AnimatedVisibility.bottomNavigation(
                visible: isMobile,
                child: BarItemPresence.held(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    removeLeft: true,
                    removeRight: true,
                    child: _withHomeworkBadge(
                      dueSoon && isMobile,
                      l10n,
                      Consumer(
                        builder: (context, ref, _) {
                          final current = ref.watch(currentDestinationProvider);
                          return NavigationDock(
                            destinations: destinations,
                            selectedIndex: current.index,
                            onSelected: (index) => ref
                                .read(currentDestinationProvider.notifier)
                                .select(AppDestination.values[index]),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const Positioned.fill(child: PluginFloatingBallOverlay()),
          const Positioned.fill(child: AiAssistantOverlay()),
        ],
      ),
    );
  }
}

class _SidebarContainer extends StatefulWidget {
  const _SidebarContainer({required this.dueSoon, required this.child});

  final bool dueSoon;

  final Widget child;

  @override
  State<_SidebarContainer> createState() => _SidebarContainerState();
}

class _SidebarContainerState extends State<_SidebarContainer> {
  final _sidebar = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final isMobile = ViewScope.isMobileOf(context);
    final canExpand = ViewScope.sizeOf(context).width > sidebarExpandBreakpoint;
    final colorScheme = context.colorScheme;
    final l10n = context.l10n;
    final destinations = _sidebarDestinationsOf(l10n);
    final dueSoon = widget.dueSoon;
    final hasSidebar = !isMobile;
    final isLtr = Directionality.of(context) == TextDirection.ltr;
    final layout = ColoredBox(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: Row(
        children: [
          AnimatedVisibility.sidebar(
            visible: hasSidebar,
            child: Consumer(
              builder: (context, ref, _) {
                final sidebarBlur = ref.watch(
                  appearancePreferenceProvider.select(
                    (s) => s.value?.sidebarBlur ?? true,
                  ),
                );
                final expanded = ref.watch(sidebarExpandedProvider);
                final current = ref.watch(currentDestinationProvider);
                final aiOverlayOpen = ref.watch(
                  aiOverlayControllerProvider.select((s) => s.isOpen),
                );
                final chrome = Surface(
                  color: sidebarBlur
                      ? colorScheme.chromeSurface.withValues(alpha: 0.78)
                      : colorScheme.chromeSurface,
                  shape: BorderDirectional(
                    end: Divider.createBorderSide(context),
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: !isLtr,
                    removeRight: isLtr,
                    child: Stack(
                      children: [
                        Semantics(
                          label: dueSoon && hasSidebar
                              ? l10n.homeworkDueSoon
                              : null,
                          child: NavigationSidebar(
                            key: _sidebar,
                            destinations: destinations,
                            selectedIndex: current.index,
                            expanded: canExpand && expanded,
                            onSelected: (index) => ref
                                .read(currentDestinationProvider.notifier)
                                .select(AppDestination.values[index]),
                            onToggle: canExpand
                                ? ref
                                      .read(sidebarExpandedProvider.notifier)
                                      .toggle
                                : null,
                          ),
                        ),
                        PositionedDirectional(
                          start: 4,
                          end: 4,
                          bottom: math.max(
                            12.0,
                            MediaQuery.paddingOf(context).bottom,
                          ),
                          child: Consumer(
                            builder: (context, ref, _) {
                              final overlay = ref.watch(
                                aiOverlayControllerProvider,
                              );
                              final isGenerating = ref.watch(
                                aiAssistantControllerProvider.select(
                                  (s) => s.value?.isGenerating ?? false,
                                ),
                              );
                              return AiSidebarEntryButton(
                                key: const ValueKey('ai_standalone_orb_button'),
                                expanded: canExpand && expanded,
                                isOpen: overlay.isOpen,
                                isGenerating: isGenerating,
                                onPressed: () =>
                                    _toggleAiOverlay(ref, overlay, current),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                if (!sidebarBlur) {
                  return ExcludeSemantics(
                    excluding: aiOverlayOpen,
                    child: chrome,
                  );
                }
                return ExcludeSemantics(
                  excluding: aiOverlayOpen,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: chrome,
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: ClipRect(
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: hasSidebar && isLtr,
                removeRight: hasSidebar && !isLtr,
                child: widget.child,
              ),
            ),
          ),
        ],
      ),
    );
    if (!hasSidebar) return layout;
    // 紧凑侧栏通过 OverlayPortal 展开；将状态点绘制在这层上方。
    return HomeworkBadge(
      visible: dueSoon,
      navigationAnchor: _sidebar,
      glyph: AppDestination.homework.glyph,
      child: Overlay.wrap(child: layout),
    );
  }
}

/// 常驻的目的地页面：窄屏直接挂在根导航上（二级页压到根栈），
/// 宽屏包一层自己的 Navigator。
class _DestinationPage extends ConsumerWidget {
  const _DestinationPage({super.key, required this.destination});

  final AppDestination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = ViewScope.isMobileOf(context);
    // GlobalObjectKey 放在这一层而非页面本身：返回键要从这里找到所在的导航栈。
    final scopedView = PageFocusScope(
      child: KeyedSubtree(
        key: GlobalObjectKey(destination),
        child: _viewOf(destination),
      ),
    );
    final isActive = ref.watch(
      currentDestinationProvider.select((current) => current == destination),
    );
    return PageActivityScope(
      isActive: isActive,
      // 离屏常驻的页面仍会推进动画，每一帧都要求重绘。
      child: TickerMode(
        enabled: isActive,
        child: ExcludeFocus(
          excluding: !isActive,
          child: KeyboardInsetHold(
            child: KeepScope(
              child: isMobile
                  ? scopedView
                  : Navigator(
                      key: ValueKey('${destination.name}_navigator'),
                      pages: [RootPage(child: scopedView)],
                      onDidRemovePage: (_) {},
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomePageView extends ConsumerStatefulWidget {
  const _HomePageView();

  @override
  ConsumerState<_HomePageView> createState() => _HomePageViewState();
}

class _HomePageViewState extends ConsumerState<_HomePageView> {
  late final PageController _pageController = PageController(
    initialPage: ref.read(currentDestinationProvider).index,
  );

  List<int>? _order;
  int _slide = 0;
  TabAnimation? _lockedAnimation;
  bool? _wasMobile;

  static TabAnimation _animationOf(AsyncValue<AppearanceSettings> value) =>
      value.value?.tabAnimation ?? TabAnimation.slide;

  @override
  void initState() {
    super.initState();
    ref.listenManual(currentDestinationProvider, (previous, next) {
      if (previous != next) {
        unawaited(_toPage(next.index));
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 窄转宽后不再有叠化过渡，半途的对齐要立刻收止。
    final isMobile = ViewScope.isMobileOf(context);
    if (_wasMobile == true && !isMobile) {
      _alignToDestination();
    }
    _wasMobile = isMobile;
  }

  void _alignToDestination() {
    _order = null;
    if (!_pageController.hasClients) {
      return;
    }
    final metrics = _pageController.position;
    if (!metrics.hasContentDimensions || metrics.viewportDimension == 0) {
      return;
    }
    final page = metrics.pixels / metrics.viewportDimension;
    final target = ref.read(currentDestinationProvider).index;
    if ((page - target).abs() > _restingDelta) {
      _pageController.jumpToPage(target);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _toPage(int index) async {
    if (!mounted) {
      return;
    }
    final slide = ++_slide;
    // 一次切换的过渡样式在动画结束前不变，避免中途改设置时画面跳档。
    _lockedAnimation = _animationOf(ref.read(appearancePreferenceProvider));
    try {
      final page = _pageController.hasClients
          ? _pageController.page?.round() ?? index
          : index;
      final current = _order?[page] ?? page;
      if (_order != null) {
        setState(() => _order = null);
        _pageController.jumpToPage(current);
      }
      if (!ViewScope.isMobileOf(context, listen: false)) {
        _pageController.jumpToPage(index);
        return;
      }
      // 减少动画时直接跳转；[PageController.animateToPage] 不接受零时长。
      final instant = context.disableAnimations;
      // 跨多页时先把目标页换到相邻位置，途经的页面不构建也不绘制（同 TabBarView）。
      if (!instant && (index - current).abs() > 1) {
        final adjacent = index > current ? index - 1 : index + 1;
        setState(() {
          _order = List.generate(AppDestination.values.length, (item) => item)
            ..[adjacent] = current
            ..[current] = adjacent;
        });
        _pageController.jumpToPage(adjacent);
      }
      final fade = _lockedAnimation == TabAnimation.fade;
      if (instant) {
        _pageController.jumpToPage(index);
      } else {
        await _pageController.animateToPage(
          index,
          duration: fade ? fadeTabDuration : kTabScrollDuration,
          curve: fade ? fadeTabCurve : Curves.easeOut,
        );
      }
      if (mounted && slide == _slide && _order != null) {
        setState(() => _order = null);
      }
    } finally {
      if (mounted && slide == _slide && _lockedAnimation != null) {
        setState(() => _lockedAnimation = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final animation = ref.watch(
      appearancePreferenceProvider.select(_animationOf),
    );
    final effective = _lockedAnimation ?? animation;
    return PageView.builder(
      controller: _pageController,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: AppDestination.values.length,
      findChildIndexCallback: (key) {
        if (key is! ValueKey<AppDestination>) {
          return null;
        }
        final index = key.value.index;
        return _order?.indexOf(index) ?? index;
      },
      itemBuilder: (context, index) {
        final destination = AppDestination.values[_order?[index] ?? index];
        return _FadeTabPage(
          key: ValueKey(destination),
          controller: _pageController,
          position: index,
          fade: effective == TabAnimation.fade,
          child: _DestinationPage(
            key: ValueKey(destination),
            destination: destination,
          ),
        );
      },
    );
  }
}

const _restingDelta = 0.001;

/// 抵消 PageView 的横移，让切换目的地变成原地淡入淡出；
/// 不在静止位置的页面从快照绘制，和移动中的路由一样。
class _FadeTabPage extends StatefulWidget {
  const _FadeTabPage({
    super.key,
    required this.controller,
    required this.position,
    required this.fade,
    required this.child,
  });

  final PageController controller;
  final int position;
  final bool fade;
  final Widget child;

  @override
  State<_FadeTabPage> createState() => _FadeTabPageState();
}

double _fadePageDelta(PageController controller, int position) {
  if (!controller.hasClients) {
    return 0;
  }
  final metrics = controller.position;
  if (!metrics.hasContentDimensions || metrics.viewportDimension == 0) {
    return 0;
  }
  final page = metrics.pixels / metrics.viewportDimension;
  return (position - page).clamp(-1.0, 1.0);
}

class _FadeTabPageState extends State<_FadeTabPage> {
  final _snapshot = SnapshotController();

  @override
  void initState() {
    super.initState();
    if (widget.fade) {
      widget.controller.addListener(_syncSnapshot);
    }
    _syncSnapshot();
  }

  @override
  void didUpdateWidget(_FadeTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasListening = oldWidget.fade;
    final shouldListen = widget.fade;
    if (wasListening &&
        (!shouldListen ||
            !identical(oldWidget.controller, widget.controller))) {
      oldWidget.controller.removeListener(_syncSnapshot);
    }
    if (shouldListen &&
        (!wasListening ||
            !identical(oldWidget.controller, widget.controller))) {
      widget.controller.addListener(_syncSnapshot);
    }
    _syncSnapshot();
  }

  @override
  void dispose() {
    if (widget.fade) {
      widget.controller.removeListener(_syncSnapshot);
    }
    _snapshot.dispose();
    super.dispose();
  }

  // 不用 controller.page：它按上一次布局的范围截断，
  // 在当前页之前插入的页面会在下次布局前超出这个范围。
  void _syncSnapshot() {
    final shouldSnapshot =
        widget.fade &&
        _fadePageDelta(widget.controller, widget.position).abs() >
            _restingDelta;
    if (_snapshot.allowSnapshotting != shouldSnapshot) {
      _snapshot.allowSnapshotting = shouldSnapshot;
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FadeTabMotion(
      controller: widget.controller,
      position: widget.position,
      fade: widget.fade,
      child: SnapshotWidget(
        controller: _snapshot,
        mode: SnapshotMode.permissive,
        autoresize: true,
        child: LiquidGlassHost(
          enabled: widget.fade && LiquidGlassScope.of(context),
          child: widget.child,
        ),
      ),
    );
  }
}

class _FadeTabMotion extends SingleChildRenderObjectWidget {
  const _FadeTabMotion({
    required this.controller,
    required this.position,
    required this.fade,
    super.child,
  });

  final PageController controller;
  final int position;
  final bool fade;

  @override
  _RenderFadeTabMotion createRenderObject(BuildContext context) =>
      _RenderFadeTabMotion(controller, position, fade);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFadeTabMotion renderObject,
  ) {
    renderObject
      ..controller = controller
      ..position = position
      ..fade = fade;
  }
}

class _RenderFadeTabMotion extends RenderProxyBox {
  _RenderFadeTabMotion(this._controller, this._position, this._fade);

  final _transformLayer = LayerHandle<TransformLayer>();
  final _opacityLayer = LayerHandle<OpacityLayer>();

  PageController _controller;
  set controller(PageController value) {
    if (identical(value, _controller)) return;
    if (attached && _fade) {
      _controller.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _controller = value;
    markNeedsPaint();
  }

  int _position;
  set position(int value) {
    if (value == _position) return;
    _position = value;
    markNeedsPaint();
  }

  bool _fade;
  set fade(bool value) {
    if (value == _fade) return;
    if (attached) {
      if (_fade) {
        _controller.removeListener(markNeedsPaint);
      } else {
        _controller.addListener(markNeedsPaint);
      }
    }
    _fade = value;
    markNeedsPaint();
  }

  double get _delta => _fade ? _fadePageDelta(_controller, _position) : 0.0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_fade) {
      _controller.addListener(markNeedsPaint);
    }
  }

  @override
  void detach() {
    if (_fade) {
      _controller.removeListener(markNeedsPaint);
    }
    super.detach();
  }

  @override
  void dispose() {
    _transformLayer.layer = null;
    _opacityLayer.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (!_fade || !hasSize) return;
    final delta = _delta;
    if (delta != 0) {
      transform.translateByDouble(-delta * size.width, 0, 0, 1);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final delta = _delta;
    // 几乎透明的离场页不再拦截点击。
    if (_fade && (1.0 - delta.abs()) < 0.5) {
      return false;
    }
    if (!_fade || delta == 0) {
      return super.hitTest(result, position: position);
    }
    return result.addWithPaintOffset(
      offset: Offset(-delta * size.width, 0),
      position: position,
      hitTest: (result, transformed) =>
          super.hitTest(result, position: transformed),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      return;
    }
    if (!_fade) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    final delta = _delta;
    final alpha = ui.Color.getAlphaFromOpacity(
      (1 - delta.abs()).clamp(0.0, 1.0),
    );
    if (alpha == 0) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      return;
    }
    if (delta == 0 && alpha == 255) {
      _transformLayer.layer = null;
      _opacityLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    void paintAlpha(PaintingContext context, Offset offset) {
      if (alpha == 255) {
        _opacityLayer.layer = null;
        super.paint(context, offset);
        return;
      }
      _opacityLayer.layer = context.pushOpacity(
        offset,
        alpha,
        super.paint,
        oldLayer: _opacityLayer.layer,
      );
    }

    if (delta == 0) {
      _transformLayer.layer = null;
      paintAlpha(context, offset);
      return;
    }
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.translationValues(-delta * size.width, 0, 0),
      paintAlpha,
      oldLayer: _transformLayer.layer,
    );
  }
}

/// 系统返回键：先弹出当前目的地自己的导航栈（宽屏），到底了再退出。
class _HomeBackScope extends ConsumerWidget {
  const _HomeBackScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopGuard(
      onPop: (context) async {
        final destination = ref.read(currentDestinationProvider);
        final pageContext =
            GlobalObjectKey(destination).currentContext ?? context;
        if (Navigator.canPop(pageContext)) {
          await Navigator.of(pageContext).maybePop();
        } else {
          await SystemNavigator.pop();
        }
        return false;
      },
      child: child,
    );
  }
}

AiEntrySource _entrySourceOf(AppDestination destination) =>
    switch (destination) {
      AppDestination.timetable => AiEntrySource.timetable,
      AppDestination.schedule => AiEntrySource.schedule,
      AppDestination.homework => AiEntrySource.homework,
      AppDestination.profile => AiEntrySource.profile,
    };

void _toggleAiOverlay(
  WidgetRef ref,
  AiOverlayState overlay,
  AppDestination destination,
) {
  final notifier = ref.read(aiOverlayControllerProvider.notifier);
  if (overlay.isOpen) {
    notifier.close();
  } else {
    notifier.openHalfScreen(source: _entrySourceOf(destination));
  }
}

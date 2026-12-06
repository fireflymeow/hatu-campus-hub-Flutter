// Derived from chen08209/FlClash (GPL-3.0): lib/ui/scaffold/scaffold.dart、lib/ui/scaffold/scaffold_actions.dart（已修改）

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:hatucampushub/ui/page/touch_target_scope.dart';
import 'package:prism_ui/prism_ui.dart';

part 'page_scaffold_search.dart';

const _maxBarButtons = 3;
const _maxGroupedActions = 2;

/// 普通页面与 sheet 的统一骨架：浮动的 app bar + 可选页头区 + 内容 + 可选标题栏液态展开搜索胶囊。
class PageScaffold extends StatefulWidget {
  const PageScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.titleWidget,
    this.titleMenuItems = const [],
    this.statusActions = const [],
    this.primaryAction,
    this.iconActions = const [],
    this.searchState,
    this.searchActions = const [],
    this.menuItems = const [],
    this.actions = const [],
    this.headerListenable,
    this.headerBuilder,
    this.foot,
    this.footInset = 0,
    this.backAction,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.floatingBar = true,
    this.showBar = true,
    this.isLoading = false,
    required this.body,
  }) : assert(!showBar || title != null || titleWidget != null);

  final String? title;
  final String? subtitle;
  final Widget? titleWidget;
  final List<PopupMenuItem> titleMenuItems;

  /// 排在操作按钮之前且不折叠的状态控件。
  final List<Widget> statusActions;
  final IconButtonData? primaryAction;
  final List<IconButtonData> iconActions;

  /// 标题栏右侧液态融合展开搜索胶囊配置。
  final AppBarSearchState? searchState;

  /// 搜索展开时保留在搜索框左侧的操作按钮。
  final List<IconButtonData> searchActions;
  final List<PopupMenuItem> menuItems;

  /// 不参与溢出折叠的自定义操作控件。
  final List<Widget> actions;
  final Listenable? headerListenable;
  final Widget? Function(BuildContext context)? headerBuilder;
  final Widget? foot;
  final double footInset;
  final VoidCallback? backAction;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;
  final bool floatingBar;
  final bool showBar;
  final bool isLoading;
  final Widget body;

  @override
  State<PageScaffold> createState() => _PageScaffoldState();
}

class _PageScaffoldState extends State<PageScaffold>
    with SingleTickerProviderStateMixin {
  late final _loading = ValueNotifier(widget.isLoading);
  late final _searchState = ValueNotifier<AppBarSearchState?>(
    widget.searchState,
  );
  late final _textController = TextEditingController(
    text: widget.searchState?.query ?? '',
  );
  late final _searchFocusNode = FocusNode()
    ..addListener(_handleSearchFocusChange);
  late final _searchMotion = _SearchMotion(this);
  late final _searchOverBar = _searchMotion.drive((f) => f.fieldOpacity);
  late final _titleUnderSearch = _searchMotion.drive((f) => f.titleOpacity);
  late final _actionsUnderSearch = _searchMotion.drive((f) => f.actionsOpacity);
  late final _leadingUnderSearch = _searchMotion.drive((f) => f.leadingOpacity);
  late final _leadUnderSearch = _searchMotion.drive((f) => f.leadOpacity);
  final _searchOrigin = ValueNotifier<_SearchOrigin?>(null);
  final _searchCovered = ValueNotifier(false);
  final _barKey = GlobalKey();
  final _searchButtonKey = GlobalKey();
  final _searchLeadKey = GlobalKey();
  final _searchLeadingKey = GlobalKey();
  final _searchFieldKey = GlobalKey();
  var _searchFillsBar = true;

  bool get _isSearch => _searchState.value?.isSearching == true;

  @override
  void initState() {
    super.initState();
    if (_isSearch) {
      _searchMotion.jumpTo(open: true);
      _searchCovered.value = true;
    }
    _searchMotion.addStatusListener((status) {
      if (!status.isAnimating) {
        _searchCovered.value = _isSearch;
      }
    });
    HardwareKeyboard.instance.addHandler(_handleSearchShortcut);
  }

  @override
  void didUpdateWidget(PageScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loading.value = widget.isLoading;
    if (oldWidget.searchState != widget.searchState) {
      final currentQuery = _searchState.value?.query;
      _searchState.value = widget.searchState?.withQuery(currentQuery);
      if (widget.searchState == null) {
        _searchMotion.jumpTo(open: false);
        _searchCovered.value = false;
      }
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleSearchShortcut);
    _loading.dispose();
    _searchState.dispose();
    _textController.dispose();
    _searchFocusNode.dispose();
    _searchMotion.dispose();
    _searchOrigin.dispose();
    _searchCovered.dispose();
    super.dispose();
  }

  Rect? _measureInBar(GlobalKey key) {
    final bar = _barKey.currentContext?.findRenderObject();
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || bar is! RenderBox || !box.hasSize) {
      return null;
    }
    return box.localToGlobal(Offset.zero, ancestor: bar) & box.size;
  }

  _SearchOrigin? _measureSearchOrigin() {
    final group = _measureInBar(_searchButtonKey);
    return group == null
        ? null
        : _SearchOrigin.of(
            group,
            lead: _measureInBar(_searchLeadKey),
            leading: _measureInBar(_searchLeadingKey),
          );
  }

  void _moveSearch({required bool open}) {
    _searchCovered.value = false;
    if (context.disableAnimations) {
      _searchMotion.jumpTo(open: open);
      _searchCovered.value = _isSearch;
      return;
    }
    final origin = _searchOrigin.value;
    _searchMotion.moveTo(
      open: open,
      returns: origin == null || !origin.lone
          ? _SearchReturn.group
          : !_searchFillsBar
          ? _SearchReturn.morph
          : origin.leading == null
          ? _SearchReturn.droplet
          : _SearchReturn.pinch,
    );
  }

  void _handleToSearch() {
    _searchOrigin.value = _measureSearchOrigin();
    _searchState.value = _searchState.value?.withQuery(_textController.text);
    _moveSearch(open: true);
    widget.searchState?.onSearchingChanged?.call(true);
  }

  void _handleSearchFocusChange() {
    if (_searchFocusNode.hasFocus ||
        _searchFillsBar ||
        _textController.text.isNotEmpty) {
      return;
    }
    _handleExitSearching();
  }

  void _handleExitSearching() {
    if (!_isSearch) return;
    final field = _measureInBar(_searchFieldKey);
    _searchOrigin.value = _searchOrigin.value?.withField(field);
    _textController.clear();
    _searchState.value?.onSearch('');
    _searchFocusNode.unfocus();
    _searchState.value = _searchState.value?.withQuery(null);
    _moveSearch(open: false);
    widget.searchState?.onSearchingChanged?.call(false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchOrigin.value =
            _measureSearchOrigin()?.withField(field) ?? _searchOrigin.value;
      }
    });
  }

  bool get _isFrontmost {
    if (!mounted ||
        context.getInheritedWidgetOfExactType<PageActivityScope>()?.isActive ==
            false) {
      return false;
    }
    BuildContext? current = context;
    while (current != null && current.mounted) {
      final route = ModalRoute.of(current);
      if (route == null) return true;
      if (!route.isCurrent) return false;
      current = route.navigator?.context;
    }
    return true;
  }

  bool _handleSearchShortcut(KeyEvent event) {
    if (event is! KeyDownEvent ||
        _searchState.value == null ||
        !controlSingleActivator(LogicalKeyboardKey.keyF)
            .accepts(event, HardwareKeyboard.instance) ||
        !_isFrontmost) {
      return false;
    }
    if (_isSearch) {
      _searchFocusNode.requestFocus();
      _textController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _textController.text.length,
      );
    } else {
      _handleToSearch();
    }
    return true;
  }

  VoidCallback get _closeSheet =>
      SheetProvider.of(context)?.onClose ?? () => context.safeNestedPop();

  Widget _buildPopButton(
    BuildContext context, {
    required bool useCloseIcon,
    required VoidCallback onPressed,
  }) {
    final localizations = UiLocalizations.of(context);
    return AppBarActionButton(
      data: useCloseIcon
          ? IconButtonData(
              glyph: Glyphs.close,
              tooltip: localizations.close,
              onPressed: onPressed,
            )
          : IconButtonData(
              glyph: Glyphs.backFor(Theme.of(context).platform),
              tooltip: localizations.back,
              onPressed: onPressed,
            ),
    );
  }

  Widget? _buildLeading(BuildContext context, ScaffoldSurface surface) {
    final button = _buildLeadingButton(context, surface);
    if (button == null) {
      return null;
    }
    return Center(
      child: BarItemPresence(child: ElasticPress(child: button)),
    );
  }

  Widget? _buildLeadingButton(BuildContext context, ScaffoldSurface surface) {
    if (surface.isModal) {
      final provider = surface.provider!;
      final useCloseIcon =
          provider.nestedNavigatorPop == null ||
          ModalRoute.of(context)?.impliesAppBarDismissal == false;
      return _buildPopButton(
        context,
        useCloseIcon: useCloseIcon,
        onPressed: useCloseIcon
            ? _closeSheet
            : widget.backAction ?? () => Navigator.of(context).pop(),
      );
    }
    final backAction = widget.backAction;
    if (backAction != null) {
      return _buildPopButton(
        context,
        useCloseIcon: false,
        onPressed: () {
          if (mounted) {
            backAction();
          }
        },
      );
    }
    final route = ModalRoute.of(context);
    if (route?.impliesAppBarDismissal != true) {
      return null;
    }
    return _buildPopButton(
      context,
      useCloseIcon: route is PageRoute && route.fullscreenDialog,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  Widget _buildTitle(BuildContext context, {required bool compact}) {
    if (widget.titleWidget case final titleWidget?) {
      return BarItemPresence.title(child: titleWidget);
    }
    final titleText = widget.title!;
    final titleNode = widget.titleMenuItems.isEmpty
        ? Text(titleText)
        : PopupAnchor(
            placement: PopupPlacement.overAnchorStart,
            bare: true,
            targetBuilder: (open) => _TitleMenuButton(
              title: titleText,
              compact: compact,
              onPressed: open,
            ),
            popupBuilder: (_) => PopupMenu(items: widget.titleMenuItems),
          );
    final subtitle = widget.subtitle?.trim();
    if (subtitle == null || subtitle.isEmpty || compact) {
      return BarItemPresence.title(child: titleNode);
    }
    return BarItemPresence.title(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleNode,
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _wrapAction(Widget action) {
    if (action is ElasticPress || action is TonalButtonGroup) {
      return action;
    }
    return ElasticPress(child: action);
  }

  List<Widget> _buildActions(BuildContext context, {required bool hasSearch}) {
    final lead = hasSearch
        ? IconButtonData(
            glyph: Glyphs.search,
            tooltip: UiLocalizations.of(context).search,
            onPressed: _handleToSearch,
          )
        : null;
    final fold = _foldBarActions(
      hasLead: lead != null,
      primary: widget.primaryAction,
      icons: widget.iconActions,
      widgetCount: widget.statusActions.length + widget.actions.length,
      menuItems: widget.menuItems,
    );
    final shown = [?lead, ...fold.shown];
    final grouped = shown.length > 1 ? shown.take(_maxGroupedActions) : null;
    final primaryActions = <Widget>[
      if (grouped != null)
        TonalButtonGroup(
          children: [
            for (final data in grouped)
              identical(data, lead)
                  ? _SearchLead(
                      key: _searchLeadKey,
                      motion: _searchMotion,
                      child: AppBarActionButton(data: data),
                    )
                  : AppBarActionButton(data: data),
          ],
        ),
      for (final data in shown.skip(grouped?.length ?? 0))
        _barButton(
          data,
          icon: identical(data, lead)
              ? _SearchGlyph(
                  motion: _searchMotion,
                  child: GlyphIcon(data.glyph),
                )
              : null,
        ),
      for (final action in widget.actions) _wrapAction(action),
      if (fold.overflow.isNotEmpty)
        ElasticPress(child: _OverflowMenuButton(items: fold.overflow)),
    ];
    if (lead != null && primaryActions.isNotEmpty) {
      primaryActions.first = KeyedSubtree(
        key: _searchButtonKey,
        child: _SearchSwell(
          motion: _searchMotion,
          width: (grouped?.length ?? 1) * TonalButtonSize.bar.button,
          slotWidth: grouped == null ? 0 : TonalButtonSize.bar.button,
          droplet: grouped == null ? _searchOrigin : null,
          liftOf: (frame) => frame.glassLift + frame.groupSwell,
          child: primaryActions.first,
        ),
      );
    }
    final items = <Widget>[
      for (final action in widget.statusActions) _wrapAction(action),
      ...primaryActions,
    ];
    if (items.isEmpty) {
      return const [];
    }
    return genActions(items, edge: AppBarActionEdge.container);
  }

  Widget _buildBarSearch({required bool fills}) {
    final fold = _foldBarActions(hasLead: fills, icons: widget.searchActions);
    final colorScheme = context.colorScheme;
    final actions = <Widget>[
      for (final data in fold.shown) _barButton(data),
      if (fold.overflow.isNotEmpty)
        ElasticPress(child: _OverflowMenuButton(items: fold.overflow)),
    ];
    final buttonCount = fold.shown.length + (fold.overflow.isEmpty ? 0 : 1);
    return _BarSearch(
      motion: _searchMotion,
      opacity: _searchOverBar,
      origin: _searchOrigin,
      fieldKey: _searchFieldKey,
      searching: _isSearch,
      actions: actions,
      actionsWidth:
          buttonCount * TonalButtonSize.bar.button +
          math.max(0, actions.length - 1) * barButtonGap,
      cancel: fills
          ? _barButton(
              IconButtonData(
                glyph: Glyphs.close,
                tooltip: UiLocalizations.of(context).cancel,
                onPressed: _handleExitSearching,
              ),
            )
          : null,
      glass: LiquidGlassScope.of(context)
          ? LiquidGlassStyle.regular(colorScheme)
          : null,
      color: context.raisedSurfaceLevel.colorOf(colorScheme),
      field: ButtonTheme(
        data: ButtonTheme.of(context),
        child: SearchField(
          autofocus: true,
          controller: _textController,
          focusNode: _searchFocusNode,
          hintText: _searchState.value?.hintText,
          onChanged: (value) => _searchState.value?.onSearch(value),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildBar(BuildContext context, ScaffoldSurface surface) {
    final isCompact = surface.isCompact;
    return ScaffoldBar(
      isCompact: isCompact,
      backgroundColor: widget.backgroundColor,
      floating: widget.floatingBar,
      loading: _loading,
      listenable: Listenable.merge([_searchState, _searchCovered]),
      builder: (context) {
        final isMobileView = ViewScope.isMobileOf(context);
        final searchState = _searchState.value;
        final barSearch = searchState != null;
        final covered = barSearch && _searchCovered.value;
        final hidesBar = covered && _searchFillsBar;
        final leading = _buildLeading(context, surface);
        final pushed = !surface.isModal && leading != null && isMobileView;
        final compactTitle = isCompact || pushed;
        final title = _buildTitle(context, compact: compactTitle);
        final actions = covered
            ? const <Widget>[]
            : _buildActions(context, hasSearch: barSearch);

        Widget underSearch(Widget child, Animation<double> opacity) => barSearch
            ? _UnderBarSearch(
                opacity: opacity,
                searching: _isSearch,
                child: child,
              )
            : child;

        Widget? underField(Widget? child, Animation<double> opacity) =>
            child == null || !_searchFillsBar
            ? child
            : underSearch(child, opacity);

        final searchLeading = barSearch && _searchFillsBar && leading != null
            ? KeyedSubtree(
                key: _searchLeadingKey,
                child: _SearchSwell(
                  motion: _searchMotion,
                  width: TonalButtonSize.bar.button,
                  liftOf: (frame) => frame.glassLift,
                  child: leading,
                ),
              )
            : leading;

        final appBar = AppBar(
          clipBehavior: Clip.none,
          toolbarHeight: isCompact ? sheetToolbarHeight : null,
          centerTitle: isCompact,
          titleTextStyle: compactTitle
              ? AppTextStyle.headline.of(context)
              : AppTextStyle.pageTitle.of(context),
          leading: hidesBar
              ? null
              : underField(searchLeading, _leadingUnderSearch),
          titleSpacing: leading == null ? null : 0,
          title: hidesBar
              ? null
              : underField(
                  leading == null || isCompact
                      ? title
                      : Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: appBarActionInset(
                              context,
                              isCompactBar(context, isMobileView),
                            ),
                          ),
                          child: title,
                        ),
                  _titleUnderSearch,
                ),
          actions: [
            for (final action in actions)
              action is SizedBox || action is ActionEdgeGap
                  ? action
                  : BarItemPresence(
                      child: underSearch(
                        action,
                        action.key == _searchButtonKey
                            ? _leadUnderSearch
                            : _actionsUnderSearch,
                      ),
                    ),
          ],
        );

        return TonalButtonTheme(
          glass: LiquidGlassScope.of(context),
          child: Stack(
            key: _barKey,
            fit: StackFit.passthrough,
            children: [
              appBar,
              if (barSearch)
                Positioned.fill(child: _buildBarSearch(fills: _searchFillsBar)),
              if (_isSearch)
                BackLayerScope(
                  onBack: _handleExitSearching,
                  child: const SizedBox.shrink(),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showBar) return widget.body;
    final surface = ScaffoldSurface.of(context);
    _searchFillsBar = isCompactBar(context, ViewScope.isMobileOf(context));
    return TouchTargetScope(
      child: PrismScaffold(
        bar: _buildBar(context, surface),
        headerListenable: widget.headerListenable,
        headerBuilder: widget.headerBuilder,
        foot: widget.foot,
        footInset: widget.footInset,
        backgroundColor: widget.backgroundColor,
        resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
        body: widget.body,
      ),
    );
  }
}

Widget _barButton(IconButtonData data, {Widget? icon}) => ElasticPress(
  enabled: !data.isLoading && data.onPressed != null,
  child: AppBarActionButton(data: data, icon: icon),
);

/// 计算折叠顶栏右侧动作区的按钮槽位与分组数量，与 [_foldBarActions] / [_maxGroupedActions] 共享逻辑。
({int buttonCount, int groupCount}) countCollapsingBarActionSlots({
  bool hasSearch = false,
  IconButtonData? primaryAction,
  List<IconButtonData> iconActions = const [],
  int widgetCount = 0,
  List<PopupMenuItem> menuItems = const [],
}) {
  final fold = _foldBarActions(
    hasLead: hasSearch,
    primary: primaryAction,
    icons: iconActions,
    widgetCount: widgetCount,
    menuItems: menuItems,
  );
  final totalShownIcons = (hasSearch ? 1 : 0) + fold.shown.length;
  final groupCount = totalShownIcons > 1 ? 1 : 0;
  final buttonCount =
      totalShownIcons + widgetCount + (fold.overflow.isEmpty ? 0 : 1);
  return (buttonCount: buttonCount, groupCount: groupCount);
}

({List<IconButtonData> shown, List<PopupMenuItem> overflow}) _foldBarActions({
  bool hasLead = false,
  IconButtonData? primary,
  List<IconButtonData> icons = const [],
  int widgetCount = 0,
  List<PopupMenuItem> menuItems = const [],
}) {
  final foldable = [?primary, ...icons];
  final leadSlots = hasLead ? 1 : 0;
  if (leadSlots + widgetCount + foldable.length + (menuItems.isEmpty ? 0 : 1) <=
      _maxBarButtons) {
    return (shown: foldable, overflow: menuItems);
  }
  final slots = math.max(0, _maxBarButtons - 1 - widgetCount - leadSlots);
  final kept = foldable.take(slots).toList();
  bool isKept(IconButtonData data) => kept.any((item) => identical(item, data));
  return (
    shown: kept,
    overflow: [
      for (final data in foldable)
        if (!isKept(data))
          PopupMenuItem(
            glyph: data.glyph,
            label: data.tooltip ?? '',
            checked: data.isSelected,
            onPressed: data.isLoading ? null : data.onPressed,
          ),
      ...menuItems,
    ],
  );
}

class _OverflowMenuButton extends StatelessWidget {
  const _OverflowMenuButton({required this.items});

  final List<PopupMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return PopupAnchor(
      targetBuilder: (open) => IconButton(
        tooltip: UiLocalizations.of(context).more,
        onPressed: open,
        icon: const BarItemGlyph(child: GlyphIcon(Glyphs.more)),
      ),
      popupBuilder: (_) => PopupMenu(items: items),
    );
  }
}

class _TitleMenuButton extends StatelessWidget {
  const _TitleMenuButton({
    required this.title,
    required this.compact,
    required this.onPressed,
  });

  final String title;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return PressRegion(
      onTap: onPressed,
      shape: AppShape.sm,
      overlay: PressRegion.focusOverlay,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: compact ? 2 : 4,
        children: [
          Flexible(child: Text(title)),
          GlyphIcon(
            Glyphs.chevronDown,
            size: compact ? 16 : 20,
            color: context.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

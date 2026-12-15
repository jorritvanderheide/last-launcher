import 'dart:math';

import 'package:flutter/material.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/app_drawer/drawer_results.dart';
import 'package:last_launcher/features/app_drawer/list_placement.dart';
import 'package:last_launcher/features/app_drawer/prefix_names.dart';
import 'package:last_launcher/features/app_drawer/prefixes.dart';
import 'package:last_launcher/features/app_drawer/ranking.dart';
import 'package:last_launcher/shared/search_focus_controller.dart';
import 'package:last_launcher/shared/widgets/app_label.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:last_launcher/shared/widgets/fade_overflow.dart';
import 'package:last_launcher/shared/widgets/action_row.dart';
import 'package:last_launcher/shared/widgets/rename_dialog.dart';
import 'package:last_launcher/shared/widgets/search_field.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/fold_for_search.dart';
import 'package:last_launcher/shared/data/hints.dart';
import 'package:last_launcher/shared/data/models.dart';

/// Opacity of rows the user can't quick-launch: hidden apps, pinned apps when
/// they're kept out of the drawer, and apps without a hint.
const _dimmedOpacity = 0.6;

/// Opacity of the work-profile dot relative to the row's own opacity.
const _workDotOpacity = 0.6;

/// Alpha of the "no results" / empty-state text.
const _emptyTextAlpha = 130;

class AppDrawerSheet extends StatefulWidget {
  const AppDrawerSheet({
    required this.appListState,
    required this.homeState,
    required this.settingsState,
    required this.isOpen,
    required this.onLaunch,
    required this.onOpenAppInfo,
    required this.onRemoveShortcut,
    required this.onRunAction,
    required this.onCloseDrawer,
    required this.isAtTop,
    super.key,
  });

  final AppListState appListState;
  final HomeState homeState;
  final SettingsState settingsState;
  final bool isOpen;
  final void Function(String packageName, {bool isWorkApp, String? shortcutId})
  onLaunch;
  final void Function(String packageName) onOpenAppInfo;
  final void Function(AppInfo shortcut) onRemoveShortcut;

  /// Runs a prefix action (a link, an app's own search) on its argument.
  final void Function(PrefixMatch action) onRunAction;
  final VoidCallback onCloseDrawer;
  final ValueNotifier<bool> isAtTop;

  @override
  State<AppDrawerSheet> createState() => _AppDrawerSheetState();
}

class _AppDrawerSheetState extends State<AppDrawerSheet>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController();
  final _textController = TextEditingController();
  late final _focus = SearchFocusController(autoKeyboard: () => _autoKeyboard);

  String? _activeAppKey;
  String? _prevMatchKey;
  SubstringHint? _stableHint;

  /// Results for the query in [_cachedResults]: thrown away whenever any of
  /// the states feeding them notifies. See [_results].
  DrawerResults? _cachedResults;

  late final Listenable _mergedState = Listenable.merge([
    widget.appListState,
    widget.settingsState,
    widget.homeState,
  ]);

  /// What the list rebuilds on: those states, and the query being typed.
  late final Listenable _shown = Listenable.merge([
    _mergedState,
    _textController,
  ]);

  bool get _searchOnly => widget.settingsState.searchOnly.value;
  bool get _autoKeyboard => widget.settingsState.autoKeyboardActive;
  bool get _autoLaunch => widget.settingsState.autoLaunchActive;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _mergedState.addListener(_invalidateResults);
    _focus.node.addListener(_onFocusChange);
    WidgetsBinding.instance.addObserver(this);
    if (widget.isOpen) _handleOpened();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _focus.appResumed();
  }

  @override
  void didUpdateWidget(AppDrawerSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) {
      _handleOpened();
    } else if (!widget.isOpen && oldWidget.isOpen) {
      _focus.panelClosed();
      _textController.clear();
      _activeAppKey = null;
      _prevMatchKey = null;
      _stableHint = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mergedState.removeListener(_invalidateResults);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _textController.dispose();
    _focus.node.removeListener(_onFocusChange);
    _focus.dispose();
    super.dispose();
  }

  /// Whether a swipe sent the keyboard away from a list that held still, so
  /// it stays at its top rather than dropping down with the field. Until
  /// the keyboard is back.
  bool _heldStill = false;

  /// How much taller the list gets once the keyboard is down: only with the
  /// field at the bottom, which then drops onto the navigation bar.
  double _keyboardRoom() {
    if (!widget.settingsState.searchAtBottom.value) return 0;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return max(0, keyboard - MediaQuery.paddingOf(context).bottom);
  }

  /// Room kept at the end of the list for a keyboard that scrolling sent
  /// away; see [_onFocusChange].
  double _keyboardGap = 0;

  /// The height of one row as it's drawn: the label's line, at the text
  /// size and the system's font scale, and its padding.
  double _rowHeight(BuildContext context) {
    final lineHeight = Theme.of(context).textTheme.titleLarge?.height ?? 1.2;
    final fontSize = MediaQuery.textScalerOf(
      context,
    ).scale(AppLabel.fontSizeOf(context));
    return fontSize * lineHeight + 2 * AppLabel.verticalPadding;
  }

  /// With the field at the bottom, the list gets taller as the keyboard
  /// goes, so a list that's only a little too long would fit, and jump back
  /// to its top. So when scrolling sends the keyboard away, the room it took
  /// stays at the end of the list, and nothing moves. It only goes once the
  /// list is back at its top, where taking it away moves nothing.
  void _onFocusChange() {
    if (!mounted || _focus.node.hasFocus) return;
    final scrolled =
        _scrollController.hasClients && _scrollController.offset > 0;
    final gap = scrolled ? max(_keyboardGap, _keyboardRoom()) : _keyboardGap;
    if (gap != _keyboardGap) setState(() => _keyboardGap = gap);
  }

  void _handleOpened() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    widget.isAtTop.value = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAtTop());
    _focus.panelOpened();
  }

  // ------------------------------------------------------------------
  // Results
  // ------------------------------------------------------------------

  /// The one list everything reads: what's drawn, what auto-launch fires on
  /// and what submitting launches. Searched once per query, and again after
  /// a change to the app list, the settings or the pinned apps.
  DrawerResults get _results {
    final query = _textController.text;
    if (_cachedResults case final cached? when cached.query == query) {
      return cached;
    }
    return _cachedResults = drawerResults(
      query,
      apps: widget.appListState,
      settings: widget.settingsState,
      home: widget.homeState,
    );
  }

  void _invalidateResults() => _cachedResults = null;

  // ------------------------------------------------------------------
  // Input
  // ------------------------------------------------------------------

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_activeAppKey != null) setState(() => _activeAppKey = null);
    _syncAtTop();
    final position = _scrollController.position;
    if (position.pixels <= 0 && _keyboardGap > 0) {
      setState(() => _keyboardGap = 0);
    }
    _focus.scrolled(position.pixels, maxExtent: position.maxScrollExtent);
  }

  /// Tells the shell whether a pull down may close the drawer: only from the
  /// top of the list, so scrolling it doesn't.
  void _syncAtTop() {
    if (!mounted) return;
    final position = _scrollController.hasClients
        ? _scrollController.position
        : null;
    widget.isAtTop.value = position == null || position.pixels <= 0;
  }

  void _onSearchChanged(String query) {
    // A list that shrinks to fit snaps back to its start during layout,
    // which tells no scroll listener; without this the drawer, still marked
    // as scrolled, couldn't be swiped closed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAtTop());
    // Hold off while the query may still become a prefix ("g" on the way to
    // "g "), or its first letter would launch an app.
    final waiting = widget.appListState.mayBecomePrefix(query);
    final only = _autoLaunch && !waiting ? _results.onlyMatch : null;
    if (only == null) {
      _prevMatchKey = null;
      _stableHint = null;
      return;
    }
    // With extraChar on, the single match has to survive one more keystroke
    // before it launches, so a match that appears mid-word can't run away.
    if (!widget.settingsState.extraCharActive || _prevMatchKey == only.key) {
      widget.onLaunch(
        only.packageName,
        isWorkApp: only.isWorkApp,
        shortcutId: only.shortcutId,
      );
      return;
    }
    _prevMatchKey = only.key;
    _stableHint = _queryMatchHint(only, _results);
  }

  void _onSubmit() {
    final results = _results;
    if (!results.isSearching) return;
    if (results.action case final action?) {
      _runAction(action);
      return;
    }
    final best = results.best;
    if (best == null) {
      widget.onCloseDrawer();
      return;
    }
    widget.onLaunch(
      best.packageName,
      isWorkApp: best.isWorkApp,
      shortcutId: best.shortcutId,
    );
  }

  /// Actions only ever run when asked for, by a tap or Enter, and only once
  /// there's something to act on.
  void _runAction(PrefixMatch action) {
    if (action.argument.trim().isEmpty) return;
    widget.onRunAction(action);
  }

  // ------------------------------------------------------------------
  // Hints
  // ------------------------------------------------------------------

  SubstringHint? _queryMatchHint(AppInfo app, DrawerResults results) {
    final searchTerm = results.searchTerm;
    if (searchTerm.isEmpty) return null;
    final foldedTerm = foldForSearch(searchTerm);
    final label = results.labelOf(app);
    final foldedLabel = foldForSearch(label);
    final start =
        (!foldedLabel.startsWith(foldedTerm) &&
            foldedLabel.contains(foldedTerm))
        ? foldedLabel.indexOf(foldedTerm)
        : 0;
    return SubstringHint(start: start, length: foldedTerm.length);
  }

  /// The hint to underline on [app]'s row. With extraChar on it covers one
  /// character more than was matched, showing which key launches the app.
  SubstringHint? _displayHint({
    required AppInfo app,
    required String searchLabel,
    required SubstringHint? hint,
  }) {
    if (!widget.settingsState.extraCharActive) return hint;
    if (_stableHint != null && _prevMatchKey == app.key) {
      return _stableHint!.extendedBy(1, searchLabel.length);
    }
    return hint?.extendedBy(1, searchLabel.length);
  }

  // ------------------------------------------------------------------
  // Rows
  // ------------------------------------------------------------------

  Widget _withWorkDot(Widget child, AppInfo app, double opacity) {
    final onRight = AppearanceScope.of(context).markersOnRight;
    if (!app.isWorkApp || !widget.settingsState.workAppDotActive) return child;
    final dotColor = Theme.of(
      context,
    ).textTheme.titleLarge?.color?.withAlpha((_workDotOpacity * 255).round());
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: onRight ? null : -5,
          right: onRight ? -5 : null,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity,
              child: Icon(Icons.circle, size: 10, color: dotColor),
            ),
          ),
        ),
      ],
    );
  }

  List<ActionItem> _appActions(BuildContext context, AppInfo app) {
    final l10n = AppLocalizations.of(context)!;
    final isPinned = widget.homeState.isPinned(app.key);
    final isHidden = widget.appListState.isHidden(app.key);
    return [
      ActionItem(
        icon: Icons.edit,
        label: l10n.actionRename,
        onTap: () async {
          final newLabel = await showRenameDialog(
            context: context,
            currentLabel: widget.appListState.displayLabel(app),
            originalLabel: app.label,
          );
          if (newLabel != null) {
            widget.appListState.setCustomLabel(app.key, newLabel);
          }
        },
      ),
      if (!isPinned && !widget.settingsState.locked.value)
        ActionItem(
          icon: Icons.add_circle_outline,
          label: widget.homeState.isFull ? l10n.actionPinFull : l10n.actionPin,
          onTap: widget.homeState.isFull
              ? () {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(l10n.homeScreenFull)));
                }
              : () {
                  widget.homeState.addApp(
                    PinnedApp(
                      packageName: app.packageName,
                      label: app.label,
                      isWorkApp: app.isWorkApp,
                      shortcutId: app.shortcutId,
                    ),
                  );
                  widget.onCloseDrawer();
                },
        ),
      if (!isHidden)
        ActionItem(
          icon: Icons.visibility_off,
          label: l10n.actionHide,
          onTap: () => widget.appListState.hideApp(app.key),
        ),
      if (app.isShortcut)
        ActionItem(
          icon: Icons.delete_outline,
          label: l10n.actionRemove,
          onTap: () => widget.onRemoveShortcut(app),
        ),
      ActionItem(
        icon: Icons.info_outline,
        label: l10n.actionAppInfo,
        onTap: () => widget.onOpenAppInfo(app.packageName),
      ),
    ];
  }

  Widget _buildRow(BuildContext context, AppInfo app, DrawerResults results) {
    final dimmed =
        widget.appListState.isHidden(app.key) ||
        (widget.settingsState.hidePinnedFromDrawer.value &&
            widget.homeState.isPinned(app.key));
    final showHint = widget.settingsState.quickLaunchHintsActive;
    final searchLabel = results.labelOf(app);
    final hint = showHint ? results.hints[app.key] : null;
    final opacity = showHint && (dimmed || hint == null) ? _dimmedOpacity : 1.0;

    if (_activeAppKey == app.key) {
      return _withWorkDot(
        ActionRow(
          key: ValueKey(app.key),
          label: searchLabel,
          actions: _appActions(context, app),
          onClose: () => setState(() => _activeAppKey = null),
          opacity: opacity,
        ),
        app,
        opacity,
      );
    }
    return _withWorkDot(
      AppLabel(
        key: ValueKey(app.key),
        label: searchLabel,
        hint: _displayHint(app: app, searchLabel: searchLabel, hint: hint),
        hintAlphaOnly: !RegExp(r'[^a-zA-Z]').hasMatch(results.query),
        onTap: () => widget.onLaunch(
          app.packageName,
          isWorkApp: app.isWorkApp,
          shortcutId: app.shortcutId,
        ),
        onLongPress: () => setState(
          () => _activeAppKey = _activeAppKey == app.key ? null : app.key,
        ),
        opacity: opacity,
      ),
      app,
      opacity,
    );
  }

  /// The one row an action prefix shows: "DuckDuckGo: cats". Dimmed until
  /// something follows the prefix.
  Widget _buildActionRow(BuildContext context, PrefixMatch action) {
    final name = prefixName(context, action.prefix, widget.appListState);
    final argument = action.argument.trim();
    return AppLabel(
      key: const ValueKey('prefix-action'),
      label: argument.isEmpty ? '$name: …' : '$name: $argument',
      opacity: argument.isEmpty ? _dimmedOpacity : 1.0,
      onTap: argument.isEmpty ? null : () => _runAction(action),
    );
  }

  /// Where the first row would be: under the field, or above it, clear of
  /// the fade.
  Widget _buildEmptyState(BuildContext context, {required bool atBottom}) {
    if (!widget.settingsState.showHints.value) return const SizedBox.shrink();
    final appearance = AppearanceScope.of(context);
    final text = Padding(
      padding: atBottom
          ? const EdgeInsets.only(
              left: 20,
              right: 20,
              bottom: FadeOverflow.defaultSize + AppLabel.verticalPadding,
            )
          : const EdgeInsets.only(
              left: 20,
              right: 20,
              top: 8 + AppLabel.verticalPadding,
            ),
      child: Text(
        AppLocalizations.of(context)!.noResults,
        textAlign: appearance.labelAlign,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: AppLabel.fontSizeOf(context),
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withAlpha(_emptyTextAlpha),
        ),
      ),
    );
    // Lined up with the rows, which in the drawer are always on the left.
    return Align(
      alignment: Alignment(appearance.labelAlignX, atBottom ? 1 : -1),
      child: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = AppSearchField(
      controller: _textController,
      focusNode: _focus.node,
      onChanged: _onSearchChanged,
      onSubmit: _onSubmit,
    );
    return ClipRRect(
      borderRadius: BorderRadius.zero,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        child: widget.settingsState.searchAtBottom.value
            ? _bottomLayout(context, field)
            : _topLayout(field),
      ),
    );
  }

  Widget _topLayout(Widget field) => CustomScrollView(
    physics: const NeverScrollableScrollPhysics(),
    slivers: [
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
      SliverToBoxAdapter(child: field),
      const SliverToBoxAdapter(child: SizedBox(height: 32)),
      SliverFillRemaining(
        child: _searchOnly
            ? _buildSearchOnly(atBottom: false)
            : _buildList(atBottom: false),
      ),
    ],
  );

  /// The field rides on the keyboard, or on the navigation bar while it's
  /// down. A sheet being dragged open shows its bottom and is cut off at the
  /// top, rather than squeezed.
  Widget _bottomLayout(BuildContext context, Widget field) {
    final below = max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.paddingOf(context).bottom,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Room for the field and a row or two, however short the sheet.
        final height = max(constraints.maxHeight, below + _minBottomLayout);
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: height,
            maxHeight: height,
            child: Column(
              children: [
                Expanded(
                  child: _searchOnly
                      ? _buildSearchOnly(atBottom: true)
                      : _buildList(atBottom: true),
                ),
                const SizedBox(height: 8),
                // A pull that starts on the field closes the drawer, even
                // with the list scrolled. This hears the touch before the
                // shell does.
                Listener(
                  onPointerDown: (_) => widget.isAtTop.value = true,
                  onPointerUp: (_) => _syncAtTop(),
                  onPointerCancel: (_) => _syncAtTop(),
                  child: field,
                ),
                SizedBox(height: 8 + below),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The least the bottom layout lays out, above the keyboard, so a sheet
  /// that's barely open doesn't squeeze it.
  static const _minBottomLayout = 200.0;

  /// Search-only mode shows no list, but an action is only run by tapping
  /// it, so its row still appears, next to the field.
  Widget _buildSearchOnly({required bool atBottom}) {
    final action = ListenableBuilder(
      listenable: _shown,
      builder: (context, _) => switch (_results.action) {
        final action? => _buildActionRow(context, action),
        null => const SizedBox.shrink(),
      },
    );
    final swipeArea = Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragEnd: (details) {
          if (details.velocity.pixelsPerSecond.dy > 100) {
            widget.onCloseDrawer();
          }
        },
      ),
    );
    return Column(
      children: atBottom ? [swipeArea, action] : [action, swipeArea],
    );
  }

  /// The results, A at the top, so a pull down at the top closes the drawer
  /// wherever the field is. With the field at the bottom, a list short
  /// enough to fit, as while typing, sits right above it, so the best match
  /// is near the thumb; a longer one fills the space from the top.
  Widget _buildList({required bool atBottom}) {
    final padding = atBottom
        // Clear of the fade next to the field.
        ? EdgeInsets.only(
            top: 8,
            bottom: FadeOverflow.defaultSize + _keyboardGap,
          )
        : const EdgeInsets.only(top: 8, bottom: 32);
    Widget nextToField(Widget child) => atBottom
        ? Align(alignment: Alignment.bottomCenter, child: child)
        : child;
    // The list changes size without scrolling, as the keyboard comes up or
    // a search narrows it, and whether a pull down may close the drawer
    // changes with it.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _syncAtTop();
        return false;
      },
      child: NotificationListener<OverscrollNotification>(
        onNotification: (notification) {
          _focus.overscrolled(notification.overscroll);
          return false;
        },
        child: FadeOverflow(
          child: LayoutBuilder(
            builder: (context, constraints) => ListenableBuilder(
              listenable: _shown,
              builder: (context, _) {
                final results = _results;
                if (results.action case final action?) {
                  return nextToField(
                    ListView(
                      controller: _scrollController,
                      shrinkWrap: atBottom,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: padding,
                      children: [_buildActionRow(context, action)],
                    ),
                  );
                }
                if (results.isEmpty && results.isSearching) {
                  return _buildEmptyState(context, atBottom: atBottom);
                }
                final listHeight =
                    results.apps.length * _rowHeight(context) +
                    padding.vertical;
                // Only read by the next build, so it needs no setState.
                _heldStill = stillHeld(
                  heldStill: _heldStill,
                  focused: _focus.node.hasFocus,
                  listHeight: listHeight,
                  space: constraints.maxHeight,
                );
                final placement = placeList(
                  atBottom: atBottom,
                  listHeight: listHeight,
                  space: constraints.maxHeight,
                  keyboardRoom: _keyboardRoom(),
                  heldStill: _heldStill,
                );
                final nearField = placement == ListPlacement.nearField;
                final holdStill = placement == ListPlacement.holdStill;
                final list = ListView.builder(
                  controller: _scrollController,
                  // Only ever for a list that fits, so it lays out few rows.
                  shrinkWrap: nearField,
                  physics: holdStill
                      ? const NeverScrollableScrollPhysics()
                      : const AlwaysScrollableScrollPhysics(),
                  padding: padding,
                  itemCount: results.apps.length,
                  itemBuilder: (context, index) =>
                      _buildRow(context, results.apps[index], results),
                );
                final placed = nearField ? nextToField(list) : list;
                if (!holdStill) return placed;
                return GestureDetector(
                  onVerticalDragUpdate: (details) {
                    if (details.delta.dy >= 0) return;
                    setState(() => _heldStill = true);
                    _focus.swipedStill();
                  },
                  child: placed,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

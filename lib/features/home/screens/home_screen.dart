import 'package:flutter/material.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/modules/launcher_module.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/widgets/action_row.dart';
import 'package:last_launcher/shared/widgets/app_label.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:last_launcher/shared/widgets/rename_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.homeState,
    required this.appListState,
    required this.settingsState,
    required this.moduleDeps,
    required this.onLaunch,
    required this.onReorderStart,
    required this.onReorderEnd,
    this.isActive = true,
    super.key,
  });

  final HomeState homeState;
  final AppListState appListState;
  final SettingsState settingsState;

  /// For the modules' hints ("Swipe right for Spotify").
  final ModuleDeps moduleDeps;
  final void Function(String packageName, {bool isWorkApp, String? shortcutId})
  onLaunch;
  final VoidCallback onReorderStart;
  final VoidCallback onReorderEnd;
  final bool isActive;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  String? _activeAppPackage;

  /// The row being dragged, from the moment a hold lifts it.
  int? _dragFrom;
  final _hold = HoldTracker();
  late final Listenable _mergedState = Listenable.merge([
    widget.homeState,
    widget.appListState,
    widget.settingsState,
  ]);

  bool dismissActions() {
    if (_activeAppPackage == null) return false;
    setState(() => _activeAppPackage = null);
    return true;
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive && oldWidget.isActive) {
      _activeAppPackage = null;
    }
  }

  List<ActionItem> _appActions(BuildContext context, PinnedApp app) {
    final l10n = AppLocalizations.of(context)!;
    return [
      ActionItem(
        icon: Icons.edit,
        label: l10n.actionRename,
        onTap: () async {
          final newLabel = await showRenameDialog(
            context: context,
            currentLabel: widget.appListState.displayLabelFor(
              app.key,
              app.label,
            ),
            originalLabel: app.label,
          );
          if (newLabel != null) {
            widget.appListState.setCustomLabel(app.key, newLabel);
          }
        },
      ),
      ActionItem(
        icon: Icons.remove_circle_outline,
        label: l10n.actionUnpin,
        onTap: () => widget.homeState.removeApp(app.key),
      ),
    ];
  }

  Widget _withWorkDot(Widget child, PinnedApp app) {
    final onRight = AppearanceScope.of(context).markersOnRight;
    if (!app.isWorkApp || !widget.settingsState.workAppDotOnHomeActive) {
      return child;
    }
    final dotColor = Theme.of(
      context,
    ).textTheme.titleLarge?.color?.withAlpha((0.6 * 255).round());
    return Stack(
      key: child.key,
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: onRight ? null : -5,
          right: onRight ? -5 : null,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Icon(Icons.circle, size: 10, color: dotColor),
          ),
        ),
      ],
    );
  }

  /// At the top or bottom, the room kept free at both ends: the system bar,
  /// and an empty row's height, which grows with Text size. The apps, and
  /// how many fit, are worked out in what's left. In the middle there's
  /// room enough around them anyway.
  EdgeInsets _clearance(BuildContext context, VerticalPosition vertical) {
    if (vertical == VerticalPosition.middle) return EdgeInsets.zero;
    final bars = MediaQuery.paddingOf(context);
    final row = AppLabel.itemHeightFor(AppLabel.fontSizeOf(context));
    return EdgeInsets.only(top: bars.top + row, bottom: bars.bottom + row);
  }

  /// Home's apps where Alignment and Vertical alignment put them. At the
  /// top or bottom they keep clear of the system bars.
  Widget _positioned(
    BuildContext context,
    VerticalPosition vertical,
    Widget child,
  ) {
    return Padding(
      padding: _clearance(context, vertical),
      child: Align(
        alignment: Alignment(
          AppearanceScope.of(context).labelAlignX,
          switch (vertical) {
            VerticalPosition.top => -1,
            VerticalPosition.middle => 0,
            VerticalPosition.bottom => 1,
          },
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          return ValueListenableBuilder(
            valueListenable: widget.settingsState.verticalAlignment,
            builder: (context, vertical, child) {
              // updateMaxApps is a pure setter (no notifyListeners), so
              // calling it inside build is safe and avoids the
              // postFrameCallback queue. The apps get what's left once
              // they keep clear of the system bars.
              widget.homeState.updateMaxApps(
                constraints.maxHeight - _clearance(context, vertical).vertical,
                itemHeight: AppLabel.itemHeightFor(
                  AppLabel.fontSizeOf(context),
                ),
              );
              return _positioned(context, vertical, child!);
            },
            child: ListenableBuilder(
              listenable: _mergedState,
              builder: (context, _) {
                final workPackages = widget.appListState.workPackages;
                final apps = widget.homeState.pinnedApps
                    .where(
                      (app) =>
                          !app.isWorkApp ||
                          workPackages.contains(app.packageName),
                    )
                    .toList();
                if (widget.settingsState.hidePersonalWhenWorkActive.value &&
                    workPackages.isNotEmpty) {
                  apps.removeWhere((app) => !app.isWorkApp);
                }
                if (apps.isEmpty && widget.settingsState.showHints.value) {
                  final l10n = AppLocalizations.of(context)!;
                  final left = widget.settingsState.leftPanel.value;
                  final right = widget.settingsState.rightPanel.value;
                  final style = Theme.of(context).textTheme.titleLarge
                      ?.copyWith(
                        fontSize: AppLabel.fontSizeOf(context),
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withAlpha(130),
                      );
                  final children = <Widget>[];
                  void addHint(String text, {VoidCallback? onTap}) {
                    final padded = Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: AppLabel.verticalPadding,
                      ),
                      child: Text(
                        text,
                        style: style,
                        textAlign: AppearanceScope.of(context).labelAlign,
                      ),
                    );
                    children.add(
                      onTap != null
                          ? GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onTap,
                              child: padded,
                            )
                          : padded,
                    );
                  }

                  addHint(l10n.hintSwipeUp);
                  final deps = widget.moduleDeps;
                  if (left != ModuleKind.none) {
                    addHint(
                      l10n.hintSwipeRightFor(
                        moduleFor(
                          left,
                        ).hintName(context, ModuleSide.left, deps),
                      ),
                    );
                  }
                  if (right != ModuleKind.none) {
                    addHint(
                      l10n.hintSwipeLeftFor(
                        moduleFor(
                          right,
                        ).hintName(context, ModuleSide.right, deps),
                      ),
                    );
                  }
                  addHint(l10n.hintLongPress);

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: AppearanceScope.of(
                      context,
                    ).labelCrossAxis,
                    children: children,
                  );
                }
                return _hold.listener(
                  child: ReorderableListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    buildDefaultDragHandles: false,
                    // The lifted row is drawn in the app's overlay, above
                    // home's own alignment; it takes that along.
                    proxyDecorator: (child, index, animation) {
                      final appearance = AppearanceScope.of(context);
                      return appearance.withLabelAlign(
                        appearance.labelAlign,
                        child: dragProxyDecorator(child, index, animation),
                      );
                    },
                    onReorderStart: (index) {
                      _dragFrom = index;
                      widget.onReorderStart();
                    },
                    onReorderEnd: (index) {
                      widget.onReorderEnd();
                      final from = _dragFrom;
                      _dragFrom = null;
                      // Held and let go without moving: the row's actions.
                      if (from != null && !_hold.moved) {
                        setState(() => _activeAppPackage = apps[from].key);
                      }
                    },
                    onReorder: widget.homeState.reorderApps,
                    itemCount: apps.length,
                    itemBuilder: (context, index) {
                      final app = apps[index];
                      final appKey = app.key;
                      if (_activeAppPackage == appKey) {
                        return _withWorkDot(
                          ActionRow(
                            key: ValueKey(appKey),
                            label: widget.appListState.displayLabelFor(
                              app.key,
                              app.label,
                            ),
                            actions: _appActions(context, app),
                            onClose: () =>
                                setState(() => _activeAppPackage = null),
                          ),
                          app,
                        );
                      }
                      final locked = widget.settingsState.locked.value;
                      final row = _withWorkDot(
                        AppLabel(
                          label: widget.appListState.displayLabelFor(
                            app.key,
                            app.label,
                          ),
                          onTap: () => widget.onLaunch(
                            app.packageName,
                            isWorkApp: app.isWorkApp,
                            shortcutId: app.shortcutId,
                          ),
                          // A locked layout neither moves nor edits rows; the
                          // empty handler keeps a hold from reaching the
                          // long press on home, which opens settings.
                          onLongPress: locked ? () {} : null,
                        ),
                        app,
                      );
                      // Press and hold to drag; see HoldTracker.
                      return locked
                          ? KeyedSubtree(key: ValueKey(appKey), child: row)
                          : ReorderableDelayedDragStartListener(
                              key: ValueKey(appKey),
                              index: index,
                              child: row,
                            );
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/modules/launch_app_module.dart';
import 'package:last_launcher/features/modules/module_kind.dart';
import 'package:last_launcher/features/modules/none_module.dart';
import 'package:last_launcher/features/modules/tasks_module.dart';
import 'package:last_launcher/features/modules/tasks/task_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/models.dart';

export 'package:last_launcher/features/modules/module_kind.dart';

/// The launcher state a module can see: in its panel, in the hints on home
/// and on its settings page. Built once by the shell and handed down.
class ModuleDeps {
  const ModuleDeps({
    required this.settingsState,
    required this.appListState,
    required this.taskState,
  });

  final SettingsState settingsState;
  final AppListState appListState;
  final TaskState taskState;
}

/// What a [ModuleKind] shows: its panel beside home, its name, its hint on
/// home and its settings page.
abstract class LauncherModule {
  const LauncherModule();

  ModuleKind get kind;

  /// Title-case name shown in pickers and section headers.
  String displayName(BuildContext context);

  /// Shown next to the module's row in settings.
  IconData get icon => Icons.extension_outlined;

  /// In-sentence form used inside hint strings, as seen from [side];
  /// depending on the language this may be lowercase ("tasks") or the same
  /// as displayName.
  String hintName(BuildContext context, ModuleSide side, ModuleDeps deps);

  /// Build the panel widget. The shell passes layout/lifecycle props.
  Widget build(BuildContext context, LauncherModuleProps props);

  /// Called when a swipe comes to rest on this module's [side]. Returns
  /// whether to stay there: a module that acts rather than shows something
  /// returns false and the launcher goes straight back to home. [launch]
  /// opens an app. Default: stay.
  bool arrive(ModuleSide side, ModuleDeps deps, ValueChanged<AppInfo> launch) =>
      true;

  /// This module's own settings page. Default: none.
  Widget? settingsPage(ModuleDeps deps) => null;

  /// Hook for back-gesture / lifecycle reset paths, given the panel's
  /// [LauncherModuleProps.panelKey]. Return true if the module consumed the
  /// action and the shell should not continue dismissing (e.g. closing
  /// drawer, snapping to home). Default: false.
  bool dismissActions(GlobalKey panelKey) => false;
}

/// Props the shell passes to [LauncherModule.build]: where the panel is and
/// what it's doing, plus the launcher state in [deps].
class LauncherModuleProps {
  const LauncherModuleProps({
    required this.deps,
    required this.side,
    required this.panelKey,
    required this.isVisible,
    required this.scrollLocked,
    required this.onReorderStart,
    required this.onReorderEnd,
  });

  final ModuleDeps deps;
  final ModuleSide side;

  /// The shell's key for this side's panel, for a module to put on the
  /// widget [LauncherModule.dismissActions] reaches.
  final GlobalKey panelKey;
  final bool isVisible;
  final bool scrollLocked;
  final VoidCallback onReorderStart;
  final VoidCallback onReorderEnd;

  /// The panel on the left is reached by swiping right, and vice versa.
  bool get swipeRight => side == ModuleSide.left;
}

/// What [kind] shows.
LauncherModule moduleFor(ModuleKind kind) => switch (kind) {
  ModuleKind.none => const NoneModule(),
  ModuleKind.tasks => const TasksModule(),
  ModuleKind.launchApp => const LaunchAppModule(),
};

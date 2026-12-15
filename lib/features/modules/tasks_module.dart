import 'package:flutter/material.dart';
import 'package:last_launcher/features/modules/launcher_module.dart';
import 'package:last_launcher/features/modules/tasks/screens/task_screen.dart';
import 'package:last_launcher/features/settings/screens/task_settings_screen.dart';
import 'package:last_launcher/features/settings/widgets/settings_tiles.dart';
import 'package:last_launcher/l10n/app_localizations.dart';

/// Task list panel. Its [TaskScreen] carries the shell's panel key, so the
/// shell can dismiss action rows on back-gesture / lifecycle reset paths.
class TasksModule extends LauncherModule {
  const TasksModule();

  @override
  ModuleKind get kind => ModuleKind.tasks;

  @override
  IconData get icon => Icons.checklist;

  @override
  String displayName(BuildContext context) =>
      AppLocalizations.of(context)!.sectionTasks;

  @override
  String hintName(BuildContext context, ModuleSide side, ModuleDeps deps) =>
      AppLocalizations.of(context)!.panelTasks;

  @override
  Widget build(BuildContext context, LauncherModuleProps props) {
    return TaskScreen(
      key: props.panelKey,
      taskState: props.deps.taskState,
      settingsState: props.deps.settingsState,
      isVisible: props.isVisible,
      onReorderStart: props.onReorderStart,
      onReorderEnd: props.onReorderEnd,
      scrollLocked: props.scrollLocked,
      swipeRight: props.swipeRight,
      onOpenSettings: () => pushSettingsPage(context, settingsPage(props.deps)),
    );
  }

  @override
  Widget settingsPage(ModuleDeps deps) => TaskSettingsScreen(
    settingsState: deps.settingsState,
    taskState: deps.taskState,
  );

  @override
  bool dismissActions(GlobalKey panelKey) => switch (panelKey.currentState) {
    final TaskScreenState screen => screen.dismissActions(),
    _ => false,
  };
}

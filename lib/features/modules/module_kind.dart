enum ModuleSide { left, right }

/// What can sit on a side of home: what's stored about it, without any of
/// what it shows (that's its [LauncherModule], from `moduleFor`).
///
/// Adding one: add a value here, its `LauncherModule` to `moduleFor`, and
/// its `panelXxx` strings to app_en.arb. The settings, the hints on home
/// and backups pick it up from there. The order here is the order in the
/// picker.
enum ModuleKind {
  none('none'),
  tasks('tasks', storageKeys: ['tasks', 'tasks_last_clear_date']),
  launchApp('launch_app', bothSides: true);

  const ModuleKind(
    this.id, {
    this.storageKeys = const [],
    this.bothSides = false,
  });

  /// What's stored for the side it's on. Never change one: it's where
  /// existing users' choices are.
  final String id;

  /// Keys this module keeps its own data under (not its settings, which
  /// live with the rest). Backups list them per module, so the data can be
  /// left out of a backup or a restore.
  final List<String> storageKeys;

  /// Whether it can sit on both sides of home at once. Not for a module
  /// whose panel keeps state of its own, which would then exist twice.
  final bool bothSides;

  /// The module stored as [id]; nothing for an unknown one, as another
  /// version may have stored.
  static ModuleKind byId(String? id) {
    for (final kind in values) {
      if (kind.id == id) return kind;
    }
    return none;
  }
}

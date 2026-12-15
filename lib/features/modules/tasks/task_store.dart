import 'package:flutter/foundation.dart';
import 'package:last_launcher/features/modules/tasks/task.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where a synced list stands. A list on the phone is always [local].
enum TaskSyncStatus {
  local,
  loading,
  ready,

  /// The tasks app isn't installed (any more).
  appMissing,

  /// The launcher may not read or write the tasks app.
  noPermission,

  /// The list isn't in the tasks app (any more).
  listGone,

  /// Reading or writing failed for another reason.
  failed,

  /// The tasks app turned a change down, though the list can be read: it
  /// shows what the tasks app has.
  notSaved,
}

/// Where a task list is kept, and how a change to it is stored: on the
/// phone ([LocalTaskStore]) or in a tasks app (`SyncedTaskStore`). The
/// rules that change a list are the same for both, in `TaskState`.
abstract class TaskStore {
  /// Every task, in order, as the rules change them: hidden ones too.
  List<Task> get all;

  /// The tasks shown.
  List<Task> get shown;

  TaskSyncStatus get status;

  /// Whether a change can be stored now. Until then it'd be lost.
  bool get canChange;

  /// The id the task first called [id] has now.
  String realId(String id) => id;

  /// Makes [next] the list, hiding the tasks in [hide], and stores it.
  Future<void> apply(List<Task> next, {Iterable<String> hide = const []});
}

/// The list on the phone.
class LocalTaskStore extends TaskStore {
  LocalTaskStore(this._prefs, {required this.onChanged}) {
    _load();
  }

  /// The task list's data, with `TaskState`'s last clear date:
  /// ModuleKind.tasks.storageKeys, which a backup can leave out.
  static const _key = 'tasks';

  final SharedPreferences _prefs;
  final VoidCallback onChanged;
  List<Task> _tasks = [];

  @override
  List<Task> get all => _tasks;

  @override
  List<Task> get shown => _tasks;

  @override
  TaskSyncStatus get status => TaskSyncStatus.local;

  @override
  bool get canChange => true;

  /// Re-reads the list after storage was replaced wholesale, e.g. by
  /// restoring a backup.
  void reload() {
    _tasks = [];
    _load();
  }

  void _load() {
    final json = _prefs.getString(_key);
    if (json == null) return;
    try {
      _tasks = Task.decodeList(json);
    } on FormatException {
      debugPrint('Corrupt tasks JSON, resetting');
      _prefs.remove(_key);
    }
  }

  @override
  Future<void> apply(
    List<Task> next, {
    Iterable<String> hide = const [],
  }) async {
    _tasks = next;
    onChanged();
    await _prefs.setString(_key, Task.encodeList(_tasks));
  }
}

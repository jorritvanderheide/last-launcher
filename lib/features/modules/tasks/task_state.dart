import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:last_launcher/features/modules/tasks/subtasks.dart' as subtasks;
import 'package:last_launcher/features/modules/tasks/synced_task_store.dart';
import 'package:last_launcher/features/modules/tasks/synced_tasks.dart';
import 'package:last_launcher/features/modules/tasks/task.dart';
import 'package:last_launcher/features/modules/tasks/task_store.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:last_launcher/features/modules/tasks/task_store.dart'
    show TaskSyncStatus;

/// The task list, on the phone or in a tasks app, and the rules that change
/// it: the same rules for both, with the [TaskStore] keeping it.
class TaskState extends ChangeNotifier {
  /// Without [channel] and [settings] (as in most tests), the list is always
  /// the one on the phone.
  TaskState(this._prefs, {AppChannel? channel, SettingsState? settings})
    : _channel = channel,
      _settings = settings {
    _local = LocalTaskStore(_prefs, onChanged: notifyListeners);
    if (channel != null && settings != null) {
      channel.tasksChanged.addListener(_providerChanged);
      settings.taskSource.addListener(_sourceChanged);
      _sourceChanged();
    }
  }

  /// With the list itself (LocalTaskStore), ModuleKind.tasks.storageKeys,
  /// which a backup can leave out.
  static const _lastClearKey = 'tasks_last_clear_date';

  final SharedPreferences _prefs;
  final AppChannel? _channel;
  final SettingsState? _settings;

  /// The list on the phone, kept while a synced list is shown.
  late final LocalTaskStore _local;

  /// The synced list, while one is chosen.
  SyncedTaskStore? _synced;

  TaskStore get _store => _synced ?? _local;

  /// Changes and reads of a synced list, one after the other.
  Future<void> _queue = Future.value();

  List<Task> get tasks => List.unmodifiable(_store.shown);

  /// The synced list's tasks app and list, or null for the phone's.
  TaskSource? get source => _synced?.source;
  TaskSyncStatus get status => _store.status;

  /// Whether the list takes changes: always on the phone, and for a synced
  /// list only once it's read and fine. Until then they'd be lost.
  bool get canChange => _store.canChange;

  List<Task> get _current => _store.all;
  String _real(String id) => _store.realId(id);
  bool get _deleteSyncedDone => _settings?.deleteSyncedDone.value ?? false;

  /// Re-reads tasks after storage was replaced wholesale, e.g. by restoring
  /// a backup.
  void reload() {
    _local.reload();
    notifyListeners();
    unawaited(refresh());
  }

  // --- Changes -------------------------------------------------------------

  Future<void> addTask(String title) => _apply([
    Task(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title),
    ..._current,
  ]);

  Future<void> toggleTask(String id) =>
      _apply(subtasks.toggleTask(_current, _real(id)));

  /// Ticks [id] off or back on. With [remove], ticking off removes it: from
  /// the phone, or from a synced list when Delete done tasks is on. Otherwise
  /// a synced task is ticked off there and hidden here.
  Future<void> completeTask(String id, {required bool remove}) async {
    id = _real(id);
    final task = _current.where((t) => t.id == id).firstOrNull;
    if (task == null) return;
    if (!remove || task.done) return toggleTask(id);
    if (source == null || _deleteSyncedDone) return removeTask(id);
    return _apply(subtasks.toggleTask(_current, id), hide: [id]);
  }

  Future<void> renameTask(String id, String title) => _apply([
    for (final task in _current)
      task.id == _real(id) ? task.copyWith(title: title) : task,
  ]);

  /// Removes [id], and its subtasks if it has any.
  Future<void> removeTask(String id) =>
      _apply(subtasks.removeTask(_current, _real(id)));

  /// Moves [id] to just below [after] in its group, or to the top of it, and
  /// makes it a subtask when [indent] is set; see [subtasks.moveTask].
  Future<void> moveTask(
    String id, {
    required String? after,
    required bool indent,
  }) => _apply(
    subtasks.moveTask(
      _current,
      _real(id),
      after: after == null ? null : _real(after),
      indent: indent,
    ),
  );

  /// Makes [id] a subtask of the task above it, or a task of its own, where
  /// it is; see [subtasks.indentTask].
  Future<void> indentTask(String id, {required bool indent}) => _apply(
    subtasks.indentTask(_current, _real(id), indent: indent, shown: tasks),
  );

  /// Clears done tasks once a day: removes them, or for a synced list
  /// without Delete done tasks, hides them.
  Future<void> clearCompletedIfNewDay() async {
    // Until a synced list is read there's nothing to clear yet; it's
    // tried again once it is.
    if (source != null && status != TaskSyncStatus.ready) return;
    final today = _todayKey();
    if (_prefs.getString(_lastClearKey) == today) return;
    await _prefs.setString(_lastClearKey, today);
    final done = [
      for (final task in _current)
        if (task.done) task.id,
    ];
    if (done.isEmpty) return;
    if (source != null && !_deleteSyncedDone) {
      await _apply(_current, hide: done);
    } else {
      // Only what's shown: never the history hidden when a list was
      // first read, which the launcher didn't show.
      final shown = {for (final task in tasks) task.id};
      await _apply(
        subtasks.withoutDone(_current, keep: (t) => !shown.contains(t.id)),
      );
    }
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// Makes [next] the list, hiding the tasks in [hide], and stores it: on
  /// the phone, or as changes to the synced list.
  Future<void> _apply(
    List<Task> next, {
    Iterable<String> hide = const [],
  }) async {
    if (!canChange) return;
    if (identical(next, _current) && hide.isEmpty) return;
    await _store.apply(next, hide: hide);
  }

  // --- The synced list -------------------------------------------------------

  /// Reads the synced list again, after any changes on their way. Nothing
  /// for the list on the phone.
  Future<void> refresh() => _synced?.refresh() ?? Future.value();

  /// Asks for the synced list's tasks app's permission, then reads the list.
  Future<void> requestPermission() async {
    final source = this.source;
    if (source == null) return;
    await askPermission(source.authority);
    await refresh();
  }

  /// Asks for the permission of the tasks app at [authority]. When Android
  /// no longer asks, opens Last Launcher's App info, where it can still be
  /// allowed.
  Future<bool> askPermission(String authority) async {
    final channel = _channel;
    if (channel == null) return false;
    final answer = await channel.requestTaskPermission(authority);
    if (answer == TaskPermission.blocked) await channel.openOwnAppInfo();
    return answer == TaskPermission.granted;
  }

  /// Opens the synced list's tasks app: a repeating task is ticked off
  /// there.
  Future<void> openTasksApp() async {
    final source = this.source;
    if (source == null) return;
    await _channel?.launchApp(taskAppPackages[source.authority]!);
  }

  /// The tasks apps the launcher could take a list from.
  Future<List<TaskApp>> taskApps() async => await _channel?.taskApps() ?? [];

  /// The task lists of [app], once the launcher may read them.
  Future<List<TaskList>> taskLists(TaskApp app) async {
    final channel = _channel;
    if (channel == null || !app.granted) return [];
    try {
      return await channel.taskLists(app.authority);
    } on TasksUnavailable catch (e) {
      debugPrint('Failed to list task lists: $e');
      return [];
    }
  }

  /// The synced list's name, when the launcher may read it.
  Future<String?> sourceListName() async {
    final (source, channel) = (this.source, _channel);
    if (source == null || channel == null) return null;
    try {
      final lists = await channel.taskLists(source.authority);
      return lists.where((list) => list.id == source.listId).firstOrNull?.name;
    } on TasksUnavailable {
      return null;
    }
  }

  Future<void> _enqueue(Future<void> Function() run) =>
      _queue = _queue.then((_) => run()).catchError((Object e) {
        debugPrint('Synced tasks failed: $e');
      });

  void _sourceChanged() {
    final source = parseTaskSource(_settings!.taskSource.value);
    if (source == this.source) return;
    _synced?.close();
    unawaited(_channel!.watchTasks(source?.authority));
    if (source == null) {
      _synced = null;
      notifyListeners();
      return;
    }
    _synced = SyncedTaskStore(
      source,
      prefs: _prefs,
      channel: _channel,
      enqueue: _enqueue,
      onChanged: notifyListeners,
      onReady: _syncedReady,
    );
    notifyListeners();
    unawaited(refresh());
  }

  void _providerChanged() => _synced?.providerChanged();

  /// A synced list was read and is fine: done tasks may be due a clear.
  void _syncedReady() {
    if (_settings?.clearCompletedDaily.value ?? false) {
      unawaited(clearCompletedIfNewDay());
    }
  }

  @override
  void dispose() {
    _synced?.close();
    _channel?.tasksChanged.removeListener(_providerChanged);
    _settings?.taskSource.removeListener(_sourceChanged);
    super.dispose();
  }
}

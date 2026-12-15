import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:last_launcher/features/modules/tasks/synced_tasks.dart';
import 'package:last_launcher/features/modules/tasks/task.dart';
import 'package:last_launcher/features/modules/tasks/task_store.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A list in a tasks app. It's read into the same flat list as the phone's,
/// and every change is sent as inserts, updates and deletes.
class SyncedTaskStore extends TaskStore {
  SyncedTaskStore(
    this.source, {
    required SharedPreferences prefs,
    required AppChannel channel,
    required this.enqueue,
    required this.onChanged,
    required this.onReady,
  }) : _prefs = prefs,
       _channel = channel {
    final view = _readView();
    _storedOrder = view?.order ?? [];
    _hidden = view?.hidden ?? {};
    _viewKnown = view != null;
  }

  /// The order and hidden tasks of each synced list: never backed up.
  static const _viewKey = 'synced_task_view';

  final TaskSource source;
  final SharedPreferences _prefs;
  final AppChannel _channel;

  /// Runs reads and changes one after the other.
  final Future<void> Function(Future<void> Function()) enqueue;
  final VoidCallback onChanged;

  /// Called after every read that found the list fine.
  final VoidCallback onReady;

  /// The list, hidden tasks included.
  List<Task> _synced = [];
  Set<String> _hidden = {};

  /// The ids tasks added here got from the tasks app, by the ones they had
  /// first, for changes made before the answer came.
  final _realIds = <String, String>{};

  /// The order stored for the list, until it's first read.
  List<String> _storedOrder = [];

  /// Whether the list was read before, so it has a view stored.
  bool _viewKnown = false;

  /// Whether the list is watched for changes made elsewhere.
  bool _watching = false;

  /// Changes made so far, so a read that ran while one was made knows its
  /// rows are from before.
  var _changeCount = 0;
  TaskSyncStatus _status = TaskSyncStatus.loading;
  Timer? _refreshSoon;

  /// Set once another list is chosen: what's still on its way is dropped.
  bool _closed = false;

  @override
  List<Task> get all => _synced;

  @override
  List<Task> get shown => visibleTasks(_synced, _hidden);

  @override
  TaskSyncStatus get status => _status;

  @override
  bool get canChange => _status == TaskSyncStatus.ready;

  @override
  String realId(String id) => _realIds[id] ?? id;

  void close() {
    _closed = true;
    _refreshSoon?.cancel();
  }

  @override
  Future<void> apply(
    List<Task> next, {
    Iterable<String> hide = const [],
  }) async {
    final before = _synced;
    _changeCount++;
    _synced = next;
    _hidden = pruneHidden({..._hidden, ...hide}, next);
    onChanged();
    final changes = syncedChanges(before, next);
    // Queued before anything is awaited, so a read asked for meanwhile
    // comes after it.
    final sent = changes.isEmpty ? null : enqueue(() => _send(changes));
    await _saveView();
    await sent;
  }

  /// Reads the list again, after any changes on their way.
  Future<void> refresh() => enqueue(_read);

  /// The tasks app tells about every change, its own and the launcher's,
  /// often several at once.
  void providerChanged() {
    _refreshSoon?.cancel();
    _refreshSoon = Timer(const Duration(milliseconds: 300), refresh);
  }

  Future<void> _send(List<TaskChange> changes) async {
    final Map<String, String> ids;
    try {
      ids = await _channel.applyTaskChanges(source, [
        for (final change in changes) change.withIds(_realIds),
      ]);
    } on TasksUnavailable catch (e) {
      debugPrint('Failed to change synced tasks: $e');
      // What's there is what counts; reading it says what went wrong.
      await _read();
      if (_status == TaskSyncStatus.ready) {
        _status = TaskSyncStatus.notSaved;
        onChanged();
      }
      return;
    }
    _realIds.addAll(ids);
    if (ids.isEmpty || _closed) return;
    // Tasks added here get the ids the tasks app gave them.
    _synced = [
      for (final task in _synced)
        if (ids[task.id] case final id?)
          Task(
            id: id,
            title: task.title,
            done: task.done,
            indented: task.indented,
            repeats: task.repeats,
          )
        else
          task,
    ];
    _hidden = {for (final id in _hidden) ids[id] ?? id};
    await _saveView();
  }

  Future<void> _read() async {
    if (_closed) return;
    final changesBefore = _changeCount;
    final app = (await _channel.taskApps())
        .where((app) => app.authority == source.authority)
        .firstOrNull;
    TaskSyncStatus status;
    List<ProviderTask>? rows;
    if (app == null) {
      status = TaskSyncStatus.appMissing;
    } else if (!app.granted) {
      status = TaskSyncStatus.noPermission;
    } else {
      try {
        final lists = await _channel.taskLists(source.authority);
        if (lists.any((list) => list.id == source.listId)) {
          rows = await _channel.syncedTasks(source);
          status = TaskSyncStatus.ready;
        } else {
          status = TaskSyncStatus.listGone;
        }
      } on TasksUnavailable catch (e) {
        debugPrint('Failed to read synced tasks: $e');
        status = TaskSyncStatus.failed;
      }
    }
    if (_closed) return;
    if (_changeCount != changesBefore) {
      // Changed while this was read, so the rows are from before: read
      // again once the change is on its way.
      providerChanged();
      return;
    }
    if (rows != null) {
      final order = _synced.isEmpty
          ? _storedOrder
          : [for (final task in _synced) task.id];
      _synced = arrangeSynced(rows, order);
      // A list read for the first time starts without its history.
      if (!_viewKnown) {
        _hidden = {
          for (final task in _synced)
            if (task.done) task.id,
        };
        _viewKnown = true;
      }
      _hidden = pruneHidden(_hidden, _synced);
      await _saveView();
      // Another list may have been chosen while that was written.
      if (_closed) return;
    }
    _status = status;
    onChanged();
    if (status == TaskSyncStatus.ready && !_watching) {
      // Watching needs the permission, so it may only work from now on.
      _watching = true;
      unawaited(_channel.watchTasks(source.authority));
    }
    if (status == TaskSyncStatus.ready) onReady();
  }

  /// The stored views of synced lists, by [storeTaskSource]: each list keeps
  /// its own order and hidden tasks.
  Map<String, Object?> _views() {
    final json = _prefs.get(_viewKey);
    if (json is! String) return {};
    try {
      final views = jsonDecode(json);
      return views is Map<String, Object?> ? views : {};
    } on FormatException {
      return {};
    }
  }

  /// This list's order and hidden tasks; null for a list not read before.
  ({List<String> order, Set<String> hidden})? _readView() {
    final view = _views()[storeTaskSource(source)];
    if (view is! Map || view['order'] is! List || view['hidden'] is! List) {
      return null;
    }
    return (
      order: (view['order'] as List).whereType<String>().toList(),
      hidden: (view['hidden'] as List).whereType<String>().toSet(),
    );
  }

  Future<void> _saveView() async {
    final views = _views();
    views[storeTaskSource(source)] = {
      // Before the first read, the order from before still holds.
      'order': _synced.isEmpty
          ? _storedOrder
          : [for (final task in _synced) task.id],
      'hidden': _hidden.toList(),
    };
    await _prefs.setString(_viewKey, jsonEncode(views));
  }
}

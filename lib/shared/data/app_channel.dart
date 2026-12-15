import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:last_launcher/features/modules/tasks/synced_tasks.dart';
import 'package:last_launcher/shared/data/models.dart';

/// An app offered in a picker: its package and its name.
typedef AppChoice = ({String packageName, String label});

/// The system accent (Material You) in the tones the launcher draws with. A
/// record, so two reads of the same accent compare equal.
typedef AccentColors = ({Color onDark, Color onLight, Color tint});

/// A tasks app the launcher can read lists from, and whether it may.
typedef TaskApp = ({String authority, String label, bool granted});

/// A list in a tasks app, with the account (the CalDAV server) it syncs to.
typedef TaskList = ({String id, String name, String? account});

/// What asking for a tasks app's permission came to: [blocked] when it was
/// denied for good, so Android doesn't ask any more.
enum TaskPermission { granted, denied, blocked }

/// The tasks app is gone, or the launcher may no longer use it.
class TasksUnavailable implements Exception {
  const TasksUnavailable(this.message);

  final String? message;

  @override
  String toString() => 'TasksUnavailable: $message';
}

/// Something Android told the launcher. Everyone listening hears each one.
class ChannelEvent extends ChangeNotifier {
  void fire() => notifyListeners();
}

class AppChannel {
  AppChannel();

  static const _channel = MethodChannel('nl.bw20.last_launcher/apps');

  /// The system asked for the launcher's settings.
  final openSettings = ChannelEvent();

  /// Home was pressed while the launcher was already in front.
  final goHome = ChannelEvent();

  /// The tasks in a watched tasks app changed, here or elsewhere.
  final tasksChanged = ChannelEvent();

  int _awaitingResults = 0;

  /// True while another app (a file picker) is open on the launcher's behalf
  /// and will hand its answer back. Leaving for it isn't leaving the
  /// launcher, so the usual reset to home on pause must not happen.
  bool get awaitingResult => _awaitingResults > 0;

  Future<T> _awaitResult<T>(Future<T> Function() run) async {
    _awaitingResults++;
    try {
      return await run();
    } finally {
      _awaitingResults--;
    }
  }

  void initialize() {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'openSettings':
          openSettings.fire();
        case 'goHome':
          goHome.fire();
        case 'tasksChanged':
          tasksChanged.fire();
      }
      return null;
    });
  }

  Future<bool> consumePendingOpenSettings() =>
      _call('consumePendingOpenSettings', false);

  Future<List<AppInfo>> getInstalledApps() async => [
    for (final map in (await _call<List<Object?>>(
      'getInstalledApps',
      const [],
    )).cast<Map>())
      AppInfo(
        packageName: map['packageName'] as String,
        label: map['label'] as String,
        isWorkApp: map['isWorkApp'] as bool? ?? false,
        shortcutId: map['shortcutId'] as String?,
      ),
  ];

  Future<void> expandQuickSettings() => _run('expandQuickSettings');

  /// Opens an app, or a pinned shortcut when [shortcutId] is given. False
  /// when it couldn't be: gone, turned off, or in a profile that's paused.
  Future<bool> launchApp(
    String packageName, {
    bool isWorkApp = false,
    String? shortcutId,
  }) => _call('launchApp', false, {
    'packageName': packageName,
    'isWorkApp': isWorkApp,
    'shortcutId': ?shortcutId,
  });

  /// Opens [uri] like any link, in [package] if given. False when no app
  /// can open it.
  Future<bool> openLink(String uri, {String? package}) =>
      _call('openLink', false, {'uri': uri, 'package': ?package});

  /// The apps that can open links like [uri], for choosing one to open a
  /// prefix's links in.
  Future<List<AppChoice>> appsForLink(String uri) =>
      _appChoices('appsForLink', {'uri': uri});

  /// The apps that offer their own search.
  Future<List<AppChoice>> appsWithSearch() => _appChoices('appsWithSearch');

  Future<List<AppChoice>> _appChoices(
    String method, [
    Map<String, Object?>? arguments,
  ]) async => [
    for (final app in (await _call<List<Object?>>(
      method,
      const [],
      arguments,
    )).cast<Map>())
      (
        packageName: app['packageName'] as String,
        label: app['label'] as String,
      ),
  ];

  /// Hands [query] to [package]'s own search. False when it has none.
  Future<bool> searchInApp(String package, String query) =>
      _call('searchInApp', false, {'package': package, 'query': query});

  /// Unpins a shortcut from the launcher; the app that made it keeps it.
  Future<void> removeShortcut(AppInfo shortcut) => _run('removeShortcut', {
    'packageName': shortcut.packageName,
    'shortcutId': shortcut.shortcutId,
    'isWorkApp': shortcut.isWorkApp,
  });

  Future<void> openAppInfo(String packageName) =>
      _run('openAppInfo', {'packageName': packageName});

  Future<bool> lockScreen() => _call('lockScreen', false);

  Future<void> openAccessibilitySettings() => _run('openAccessibilitySettings');

  Future<bool> isAccessibilityServiceEnabled() =>
      _call('isAccessibilityServiceEnabled', false);

  Future<void> setFullscreen(bool enabled) =>
      _run('setFullscreen', {'enabled': enabled});

  Future<bool> hasWorkProfile() => _call('hasWorkProfile', false);

  /// Asks the user where to save a backup and writes [content] there.
  /// Returns false if they cancelled; throws [PlatformException] if writing
  /// failed.
  Future<bool> saveBackup(String fileName, String content) =>
      _awaitResult(() async {
        final saved = await _channel.invokeMethod<bool>('saveBackup', {
          'fileName': fileName,
          'content': content,
        });
        return saved ?? false;
      });

  /// Asks the user for a backup file and returns its text, or null if they
  /// cancelled. Throws [PlatformException] if reading failed.
  Future<String?> openBackup() =>
      _awaitResult(() => _channel.invokeMethod<String>('openBackup'));

  /// Null where the system has no accent (before Android 12).
  Future<AccentColors?> getAccentColors() async {
    final tones = await _call<Map<Object?, Object?>?>('getAccentColors', null);
    if (tones == null) return null;
    Color tone(String name) => Color(tones[name]! as int);
    return (
      onDark: tone('onDark'),
      onLight: tone('onLight'),
      tint: tone('tint'),
    );
  }

  Future<bool> isDefaultLauncher() => _call('isDefaultLauncher', false);

  Future<void> requestDefaultLauncher() => _run('requestDefaultLauncher');

  // --- Synced tasks -----------------------------------------------------

  /// The installed tasks apps with a list the launcher could use.
  Future<List<TaskApp>> taskApps() async => [
    for (final app in (await _call<List<Object?>>(
      'taskApps',
      const [],
    )).cast<Map>())
      (
        authority: app['authority'] as String,
        label: app['label'] as String,
        granted: app['granted'] as bool,
      ),
  ];

  /// Asks for permission to read and write the tasks app at [authority].
  /// True once granted.
  Future<TaskPermission> requestTaskPermission(String authority) =>
      _awaitResult(() async {
        final answer = await _call<String?>('requestTaskPermission', null, {
          'authority': authority,
        });
        return TaskPermission.values.asNameMap()[answer] ??
            TaskPermission.denied;
      });

  /// Opens Last Launcher's own App info, where a permission Android no
  /// longer asks for can still be allowed.
  Future<void> openOwnAppInfo() => _run('openOwnAppInfo');

  /// Throws [TasksUnavailable].
  Future<List<TaskList>> taskLists(String authority) async {
    final lists = await _tasksCall<List<Object?>>('taskLists', {
      'authority': authority,
    });
    return [
      for (final list in lists.cast<Map>())
        (
          id: list['id'] as String,
          name: list['name'] as String? ?? '',
          account: list['account'] as String?,
        ),
    ];
  }

  /// Throws [TasksUnavailable].
  Future<List<ProviderTask>> syncedTasks(TaskSource source) async {
    final tasks = await _tasksCall<List<Object?>>('syncedTasks', {
      'authority': source.authority,
      'listId': source.listId,
    });
    return [
      for (final task in tasks.cast<Map>())
        (
          id: task['id'] as String,
          title: task['title'] as String,
          status: task['status'] as int,
          parentId: task['parentId'] as String?,
          created: task['created'] as int,
          repeats: task['repeats'] as bool? ?? false,
        ),
    ];
  }

  /// Makes [changes] in [source], in order. Returns the id each insert got,
  /// by the id it was sent with. Throws [TasksUnavailable].
  Future<Map<String, String>> applyTaskChanges(
    TaskSource source,
    List<TaskChange> changes,
  ) async {
    final ids = await _tasksCall<Map<Object?, Object?>>('applyTaskChanges', {
      'authority': source.authority,
      'listId': source.listId,
      'changes': [for (final change in changes) change.toMap()],
    });
    return ids.cast<String, String>();
  }

  /// Fires [tasksChanged] when the tasks at [authority] change; null stops.
  Future<void> watchTasks(String? authority) =>
      _run('watchTasks', {'authority': authority});

  /// Calls [method] on the Kotlin side: its answer, or [fallback] when it
  /// gave none or the call failed. A failure is logged, not thrown: the
  /// launcher carries on without what it asked for.
  Future<T> _call<T>(
    String method,
    T fallback, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments) ?? fallback;
    } on PlatformException catch (e) {
      debugPrint('$method failed: $e');
      return fallback;
    }
  }

  /// [_call] for a method that answers nothing.
  Future<void> _run(String method, [Map<String, Object?>? arguments]) =>
      _call<Object?>(method, null, arguments);

  Future<T> _tasksCall<T>(String method, Map<String, Object?> arguments) async {
    try {
      final result = await _channel.invokeMethod<T>(method, arguments);
      if (result == null) throw const TasksUnavailable('No answer');
      return result;
    } on PlatformException catch (e) {
      throw TasksUnavailable(e.message);
    }
  }
}

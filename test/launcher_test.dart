import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/modules/tasks/task.dart';
import 'package:last_launcher/launcher.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone whose installed apps can change while the launcher is away.
class _FakePhone extends AppChannel {
  List<AppInfo> installed = const [
    AppInfo(packageName: 'org.kept', label: 'Kept'),
    AppInfo(packageName: 'org.gone', label: 'Gone'),
  ];

  @override
  Future<List<AppInfo>> getInstalledApps() async => [...installed];

  @override
  Future<bool> hasWorkProfile() async => false;
}

PinnedApp _pin(String package) => PinnedApp(packageName: package, label: '');

Future<(Launcher, _FakePhone)> _started([
  Map<String, Object> stored = const {},
]) async {
  SharedPreferences.setMockInitialValues(stored);
  final phone = _FakePhone();
  final launcher = Launcher(
    prefs: await SharedPreferences.getInstance(),
    appChannel: phone,
  );
  await launcher.start();
  return (launcher, phone);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('start reads the apps before anything is shown', () async {
    final (launcher, _) = await _started();
    expect(launcher.appListState.allApps.map((a) => a.packageName), [
      'org.gone',
      'org.kept',
    ]);
  });

  test('an app removed while away is unpinned on coming back', () async {
    final (launcher, phone) = await _started({
      'pinned_apps': PinnedApp.encodeList([_pin('org.kept'), _pin('org.gone')]),
    });
    expect(launcher.homeState.pinnedApps, hasLength(2));

    phone.installed = [phone.installed.first];
    await launcher.resumed();

    expect(launcher.homeState.pinnedApps.map((p) => p.packageName), [
      'org.kept',
    ]);
  });

  test('a failed read of the apps unpins nothing', () async {
    final (launcher, phone) = await _started({
      'pinned_apps': PinnedApp.encodeList([_pin('org.kept')]),
    });

    phone.installed = const [];
    await launcher.resumed();

    expect(launcher.homeState.pinnedApps, hasLength(1));
  });

  test('done tasks are cleared on coming back on a new day', () async {
    final (launcher, _) = await _started({
      'clear_completed_daily': true,
      'tasks_last_clear_date': '2000-01-01',
    });
    final tasks = launcher.taskState;
    await tasks.addTask('Done');
    await tasks.toggleTask(tasks.tasks.single.id);
    await tasks.addTask('Open');
    // Start already cleared today, before these were added.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tasks_last_clear_date', '2000-01-01');

    await launcher.resumed();

    expect(tasks.tasks.map((t) => t.title), ['Open']);
  });

  test('after a restore every state shows what was restored', () async {
    final (launcher, _) = await _started();
    // Created before the restore, so it has to read again.
    expect(launcher.settingsState.themeMode.value, ThemeMode.system);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', 'dark');
    await prefs.setString(
      'custom_labels',
      jsonEncode({'org.kept|false': 'Renamed'}),
    );
    await prefs.setString(
      'pinned_apps',
      PinnedApp.encodeList([_pin('org.kept')]),
    );
    await prefs.setString(
      'tasks',
      Task.encodeList([const Task(id: '1', title: 'Restored')]),
    );
    launcher.restored();

    expect(launcher.settingsState.themeMode.value, ThemeMode.dark);
    expect(
      launcher.appListState.displayLabelFor('org.kept|false', 'Kept'),
      'Renamed',
    );
    expect(launcher.homeState.pinnedApps.single.packageName, 'org.kept');
    expect(launcher.taskState.tasks.single.title, 'Restored');
  });
}

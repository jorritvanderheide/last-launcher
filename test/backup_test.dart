import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/modules/module_kind.dart';
import 'package:last_launcher/features/modules/tasks/task_state.dart';
import 'package:last_launcher/features/settings/backup.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

Backup _capture(SharedPreferences prefs, {Set<String> include = const {}}) =>
    Backup.capture(prefs, includeModules: include);

Future<void> _restore(
  SharedPreferences prefs,
  Backup backup, {
  Set<String> modules = const {'tasks'},
}) => backup.restore(prefs, restoreModules: modules);

void main() {
  group('capture', () {
    test('includes settings and launcher data, not legacy keys', () async {
      final prefs = await _prefs({
        'locked': true,
        'custom_labels': '{"a|false":"A"}',
        'pinned_apps': '[]',
        'tasks_enabled': true,
      });
      final backup = _capture(prefs);
      expect(backup.entries.keys, containsAll(['locked', 'custom_labels']));
      expect(backup.entries.containsKey('tasks_enabled'), isFalse);
    });

    test(
      'leaves out the synced task list, which only this phone has',
      () async {
        final prefs = await _prefs({
          'task_source': 'org.tasks.opentasks/7',
          'synced_task_view': '{}',
          'delete_synced_done': true,
        });
        final backup = _capture(prefs, include: {'tasks'});
        expect(backup.entries.keys, ['delete_synced_done']);

        // And a restore leaves them be.
        final target = await _prefs({'task_source': 'org.dmfs.tasks/2'});
        await _restore(target, backup);
        expect(target.getString('task_source'), 'org.dmfs.tasks/2');
      },
    );

    test('leaves out module data unless asked', () async {
      final prefs = await _prefs({'locked': true, 'tasks': '[]'});
      expect(_capture(prefs).entries.containsKey('tasks'), isFalse);
      final withTasks = _capture(prefs, include: {'tasks'});
      expect(withTasks.entries['tasks'], '[]');
      expect(withTasks.modules, {'tasks'});
    });

    test('everything the task list stores is the tasks module data', () async {
      final prefs = await _prefs({});
      final tasks = TaskState(prefs);
      await tasks.addTask('Write');
      await tasks.clearCompletedIfNewDay();
      expect(prefs.getKeys(), ModuleKind.tasks.storageKeys.toSet());
    });

    test('finds modules that keep data', () async {
      final empty = await _prefs({'locked': true});
      expect(Backup.modulesWithData(empty), isEmpty);
      final prefs = await _prefs({'tasks': '[]'});
      expect(Backup.modulesWithData(prefs).map((m) => m.id), ['tasks']);
    });
  });

  group('file format', () {
    test('round-trips every stored type', () async {
      final prefs = await _prefs({
        'b': true,
        'i': 3,
        'd': 1.0,
        's': 'text',
        'l': <String>['x', 'y'],
      });
      final decoded = Backup.decode(_capture(prefs).encode());
      expect(decoded.entries['b'], true);
      expect(decoded.entries['i'], 3);
      expect(decoded.entries['d'], isA<double>());
      expect(decoded.entries['s'], 'text');
      expect(decoded.entries['l'], ['x', 'y']);
    });

    test('rejects files that are not backups', () {
      expect(() => Backup.decode('not json'), throwsFormatException);
      expect(() => Backup.decode('{"a": 1}'), throwsFormatException);
      expect(
        () => Backup.decode(
          jsonEncode({
            'format': 'last-launcher-backup',
            'version': 1,
            'modules': [],
            'prefs': {
              'x': {'type': 'int', 'value': 'nope'},
            },
          }),
        ),
        throwsFormatException,
      );
    });

    test('recognises a backup from a newer version', () {
      expect(
        () => Backup.decode(
          jsonEncode({
            'format': 'last-launcher-backup',
            'version': 99,
            'modules': [],
            'prefs': {},
          }),
        ),
        throwsA(isA<BackupTooNewException>()),
      );
    });
  });

  group('restore', () {
    test('replaces settings wholesale', () async {
      final source = await _prefs({'locked': true});
      final backup = Backup.decode(_capture(source).encode());

      final target = await _prefs({'locked': false, 'glow': true});
      await _restore(target, backup);
      expect(target.getBool('locked'), true);
      // Not in the backup, so back to its default.
      expect(target.containsKey('glow'), isFalse);
    });

    test('leaves module data alone when the backup has none', () async {
      final backup = _capture(await _prefs({'locked': true}));
      final target = await _prefs({'tasks': '[{"mine":1}]'});
      await _restore(target, backup);
      expect(target.getString('tasks'), '[{"mine":1}]');
    });

    test('replaces module data only when chosen', () async {
      final backup = _capture(
        await _prefs({'tasks': '[]'}),
        include: {'tasks'},
      );

      final kept = await _prefs({'tasks': '[{"mine":1}]'});
      await _restore(kept, backup, modules: {});
      expect(kept.getString('tasks'), '[{"mine":1}]');

      final replaced = await _prefs({'tasks': '[{"mine":1}]'});
      await _restore(replaced, backup);
      expect(replaced.getString('tasks'), '[]');
    });

    test('settings pick up a restore without a restart', () async {
      final prefs = await _prefs({});
      final settings = SettingsState(prefs);
      expect(settings.locked.value, isFalse);

      final backup = _capture(await _prefs({'locked': true}));
      await _restore(prefs, backup);
      settings.reload();
      expect(settings.locked.value, isTrue);
    });
  });

  // Every backup restores in every later release (docs/compatibility.md).
  // Add a backup here whenever the format or a stored value changes.
  group('older backups', () {
    test('a backup from 1.3.0 restores', () async {
      const fromV130 = r'''
{
  "format": "last-launcher-backup",
  "version": 1,
  "modules": ["tasks"],
  "prefs": {
    "theme_mode": {"type": "string", "value": "dark"},
    "font": {"type": "string", "value": "mono"},
    "text_size": {"type": "double", "value": 30.0},
    "scanlines": {"type": "string", "value": "light"},
    "locked": {"type": "bool", "value": true},
    "left_panel": {"type": "string", "value": "tasks"},
    "search_prefixes": {"type": "string", "value": "[{\"trigger\":\"m \",\"name\":\"\",\"enabled\":true,\"action\":{\"type\":\"link\",\"template\":\"geo:0,0?q=%s\"}}]"},
    "pinned_apps": {"type": "string", "value": "[{\"packageName\":\"com.example.notes\",\"label\":\"Notes\"},{\"packageName\":\"com.example.mail\",\"label\":\"Mail\",\"isWorkApp\":true}]"},
    "custom_labels": {"type": "string", "value": "{\"com.example.notes|false\":\"Jot\"}"},
    "hidden_apps": {"type": "string", "value": "[\"com.example.games|false\"]"},
    "tasks": {"type": "string", "value": "[{\"id\":\"1\",\"title\":\"Buy coffee beans\",\"done\":false}]"}
  }
}
''';
      final prefs = await _prefs({});
      await _restore(prefs, Backup.decode(fromV130));

      final settings = SettingsState(prefs);
      expect(settings.themeMode.value, ThemeMode.dark);
      expect(settings.font.value, FontChoice.mono);
      expect(settings.textSize.value, 30.0);
      expect(settings.scanlines.value, ScanlineLevel.light);
      expect(settings.locked.value, isTrue);
      expect(settings.leftPanel.value.id, 'tasks');
      expect(settings.searchPrefixes.value.single.trigger, 'm ');

      final pinned = HomeState(prefs).pinnedApps;
      expect(pinned.map((p) => p.key), [
        'com.example.notes|false',
        'com.example.mail|true',
      ]);
      final task = TaskState(prefs).tasks.single;
      expect(task.title, 'Buy coffee beans');
      expect(task.indented, isFalse);
      expect(prefs.getString('custom_labels'), contains('Jot'));
      expect(
        prefs.getString('hidden_apps'),
        contains('com.example.games|false'),
      );
    });
    // Subtasks came after 1.3.1: tasks gained `indented`.
    test('a backup with subtasks restores', () async {
      const withSubtasks = r'''
{
  "format": "last-launcher-backup",
  "version": 1,
  "modules": ["tasks"],
  "prefs": {
    "label_alignment": {"type": "string", "value": "center"},
    "left_panel": {"type": "string", "value": "tasks"},
    "tasks": {"type": "string", "value": "[{\"id\":\"1\",\"title\":\"Groceries\",\"done\":false,\"indented\":false},{\"id\":\"2\",\"title\":\"Milk\",\"done\":true,\"indented\":true},{\"id\":\"3\",\"title\":\"Call the plumber\",\"done\":false,\"indented\":false}]"}
  }
}
''';
      final prefs = await _prefs({});
      await _restore(prefs, Backup.decode(withSubtasks));

      expect(SettingsState(prefs).labelAlignment.value, LabelAlignment.center);
      final tasks = TaskState(prefs).tasks;
      expect(
        [for (final t in tasks) (t.title, t.done, t.indented)],
        [
          ('Groceries', false, false),
          ('Milk', true, true),
          ('Call the plumber', false, false),
        ],
      );
    });
  });
}

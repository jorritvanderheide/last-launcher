import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/app_drawer/drawer_results.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/hints.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAppChannel extends AppChannel {
  _FakeAppChannel(this.apps, {required this.workProfile});

  final List<AppInfo> apps;
  final bool workProfile;

  @override
  Future<List<AppInfo>> getInstalledApps() async => [...apps];

  @override
  Future<bool> hasWorkProfile() async => workProfile;
}

class _Drawer {
  _Drawer(this.apps, this.settings, this.home);

  final AppListState apps;
  final SettingsState settings;
  final HomeState home;

  Map<String, SubstringHint?> hints([String query = '']) =>
      drawerResults(query, apps: apps, settings: settings, home: home).hints;
}

Future<_Drawer> _drawer(
  List<AppInfo> installed, {
  bool workProfile = false,
  Map<String, Object> stored = const {},
}) async {
  SharedPreferences.setMockInitialValues({
    'quick_launch_hints': true,
    ...stored,
  });
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsState(prefs);
  final apps = AppListState(
    _FakeAppChannel(installed, workProfile: workProfile),
    prefs,
  )..applyPrefs(settings.searchPrefs);
  await apps.loadApps();
  return _Drawer(apps, settings, HomeState(prefs));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no hints while quick launch hints are off', () async {
    final drawer = await _drawer(
      [const AppInfo(packageName: 'a', label: 'Alpha')],
      stored: {'quick_launch_hints': false},
    );
    expect(drawer.hints(), isEmpty);
    expect(drawer.hints('al'), isEmpty);
  });

  group('hints for the whole list', () {
    test('are worked out once, until something changes', () async {
      final drawer = await _drawer([
        const AppInfo(packageName: 'a', label: 'Alpha'),
        const AppInfo(packageName: 'b', label: 'Beta'),
      ]);
      final first = drawer.hints();
      expect(identical(drawer.hints(), first), isTrue);

      drawer.apps.setCustomLabel(AppInfo.keyFor('b'), 'Alphas');
      final renamed = drawer.hints();
      expect(identical(renamed, first), isFalse);
      // Every part of Alpha is in Alphas now, so nothing tells it apart.
      expect(first['a|false'], isNotNull);
      expect(renamed['a|false'], isNull);
    });

    test('survive coming back with the same apps installed', () async {
      final drawer = await _drawer([
        const AppInfo(packageName: 'a', label: 'Alpha'),
      ]);
      final first = drawer.hints();
      final revision = drawer.apps.revision;

      await drawer.apps.loadApps();

      expect(drawer.apps.revision, revision);
      expect(identical(drawer.hints(), first), isTrue);
    });
  });

  group('hints exclude hidden apps', () {
    test('hiding a duplicate-name app unblocks the hint', () async {
      final drawer = await _drawer([
        const AppInfo(packageName: 'cam.a', label: 'Camera'),
        const AppInfo(packageName: 'cam.b', label: 'Camera'),
        const AppInfo(packageName: 'other', label: 'Other'),
      ]);

      // Both visible — identical labels, no hint (collision).
      expect(drawer.hints()['cam.a|false'], isNull);

      // Hide one Camera app.
      drawer.apps.hideApp(AppInfo.keyFor('cam.b'));
      expect(drawer.hints()['cam.a|false'], isNotNull);

      // Unhide it — hint is lost again.
      drawer.apps.unhideApp(AppInfo.keyFor('cam.b'));
      expect(drawer.hints()['cam.a|false'], isNull);
    });

    test('unless a search can find them, so hints tell them apart', () async {
      final drawer = await _drawer(
        [
          const AppInfo(packageName: 'cam.a', label: 'Camera'),
          const AppInfo(packageName: 'cam.b', label: 'Camera'),
        ],
        stored: {
          'include_hidden_in_search': true,
          'hidden_apps': '["cam.b|false"]',
        },
      );
      expect(drawer.hints()['cam.a|false'], isNull);
    });
  });

  group('hints recompute on rename', () {
    test(
      'hint is still accessible after rename (compound key is stable)',
      () async {
        final drawer = await _drawer([
          const AppInfo(packageName: 'app.a', label: 'Alpha'),
          const AppInfo(packageName: 'app.b', label: 'Beta'),
          const AppInfo(packageName: 'app.c', label: 'Gamma'),
        ]);

        drawer.apps.setCustomLabel(AppInfo.keyFor('app.b'), 'Bee');

        // Compound key is stable — doesn't change when the display label changes.
        expect(drawer.hints().containsKey('app.b|false'), true);
        expect(drawer.hints()['app.b|false'], isNotNull);
      },
    );

    test(
      'renaming an app with no original-name collision updates its hint',
      () async {
        final drawer = await _drawer([
          const AppInfo(packageName: 'app.a', label: 'Alpha'),
          const AppInfo(packageName: 'app.b', label: 'Beta'),
          const AppInfo(packageName: 'app.c', label: 'Gamma'),
        ]);

        expect(drawer.hints()['app.b|false'], isNotNull);
        expect(drawer.hints()['app.b|false']!.start, 0);
        expect(drawer.hints()['app.b|false']!.length, 1);

        drawer.apps.setCustomLabel(AppInfo.keyFor('app.b'), 'Zeta');

        expect(drawer.hints()['app.b|false'], isNotNull);
        expect(drawer.hints()['app.b|false']!.start, 0);
        expect(drawer.hints()['app.b|false']!.length, 1);
      },
    );
  });

  group('hints strip the profile prefix', () {
    const proton = [
      AppInfo(packageName: 'a.a', label: 'Proton Drive', isWorkApp: false),
      AppInfo(packageName: 'a.b', label: 'Proton Mail', isWorkApp: true),
    ];

    test('dot prefix passes search term without dot to hints', () async {
      final drawer = await _drawer(proton, workProfile: true);

      // Hints before query: no prefix matching (default computeHints).
      expect(drawer.hints()['a.a|false'], isNotNull);

      // With the dot prefix, 'proton' goes to computeHintsWithQuery, so hints
      // are query-aware prefix completions. Only work apps match the dot
      // prefix.
      final hints = drawer.hints('.proton');
      // "Proton Mail" (work) is the single match, gets prefix completion.
      final hint = hints['a.b|true']!;
      final ch = 'Proton Mail'.substring(hint.start, hint.start + hint.length);
      expect(ch, 'Proton M');
      // "Proton Drive" (personal) is not in hints with dot prefix.
      expect(hints.containsKey('a.a|false'), false);
    });

    test('space prefix passes search term without space to hints', () async {
      final drawer = await _drawer(proton, workProfile: true);

      final hint = drawer.hints(' proton')['a.a|false']!;
      final ch = 'Proton Drive'.substring(hint.start, hint.start + hint.length);
      expect(ch, 'Proton D');
    });

    test('dot prefix alone gives default hints (empty search term)', () async {
      final drawer = await _drawer([
        const AppInfo(packageName: 'a.a', label: 'Foo', isWorkApp: false),
        const AppInfo(packageName: 'a.b', label: 'Bar', isWorkApp: true),
      ], workProfile: true);

      final hints = drawer.hints('.');
      // searchTerm is '' → computeHintsWithQuery falls back to computeHints.
      // Only work apps are in the matching set.
      expect(hints.containsKey('a.a|false'), false);
      expect(hints['a.b|true']!.start, 0);
      expect(hints['a.b|true']!.length, 1);
    });
  });
}

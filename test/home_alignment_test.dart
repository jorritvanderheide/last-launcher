import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/home/screens/home_screen.dart';
import 'package:last_launcher/features/modules/launcher_module.dart';
import 'package:last_launcher/features/modules/tasks/task_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:last_launcher/shared/widgets/app_label.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAppChannel extends AppChannel {
  @override
  Future<List<AppInfo>> getInstalledApps() async => [
    const AppInfo(packageName: 'org.maps', label: 'Maps'),
  ];

  @override
  Future<bool> hasWorkProfile() async => false;
}

const _statusBar = 40.0;

/// Home's pins, from the last pump.
late HomeState _home;

/// Pumps home with Maps pinned and [position] chosen, and returns where the
/// top of Maps' row ends up.
Future<double> _rowTop(WidgetTester tester, VerticalPosition position) async {
  SharedPreferences.setMockInitialValues({
    'pinned_apps': PinnedApp.encodeList([
      const PinnedApp(packageName: 'org.maps', label: 'Maps'),
    ]),
    'vertical_alignment': position.name,
  });
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsState(prefs);
  final apps = AppListState(_FakeAppChannel(), prefs);
  await apps.loadApps();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(top: _statusBar, bottom: 20),
        ),
        child: AppearanceScope(
          labelFontSize: 28,
          accentAvailable: false,
          terminalPrompt: false,
          animate: false,
          child: HomeScreen(
            homeState: _home = HomeState(prefs),
            appListState: apps,
            settingsState: settings,
            moduleDeps: ModuleDeps(
              settingsState: settings,
              appListState: apps,
              taskState: TaskState(prefs),
            ),
            onLaunch: (_, {isWorkApp = false, shortcutId}) {},
            onReorderStart: () {},
            onReorderEnd: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.getTopLeft(find.text('Maps')).dy;
}

void main() {
  testWidgets('apps sit at the top, in the middle or at the bottom', (
    tester,
  ) async {
    final height =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final top = await _rowTop(tester, VerticalPosition.top);
    final middle = await _rowTop(tester, VerticalPosition.middle);
    final bottom = await _rowTop(tester, VerticalPosition.bottom);

    expect(top, lessThan(middle));
    expect(middle, lessThan(bottom));
    expect(top, lessThan(height / 4));
    expect(bottom, greaterThan(height * 3 / 4));
  });

  testWidgets('at the top, apps stay clear of the status bar', (tester) async {
    expect(
      await _rowTop(tester, VerticalPosition.top),
      greaterThanOrEqualTo(_statusBar),
    );
  });

  testWidgets('at the top, as many apps fit as there is room below the bar', (
    tester,
  ) async {
    // Short enough that the bar costs a row: 7 rows fit in 400, 6 in 360.
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final height =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    await _rowTop(tester, VerticalPosition.top);
    final fit = ((height - _statusBar) / AppLabel.itemHeightFor(28))
        .floor()
        .clamp(1, 10);
    expect(fit, 6);
    expect(_home.maxPinnedApps, fit);
  });
}

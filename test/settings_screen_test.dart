import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/modules/launcher_module.dart';
import 'package:last_launcher/features/modules/tasks/task_state.dart';
import 'package:last_launcher/features/settings/screens/settings_screen.dart';
import 'package:last_launcher/features/settings/screens/task_settings_screen.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/l10n/app_localizations_en.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:last_launcher/shared/widgets/fade_overflow.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAppChannel extends AppChannel {
  _FakeAppChannel({required this.isDefault, required this.workProfile});

  final bool isDefault;
  final bool workProfile;

  /// What the file picker hands back when opening a backup.
  String? backupToOpen;

  /// What was last written through the file picker.
  String? savedBackup;

  @override
  Future<bool> saveBackup(String fileName, String content) async {
    savedBackup = content;
    return true;
  }

  @override
  Future<String?> openBackup() async => backupToOpen;

  @override
  Future<bool> isDefaultLauncher() async => isDefault;

  @override
  Future<List<AppInfo>> getInstalledApps() async => const [];

  @override
  Future<bool> hasWorkProfile() async => workProfile;
}

final l10n = AppLocalizationsEn();

late _FakeAppChannel _channel;

Future<SettingsState> _pumpSettings(
  WidgetTester tester, {
  Map<String, Object> stored = const {},
  bool isDefault = true,
  bool workProfile = false,
  bool accentAvailable = false,
}) async {
  // Tall enough that every row of the longest page is built.
  await tester.binding.setSurfaceSize(const Size(800, 2000));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  final channel = _channel = _FakeAppChannel(
    isDefault: isDefault,
    workProfile: workProfile,
  );
  final settings = SettingsState(prefs);
  final appList = AppListState(channel, prefs);
  await appList.loadApps();

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AppearanceScope(
        labelFontSize: 28,
        accentAvailable: accentAvailable,
        terminalPrompt: false,
        animate: true,
        child: child!,
      ),
      home: SettingsScreen(
        settingsState: settings,
        appListState: appList,
        homeState: HomeState(prefs),
        appChannel: channel,
        moduleDeps: ModuleDeps(
          settingsState: settings,
          appListState: appList,
          taskState: TaskState(prefs),
        ),
        onRestored: settings.reload,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

SwitchListTile _switch(WidgetTester tester, String title) =>
    tester.widget(find.widgetWithText(SwitchListTile, title));

void main() {
  testWidgets('App drawer only mentions hidden apps when there are some', (
    tester,
  ) async {
    await _pumpSettings(tester);
    expect(find.text(l10n.hiddenAppsNone), findsNothing);

    // A pinned app is left out of the drawer too.
    await _pumpSettings(
      tester,
      stored: {
        'pinned_apps': PinnedApp.encodeList([
          const PinnedApp(packageName: 'org.maps', label: 'Maps'),
        ]),
      },
    );
    expect(find.text(l10n.hiddenAppsCount(1)), findsOneWidget);
  });

  testWidgets('root lists the categories that apply', (tester) async {
    await _pumpSettings(tester);

    expect(find.text(l10n.sectionAppearance), findsOneWidget);
    expect(find.text(l10n.sectionHome), findsOneWidget);
    expect(find.text(l10n.sectionAppDrawer), findsOneWidget);
    expect(find.text(l10n.setAsDefault), findsNothing);
    expect(find.text(l10n.sectionWork), findsNothing);
    expect(find.text(l10n.sectionTasks), findsNothing);
  });

  testWidgets('root offers to become the default launcher', (tester) async {
    await _pumpSettings(tester, isDefault: false);
    expect(find.text(l10n.setAsDefault), findsOneWidget);
  });

  testWidgets('root shows work settings only with a work profile', (
    tester,
  ) async {
    await _pumpSettings(tester, workProfile: true);
    expect(find.text(l10n.sectionWork), findsOneWidget);
  });

  testWidgets('module rows sit right under Home', (tester) async {
    final settings = await _pumpSettings(tester);
    settings.setLeftPanel(ModuleKind.tasks);
    await tester.pumpAndSettle();

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(l10n.sectionHome), lessThan(top(l10n.sectionTasks)));
    expect(top(l10n.sectionTasks), lessThan(top(l10n.sectionAppDrawer)));

    // Indented under Home, and saying which side the module is on.
    double left(String text) => tester.getTopLeft(find.text(text)).dx;
    expect(left(l10n.sectionTasks), greaterThan(left(l10n.sectionHome)));
    expect(find.text(l10n.leftOfHome), findsOneWidget);
  });

  testWidgets('a module on both sides says so', (tester) async {
    final settings = await _pumpSettings(tester);
    settings.setLeftPanel(ModuleKind.launchApp);
    settings.setRightPanel(ModuleKind.launchApp);
    await tester.pumpAndSettle();
    expect(
      find.text('${l10n.leftOfHome} · ${l10n.rightOfHome}'),
      findsOneWidget,
    );
  });

  testWidgets('a module on either side gets its settings row', (tester) async {
    final settings = await _pumpSettings(tester);
    settings.setRightPanel(ModuleKind.tasks);
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.sectionTasks));
    await tester.pumpAndSettle();
    expect(find.byType(TaskSettingsScreen), findsOneWidget);
  });

  testWidgets(
    'deleting done tasks everywhere is only there for a synced list',
    (tester) async {
      final settings = await _pumpSettings(
        tester,
        stored: {'left_panel': 'tasks'},
      );
      await tester.tap(find.text(l10n.sectionTasks));
      await tester.pumpAndSettle();
      expect(find.text(l10n.taskSourceTitle), findsOneWidget);
      expect(find.text(l10n.taskSourcePhone), findsOneWidget);
      expect(find.text(l10n.deleteSyncedDone), findsNothing);

      settings.taskSource.value = 'org.tasks.opentasks/7';
      await tester.pumpAndSettle();
      expect(find.text(l10n.deleteSyncedDone), findsOneWidget);
      expect(find.text('Tasks.org'), findsOneWidget);
    },
  );

  testWidgets('drawer mode decides which search rows apply', (tester) async {
    final settings = await _pumpSettings(tester);
    settings.extraChar.value = true;
    await tester.tap(find.text(l10n.sectionAppDrawer));
    await tester.pumpAndSettle();
    expect(find.text(l10n.drawerModeList), findsOneWidget);
    expect(_switch(tester, l10n.extraChar).value, isTrue);

    await tester.tap(find.text(l10n.drawerMode));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.searchOnlyMode).last);
    await tester.pumpAndSettle();

    // Search-only takes over these, so they're gone, not greyed out.
    expect(settings.searchOnly.value, isTrue);
    expect(find.text(l10n.autoShowKeyboard), findsNothing);
    expect(find.text(l10n.autoLaunchOnMatch), findsNothing);
    expect(find.text(l10n.quickLaunchHints), findsNothing);
    // Extra character still applies, and can still be changed.
    final extraChar = _switch(tester, l10n.extraChar);
    expect(extraChar.value, isTrue);
    expect(extraChar.onChanged, isNotNull);
    expect(find.text(l10n.includeHiddenInSearch), findsOneWidget);

    await tester.tap(find.text(l10n.drawerMode));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.drawerModeList).last);
    await tester.pumpAndSettle();

    expect(settings.searchOnly.value, isFalse);
    expect(find.text(l10n.quickLaunchHints), findsOneWidget);
    expect(_switch(tester, l10n.extraChar).value, isTrue);
  });

  testWidgets('quick-launch options wait for auto-launch', (tester) async {
    final settings = await _pumpSettings(tester);
    settings.extraChar.value = true;
    await tester.tap(find.text(l10n.sectionAppDrawer));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.autoLaunchOnMatch));
    await tester.pumpAndSettle();

    final extraChar = _switch(tester, l10n.extraChar);
    expect(extraChar.onChanged, isNull);
    expect(extraChar.value, isFalse);
    expect(settings.extraChar.value, isTrue);
  });

  testWidgets('appearance presets and custom looks', (tester) async {
    final settings = await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.themeStyleTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.themeExtra).last);
    await tester.pumpAndSettle();
    expect(settings.preset, ThemePreset.extra);
    expect(settings.themeMode.value, ThemeMode.dark);

    await tester.tap(find.text(l10n.glow));
    await tester.pumpAndSettle();
    expect(settings.glow.value, isFalse);
    expect(find.text(l10n.themeStyleCustom), findsOneWidget);
  });

  testWidgets('text size slider stores the size when let go', (tester) async {
    final settings = await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Slider), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(settings.textSize.value, SettingsState.textSizeMin);
    expect(find.text('18'), findsOneWidget);
  });

  testWidgets('accent row only where the system has an accent', (tester) async {
    await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();
    expect(find.text(l10n.accentColor), findsNothing);
  });

  testWidgets('accent row toggles the setting', (tester) async {
    final settings = await _pumpSettings(tester, accentAvailable: true);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.accentColor));
    await tester.pumpAndSettle();
    expect(settings.accentColor.value, isTrue);
  });

  group('backup', () {
    Future<void> openBackupPage(WidgetTester tester) async {
      await tester.tap(find.text(l10n.backupTitle));
      await tester.pumpAndSettle();
    }

    testWidgets('restore replaces settings without a restart', (tester) async {
      final settings = await _pumpSettings(tester);
      _channel.backupToOpen = jsonEncode({
        'format': 'last-launcher-backup',
        'version': 1,
        'modules': [],
        'prefs': {
          'locked': {'type': 'bool', 'value': true},
        },
      });
      await openBackupPage(tester);

      await tester.tap(find.text(l10n.backupRestore));
      await tester.pumpAndSettle();
      expect(find.text(l10n.backupRestoreConfirm), findsOneWidget);
      await tester.tap(find.text(l10n.backupRestoreAction));
      await tester.pumpAndSettle();

      expect(settings.locked.value, isTrue);
      expect(find.text(l10n.backupRestored), findsOneWidget);
    });

    testWidgets('restore refuses a file that is not a backup', (tester) async {
      final settings = await _pumpSettings(tester);
      _channel.backupToOpen = '{"hello": "world"}';
      await openBackupPage(tester);

      await tester.tap(find.text(l10n.backupRestore));
      await tester.pumpAndSettle();
      expect(find.text(l10n.backupInvalid), findsOneWidget);
      expect(settings.locked.value, isFalse);
    });

    testWidgets('export can leave the tasks out', (tester) async {
      await _pumpSettings(tester, stored: {'locked': true, 'tasks': '[]'});
      await openBackupPage(tester);

      await tester.tap(find.text(l10n.backupExport));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckboxListTile, l10n.sectionTasks),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.backupExportAction));
      await tester.pumpAndSettle();

      final saved = jsonDecode(_channel.savedBackup!) as Map<String, Object?>;
      final prefs = saved['prefs']! as Map<String, Object?>;
      expect(prefs.containsKey('locked'), isTrue);
      expect(prefs.containsKey('tasks'), isFalse);
      expect(find.text(l10n.backupSaved), findsOneWidget);
    });
  });

  testWidgets('first row of a page sits below the top fade', (tester) async {
    await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionHome));
    await tester.pumpAndSettle();

    final list = tester.getTopLeft(find.byType(ListView)).dy;
    final firstRow = tester.getTopLeft(
      find.widgetWithText(SwitchListTile, l10n.lockLayout),
    );
    expect(firstRow.dy - list, greaterThanOrEqualTo(FadeOverflow.defaultSize));
  });

  testWidgets('on a page mixing icons and settings, titles line up', (
    tester,
  ) async {
    await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppDrawer));
    await tester.pumpAndSettle();

    double left(String text) => tester.getTopLeft(find.text(text)).dx;
    final withIcon = left(l10n.hiddenApps);
    expect(left(l10n.hidePinnedApps), withIcon);
    expect(left(l10n.drawerMode), withIcon);
    expect(left(l10n.sectionSearch), withIcon);
  });

  testWidgets('animations are off and dimmed with nothing to animate', (
    tester,
  ) async {
    await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();
    final animations = _switch(tester, l10n.animations);
    expect(animations.value, isFalse);
    expect(animations.onChanged, isNull);
  });

  testWidgets('settings that hold a value have no icon', (tester) async {
    await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, l10n.themeStyleTitle),
        matching: find.byType(Icon),
      ),
      findsNothing,
    );
  });

  testWidgets('home page picks a module by id', (tester) async {
    final settings = await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionHome));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.leftOfHome));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.sectionTasks).last);
    await tester.pumpAndSettle();

    expect(settings.leftPanel.value, ModuleKind.tasks);
  });

  testWidgets('alignment is a home setting, not an appearance one', (
    tester,
  ) async {
    final settings = await _pumpSettings(tester);
    await tester.tap(find.text(l10n.sectionAppearance));
    await tester.pumpAndSettle();
    expect(find.text(l10n.alignmentTitle), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.sectionHome));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.alignmentTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.alignRight).last);
    await tester.pumpAndSettle();

    expect(settings.labelAlignment.value, LabelAlignment.right);
  });
}

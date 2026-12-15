import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/home/screens/launcher_shell.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/l10n/app_localizations_en.dart';
import 'package:last_launcher/launcher.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

final l10n = AppLocalizationsEn();

/// A phone where opening an app works, or doesn't.
class _Phone extends AppChannel {
  _Phone({required this.opens});

  final bool opens;
  final launched = <String>[];

  @override
  Future<List<AppInfo>> getInstalledApps() async => [
    const AppInfo(packageName: 'org.maps', label: 'Maps'),
  ];

  @override
  Future<bool> hasWorkProfile() async => false;

  @override
  Future<bool> consumePendingOpenSettings() async => false;

  @override
  Future<bool> launchApp(
    String packageName, {
    bool isWorkApp = false,
    String? shortcutId,
  }) async {
    launched.add(packageName);
    return opens;
  }
}

Future<_Phone> _pumpHome(WidgetTester tester, {required bool opens}) async {
  SharedPreferences.setMockInitialValues({
    'pinned_apps': PinnedApp.encodeList([
      const PinnedApp(packageName: 'org.maps', label: 'Maps'),
    ]),
    'custom_labels': jsonEncode({'org.maps|false': 'Directions'}),
  });
  final phone = _Phone(opens: opens);
  final launcher = Launcher(
    prefs: await SharedPreferences.getInstance(),
    appChannel: phone,
  );
  await launcher.start();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppearanceScope(
        labelFontSize: 28,
        accentAvailable: false,
        terminalPrompt: false,
        animate: false,
        child: LauncherShell(
          appChannel: phone,
          homeState: launcher.homeState,
          appListState: launcher.appListState,
          settingsState: launcher.settingsState,
          taskState: launcher.taskState,
          onRestored: launcher.restored,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return phone;
}

void main() {
  testWidgets('an app that can\'t be opened says so, by its name', (
    tester,
  ) async {
    final phone = await _pumpHome(tester, opens: false);

    await tester.tap(find.text('Directions'));
    await tester.pumpAndSettle();

    expect(phone.launched, ['org.maps']);
    expect(find.text(l10n.launchFailed('Directions')), findsOneWidget);
  });

  testWidgets('an app that opens says nothing', (tester) async {
    final phone = await _pumpHome(tester, opens: true);

    await tester.tap(find.text('Directions'));
    await tester.pumpAndSettle();

    expect(phone.launched, ['org.maps']);
    expect(find.byType(SnackBar), findsNothing);
  });
}

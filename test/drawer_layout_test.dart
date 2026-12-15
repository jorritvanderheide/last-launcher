import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/app_drawer/widgets/app_drawer_sheet.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/shared/widgets/fade_overflow.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAppChannel extends AppChannel {
  _FakeAppChannel(this.extra);

  final int extra;

  @override
  Future<List<AppInfo>> getInstalledApps() async => [
    for (var i = 0; i < extra; i++)
      AppInfo(packageName: 'org.app$i', label: 'App $i'),
    const AppInfo(packageName: 'org.maps', label: 'Maps'),
    const AppInfo(packageName: 'org.mail', label: 'Mail'),
    const AppInfo(packageName: 'org.notes', label: 'Notes'),
  ];

  @override
  Future<bool> hasWorkProfile() async => false;
}

const _screen = Size(400, 800);

/// What the drawer tells the shell about its list, for closing it.
late ValueNotifier<bool> _atTop;

/// How high the keyboard is, to bring it up mid-test.
final _keyboard = ValueNotifier<double>(0);

/// Pumps the drawer, open, with [keyboard] high a keyboard over it.
Future<void> _pump(
  WidgetTester tester, {
  bool? atBottom,
  double keyboard = 0,
  double? sheetHeight,
  int extraApps = 0,
}) async {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'auto_keyboard': false,
    'search_at_bottom': ?atBottom,
  });
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsState(prefs);
  final apps = AppListState(_FakeAppChannel(extraApps), prefs)
    ..applyPrefs(settings.searchPrefs);
  await apps.loadApps();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // As in the shell: nothing between the drawer and the keyboard.
      builder: (context, child) => ValueListenableBuilder(
        valueListenable: _keyboard..value = keyboard,
        builder: (context, height, _) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(viewInsets: EdgeInsets.only(bottom: height)),
          child: child!,
        ),
      ),
      home: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: sheetHeight ?? _screen.height,
          child: Material(
            child: AppDrawerSheet(
              appListState: apps,
              homeState: HomeState(prefs),
              settingsState: settings,
              isOpen: true,
              isAtTop: _atTop = ValueNotifier(true),
              onLaunch: (_, {isWorkApp = false, shortcutId}) {},
              onOpenAppInfo: (_) {},
              onRemoveShortcut: (_) {},
              onRunAction: (_) {},
              onCloseDrawer: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Rect _field(WidgetTester tester) => tester.getRect(find.byType(TextField));

void main() {
  testWidgets('the search field is at the bottom by default', (tester) async {
    await _pump(tester);
    expect(_field(tester).bottom, greaterThan(_screen.height * 0.9));
    // The apps are above it.
    expect(
      tester.getRect(find.text('Maps')).bottom,
      lessThan(_field(tester).top),
    );
  });

  testWidgets('it rides on the keyboard', (tester) async {
    await _pump(tester, keyboard: 300);
    expect(_field(tester).bottom, lessThanOrEqualTo(_screen.height - 300));
    expect(_field(tester).bottom, greaterThan(_screen.height - 300 - 40));
  });

  testWidgets('the list runs up from it, first app nearest', (tester) async {
    await _pump(tester, extraApps: 40);
    final field = _field(tester);
    final first = tester.getRect(find.text('App 0'));
    expect(first.bottom, lessThan(field.top));
    expect(first.bottom, closeTo(field.top, 60));
    expect(tester.getRect(find.text('App 1')).bottom, lessThan(first.top + 1));
    // The end of the list is off the top, out of sight.
    expect(find.text('Notes'), findsNothing);
  });

  testWidgets('the best match sits right above it', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'ma');
    await tester.pump();
    final mail = tester.getRect(find.text('Mail'));
    final maps = tester.getRect(find.text('Maps'));
    expect(mail.bottom, closeTo(_field(tester).top, 60));
    expect(maps.bottom, lessThan(mail.top + 1));
  });

  testWidgets('no results lines up on the left, clear of the fade', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    final text = tester.getRect(find.text('No results'));
    expect(text.left, 20);
    expect(
      text.bottom,
      lessThanOrEqualTo(_field(tester).top - 8 - FadeOverflow.defaultSize),
    );
  });

  testWidgets('a pull that starts on the field may close the drawer', (
    tester,
  ) async {
    await _pump(tester, extraApps: 40);
    // A long list at its start, next to the field: pulling down scrolls it.
    expect(_atTop.value, isFalse);
    final gesture = await tester.startGesture(_field(tester).center);
    expect(_atTop.value, isTrue);
    await gesture.up();
    await tester.pump();
    expect(_atTop.value, isFalse);
  });

  testWidgets('a barely open drawer shows its bottom, cut off', (tester) async {
    await _pump(tester, sheetHeight: 60);
    expect(tester.takeException(), isNull);
    expect(_field(tester).bottom, lessThanOrEqualTo(_screen.height));
  });

  testWidgets('a list narrowed back to its top can be swiped closed again', (
    tester,
  ) async {
    await _pump(tester, extraApps: 40);
    // The list runs upwards, so pulling down scrolls it.
    await tester.drag(find.text('App 0'), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(_atTop.value, isFalse);

    await tester.enterText(find.byType(TextField), 'map');
    await tester.pumpAndSettle();
    expect(_atTop.value, isTrue);
  });

  testWidgets('a list the keyboard makes too long scrolls before it closes', (
    tester,
  ) async {
    // Nine rows fit the whole screen, but not what the keyboard leaves.
    await _pump(tester, extraApps: 6);
    expect(_atTop.value, isTrue);

    _keyboard.value = 300;
    await tester.pumpAndSettle();
    expect(_atTop.value, isFalse);
  });

  testWidgets('with Search at the bottom off, it is at the top', (
    tester,
  ) async {
    await _pump(tester, atBottom: false, keyboard: 300);
    expect(_field(tester).top, lessThan(100));
  });
}

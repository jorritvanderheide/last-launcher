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
  // Most of these are about the field at the bottom; null stores nothing.
  bool? atBottom = true,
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
  testWidgets('with Search at the bottom on, the field is at the bottom', (
    tester,
  ) async {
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

  testWidgets('a long list reads from the top, A first', (tester) async {
    await _pump(tester, extraApps: 40);
    expect(
      tester.getRect(find.text('App 0')).top,
      lessThan(_screen.height / 4),
    );
    expect(
      tester.getRect(find.text('App 1')).top,
      greaterThan(tester.getRect(find.text('App 0')).top),
    );
    // So a pull down at the top closes the drawer.
    expect(_atTop.value, isTrue);
  });

  testWidgets('search results sit right above it', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'ma');
    await tester.pump();
    // A short list sits right above the field, still in order.
    final mail = tester.getRect(find.text('Mail'));
    final maps = tester.getRect(find.text('Maps'));
    expect(maps.bottom, closeTo(_field(tester).top, 60));
    expect(mail.bottom, lessThan(maps.top + 1));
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

  testWidgets('a pull on the field closes the drawer, even scrolled', (
    tester,
  ) async {
    await _pump(tester, extraApps: 40);
    // Scrolled down, a pull on the list scrolls it back.
    await tester.drag(find.text('App 0'), const Offset(0, -300));
    await tester.pumpAndSettle();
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
    await tester.drag(find.text('App 0'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(_atTop.value, isFalse);

    await tester.enterText(find.byType(TextField), 'map');
    await tester.pumpAndSettle();
    expect(_atTop.value, isTrue);
  });

  testWidgets('a list that fits without the keyboard holds still when swiped', (
    tester,
  ) async {
    // Nine rows: too many with the keyboard up, few enough without it.
    await _pump(tester, atBottom: true, extraApps: 6, keyboard: 300);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    bool focused() => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;
    expect(focused(), isTrue);
    final before = tester.getRect(find.text('App 0')).top;

    // The swipe only sends the keyboard away; the list doesn't scroll.
    await tester.drag(find.text('App 0'), const Offset(0, -60));
    await tester.pump();
    expect(focused(), isFalse);
    expect(tester.getRect(find.text('App 0')).top, closeTo(before, 1));

    // The keyboard goes, and the field drops onto the navigation bar.
    _keyboard.value = 0;
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('App 0')).top, closeTo(before, 1));
  });

  testWidgets('tapping the field after that moves nothing either', (
    tester,
  ) async {
    await _pump(tester, atBottom: true, extraApps: 6, keyboard: 300);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.drag(find.text('App 0'), const Offset(0, -60));
    await tester.pump();
    _keyboard.value = 0;
    await tester.pumpAndSettle();
    final before = tester.getRect(find.text('App 0')).top;

    // Focus comes first; the keyboard rises over a few frames after.
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.getRect(find.text('App 0')).top, closeTo(before, 1));
    for (var height = 30.0; height <= 300; height += 30) {
      _keyboard.value = height;
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getRect(find.text('App 0')).top, closeTo(before, 1));
    }
  });

  testWidgets('a list scrolled into the keyboard'
      's room keeps it as it comes back', (tester) async {
    // Sixteen rows: too many even without the keyboard.
    await _pump(tester, atBottom: true, extraApps: 13, keyboard: 300);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.drag(find.text('App 0'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    _keyboard.value = 0;
    await tester.pumpAndSettle();
    final before = tester.getRect(find.text('Notes')).top;

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.getRect(find.text('Notes')).top, closeTo(before, 1));
  });

  testWidgets('the search field is at the top by default', (tester) async {
    await _pump(tester, atBottom: null, keyboard: 300);
    expect(_field(tester).top, lessThan(100));
  });
}

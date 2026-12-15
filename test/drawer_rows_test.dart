import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/app_drawer/widgets/app_drawer_sheet.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/l10n/app_localizations_en.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/data/models.dart';
import 'package:last_launcher/shared/widgets/app_label.dart';
import 'package:shared_preferences/shared_preferences.dart';

// What the drawer shows for a query: each row's name, its underlined hint
// and its opacity, in order. Pinned down so the search can be rebuilt
// underneath without anything on screen changing.

class _FakeAppChannel extends AppChannel {
  @override
  // A list that can be sorted, as the real channel returns.
  Future<List<AppInfo>> getInstalledApps() async => [..._installed];

  @override
  Future<bool> hasWorkProfile() async => true;
}

const _installed = [
  AppInfo(packageName: 'com.whatsapp', label: 'WhatsApp'),
  AppInfo(packageName: 'com.wa.business', label: 'WhatsApp Business'),
  AppInfo(packageName: 'org.cafe', label: 'Café Noir'),
  AppInfo(packageName: 'com.k9', label: 'K-9 Mail'),
  AppInfo(packageName: 'com.camera', label: 'Camera'),
  AppInfo(packageName: 'com.calc', label: 'Calculator'),
  AppInfo(packageName: 'com.clock', label: 'Clock'),
  AppInfo(packageName: 'com.proton', label: 'Proton Mail'),
  AppInfo(packageName: 'com.proton', label: 'Proton Mail', isWorkApp: true),
  AppInfo(packageName: 'com.maps', label: 'Maps', isWorkApp: true),
];

const _queries = [
  '',
  'm',
  'ma',
  'mai',
  'cam',
  'pho',
  'cafe',
  'k9',
  'k-9',
  'what',
  'wb',
  'busi',
  '.',
  '.pro',
  ' pro',
  'calc',
  'clo',
  'zzz',
];

/// Each query's rows, as "name [hint start+length] opacity", and what was
/// launched along the way.
Future<Map<String, Object>> _snapshot(
  WidgetTester tester,
  Map<String, Object> settings,
) async {
  SharedPreferences.setMockInitialValues({
    'custom_labels': jsonEncode({'com.camera|false': 'Photo'}),
    'hidden_apps': jsonEncode(['com.calc|false']),
    'pinned_apps': PinnedApp.encodeList([
      const PinnedApp(packageName: 'com.clock', label: 'Clock'),
    ]),
    'auto_keyboard': false,
    ...settings,
  });
  final prefs = await SharedPreferences.getInstance();
  final settingsState = SettingsState(prefs);
  final apps = AppListState(_FakeAppChannel(), prefs)
    ..applyPrefs(settingsState.searchPrefs);
  await apps.loadApps();
  final launched = <String>[];

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: AppDrawerSheet(
          appListState: apps,
          homeState: HomeState(prefs),
          settingsState: settingsState,
          isOpen: true,
          isAtTop: ValueNotifier(true),
          onLaunch: (package, {isWorkApp = false, shortcutId}) =>
              launched.add('$package${isWorkApp ? ' (work)' : ''}'),
          onOpenAppInfo: (_) {},
          onRemoveShortcut: (_) {},
          onRunAction: (_) {},
          onCloseDrawer: () {},
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));

  final rows = <String, Object>{};
  for (final query in _queries) {
    await tester.enterText(find.byType(TextField), query);
    await tester.pump();
    rows[query] = [
      for (final row in tester.widgetList<AppLabel>(find.byType(AppLabel)))
        [
          row.label,
          if (row.hint case final hint?) '[${hint.start}+${hint.length}]',
          row.opacity.toStringAsFixed(1),
        ].join(' '),
      if (find.text(AppLocalizationsEn().noResults).evaluate().isNotEmpty)
        '(no results)',
    ];
  }
  rows['launched'] = launched;
  return rows;
}

void main() {
  final scenarios = <String, Map<String, Object>>{
    'defaults': {},
    'quick launch hints': {'quick_launch_hints': true},
    'hints, extra character': {'quick_launch_hints': true, 'extra_char': true},
    'hidden included, pinned shown, own names only': {
      'quick_launch_hints': true,
      'include_hidden_in_search': true,
      'hide_pinned_from_drawer': false,
      'match_original_name': false,
    },
    'no auto-launch': {'auto_launch': false},
    'work apps only': {
      'quick_launch_hints': true,
      'hide_personal_when_work_active': true,
    },
  };

  for (final MapEntry(key: name, value: settings) in scenarios.entries) {
    testWidgets('the drawer shows the same rows: $name', (tester) async {
      final actual = await _snapshot(tester, settings);
      expect(jsonEncode(actual), jsonEncode(_expected[name]));
    });
  }
}

const _expected = <String, Map<String, Object>>{
  'defaults': {
    '': [
      'Café Noir 1.0',
      'K-9 Mail 1.0',
      'Maps 1.0',
      'Photo 1.0',
      'Proton Mail 1.0',
      'Proton Mail 1.0',
      'WhatsApp 1.0',
      'WhatsApp Business 1.0',
    ],
    'm': [
      'Maps 1.0',
      'Camera 1.0',
      'K-9 Mail 1.0',
      'Proton Mail 1.0',
      'Proton Mail 1.0',
    ],
    'ma': ['Maps 1.0', 'K-9 Mail 1.0', 'Proton Mail 1.0', 'Proton Mail 1.0'],
    'mai': ['K-9 Mail 1.0', 'Proton Mail 1.0', 'Proton Mail 1.0'],
    'cam': ['Camera 1.0'],
    'pho': ['Photo 1.0'],
    'cafe': ['Café Noir 1.0'],
    'k9': ['K-9 Mail 1.0'],
    'k-9': ['K-9 Mail 1.0'],
    'what': ['WhatsApp 1.0', 'WhatsApp Business 1.0'],
    'wb': ['(no results)'],
    'busi': ['WhatsApp Business 1.0'],
    '.': ['Maps 1.0', 'Proton Mail 1.0'],
    '.pro': ['Proton Mail 1.0'],
    ' pro': ['Proton Mail 1.0'],
    'calc': ['(no results)'],
    'clo': ['(no results)'],
    'zzz': ['(no results)'],
    'launched': [
      'com.camera',
      'com.camera',
      'org.cafe',
      'com.k9',
      'com.k9',
      'com.wa.business',
      'com.proton (work)',
      'com.proton',
    ],
  },
  'quick launch hints': {
    '': [
      'Café Noir [2+1] 1.0',
      'K-9 Mail [2+1] 1.0',
      'Maps [2+2] 1.0',
      'Photo [0+2] 1.0',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
      'WhatsApp 0.6',
      'WhatsApp Business [9+1] 1.0',
    ],
    'm': [
      'Camera [2+2] 1.0',
      'Maps [0+3] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'ma': [
      'Maps [0+3] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'mai': ['K-9 Mail 0.6', 'Proton Mail 0.6', 'Proton Mail 0.6'],
    'cam': ['Camera [0+4] 1.0'],
    'pho': ['Photo [0+4] 1.0'],
    'cafe': ['Café Noir [0+6] 1.0'],
    'k9': ['K-9 Mail [0+4] 1.0'],
    'k-9': ['K-9 Mail [0+5] 1.0'],
    'what': ['WhatsApp Business [0+9] 1.0', 'WhatsApp 0.6'],
    'wb': ['(no results)'],
    'busi': ['WhatsApp Business [9+4] 1.0'],
    '.': ['Maps [3+1] 1.0', 'Proton Mail [1+1] 1.0'],
    '.pro': ['Proton Mail [0+4] 1.0'],
    ' pro': ['Proton Mail [0+4] 1.0'],
    'calc': ['(no results)'],
    'clo': ['(no results)'],
    'zzz': ['(no results)'],
    'launched': [
      'com.camera',
      'com.camera',
      'org.cafe',
      'com.k9',
      'com.k9',
      'com.wa.business',
      'com.proton (work)',
      'com.proton',
    ],
  },
  'hints, extra character': {
    '': [
      'Café Noir [2+2] 1.0',
      'K-9 Mail [2+2] 1.0',
      'Maps [2+2] 1.0',
      'Photo [0+3] 1.0',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
      'WhatsApp 0.6',
      'WhatsApp Business [9+2] 1.0',
    ],
    'm': [
      'Camera [2+3] 1.0',
      'Maps [0+4] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'ma': [
      'Maps [0+4] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'mai': ['K-9 Mail 0.6', 'Proton Mail 0.6', 'Proton Mail 0.6'],
    'cam': ['Camera [0+4] 1.0'],
    'pho': ['Photo [0+4] 1.0'],
    'cafe': ['Café Noir [0+5] 1.0'],
    'k9': ['K-9 Mail [0+3] 1.0'],
    'k-9': ['K-9 Mail [0+3] 1.0'],
    'what': ['WhatsApp Business [0+10] 1.0', 'WhatsApp 0.6'],
    'wb': ['(no results)'],
    'busi': ['WhatsApp Business [9+5] 1.0'],
    '.': ['Maps [3+1] 1.0', 'Proton Mail [1+2] 1.0'],
    '.pro': ['Proton Mail [0+4] 1.0'],
    ' pro': ['Proton Mail [0+4] 1.0'],
    'calc': ['(no results)'],
    'clo': ['(no results)'],
    'zzz': ['(no results)'],
    'launched': ['com.camera', 'com.k9'],
  },
  'hidden included, pinned shown, own names only': {
    '': [
      'Café Noir [2+1] 1.0',
      'Clock [0+2] 1.0',
      'K-9 Mail [2+1] 1.0',
      'Maps [2+2] 1.0',
      'Photo [0+2] 1.0',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
      'WhatsApp 0.6',
      'WhatsApp Business [9+1] 1.0',
    ],
    'm': [
      'Maps [0+3] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'ma': [
      'Maps [0+3] 1.0',
      'K-9 Mail 0.6',
      'Proton Mail 0.6',
      'Proton Mail 0.6',
    ],
    'mai': ['K-9 Mail 0.6', 'Proton Mail 0.6', 'Proton Mail 0.6'],
    'cam': ['(no results)'],
    'pho': ['Photo [0+4] 1.0'],
    'cafe': ['Café Noir [0+6] 1.0'],
    'k9': ['K-9 Mail [0+4] 1.0'],
    'k-9': ['K-9 Mail [0+5] 1.0'],
    'what': ['WhatsApp Business [0+9] 1.0', 'WhatsApp 0.6'],
    'wb': ['(no results)'],
    'busi': ['WhatsApp Business [9+4] 1.0'],
    '.': ['Maps [3+1] 1.0', 'Proton Mail [1+1] 1.0'],
    '.pro': ['Proton Mail [0+4] 1.0'],
    ' pro': ['Proton Mail [0+4] 1.0'],
    'calc': ['Calculator [0+5] 0.6'],
    'clo': ['Clock [0+4] 1.0'],
    'zzz': ['(no results)'],
    'launched': [
      'com.camera',
      'org.cafe',
      'com.k9',
      'com.k9',
      'com.wa.business',
      'com.proton (work)',
      'com.proton',
      'com.calc',
      'com.clock',
    ],
  },
  'no auto-launch': {
    '': [
      'Café Noir 1.0',
      'K-9 Mail 1.0',
      'Maps 1.0',
      'Photo 1.0',
      'Proton Mail 1.0',
      'Proton Mail 1.0',
      'WhatsApp 1.0',
      'WhatsApp Business 1.0',
    ],
    'm': [
      'Maps 1.0',
      'Camera 1.0',
      'K-9 Mail 1.0',
      'Proton Mail 1.0',
      'Proton Mail 1.0',
    ],
    'ma': ['Maps 1.0', 'K-9 Mail 1.0', 'Proton Mail 1.0', 'Proton Mail 1.0'],
    'mai': ['K-9 Mail 1.0', 'Proton Mail 1.0', 'Proton Mail 1.0'],
    'cam': ['Camera 1.0'],
    'pho': ['Photo 1.0'],
    'cafe': ['Café Noir 1.0'],
    'k9': ['K-9 Mail 1.0'],
    'k-9': ['K-9 Mail 1.0'],
    'what': ['WhatsApp 1.0', 'WhatsApp Business 1.0'],
    'wb': ['(no results)'],
    'busi': ['WhatsApp Business 1.0'],
    '.': ['Maps 1.0', 'Proton Mail 1.0'],
    '.pro': ['Proton Mail 1.0'],
    ' pro': ['Proton Mail 1.0'],
    'calc': ['(no results)'],
    'clo': ['(no results)'],
    'zzz': ['(no results)'],
    'launched': [],
  },
  'work apps only': {
    '': ['Maps [3+1] 1.0', 'Proton Mail [1+1] 1.0'],
    'm': ['Maps [0+3] 1.0', 'Proton Mail [7+3] 1.0'],
    'ma': ['Maps [0+3] 1.0', 'Proton Mail [7+3] 1.0'],
    'mai': ['Proton Mail [7+3] 1.0'],
    'cam': ['(no results)'],
    'pho': ['(no results)'],
    'cafe': ['(no results)'],
    'k9': ['(no results)'],
    'k-9': ['(no results)'],
    'what': ['(no results)'],
    'wb': ['(no results)'],
    'busi': ['(no results)'],
    '.': ['(no results)'],
    '.pro': ['(no results)'],
    ' pro': ['(no results)'],
    'calc': ['(no results)'],
    'clo': ['(no results)'],
    'zzz': ['(no results)'],
    'launched': ['com.proton (work)'],
  },
};

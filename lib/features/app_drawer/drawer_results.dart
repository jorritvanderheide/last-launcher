import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/app_drawer/ranking.dart';
import 'package:last_launcher/features/app_drawer/search.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/hints.dart';
import 'package:last_launcher/shared/data/models.dart';

/// What the drawer shows for [query]: the apps, ranked, with the name each
/// was found by and its quick launch hint. Searched once, and shared by the
/// list, auto-launch and Enter.
DrawerResults drawerResults(
  String query, {
  required AppListState apps,
  required SettingsState settings,
  required HomeState home,
}) {
  final parsed = apps.parseQuery(query);
  // An action prefix is offered on its own, in place of apps.
  if (parsed.action case final action?) {
    return DrawerResults(
      apps: const [],
      query: query,
      searchTerm: '',
      action: action,
    );
  }
  final searchTerm = parsed.searchTerm;
  final includeHidden = settings.includeHiddenInSearch.value;
  final matchOriginal = settings.matchOriginalName.value;
  String labelOf(AppInfo app) => matchedLabel(
    app,
    query,
    displayLabel: apps.displayLabel(app),
    matchOriginal: matchOriginal,
  );

  // Include hidden apps only reaches into a search, never the full list.
  final expandSearch = query.isNotEmpty && includeHidden;
  final matches = apps.search(
    query,
    includeHidden: expandSearch,
    matchOriginal: matchOriginal,
  );

  Map<String, SubstringHint?> queryHints() => _hints(
    // Hints have to tell apart everything typing could find, which with
    // Include hidden apps is hidden apps too.
    includeHidden && !expandSearch
        ? apps.search('', includeHidden: true)
        : matches,
    query: query,
    searchTerm: searchTerm,
    labelOf: labelOf,
    matchOriginal: matchOriginal,
  );
  final hints = !settings.quickLaunchHintsActive
      ? const <String, SubstringHint?>{}
      : query.isEmpty
      ? _listHints(apps, queryHints)
      : queryHints();

  final shown = !expandSearch && settings.hidePinnedFromDrawer.value
      ? [
          for (final app in matches)
            if (!home.isPinned(app.key)) app,
        ]
      : matches;
  final labels = {for (final app in shown) app.key: labelOf(app)};
  return DrawerResults(
    apps: rankApps(
      apps: shown,
      searchTerm: searchTerm,
      hints: hints,
      sortByHint: searchTerm.isNotEmpty && settings.quickLaunchHintsActive,
      searchLabel: (app) => labels[app.key]!,
    ),
    query: query,
    searchTerm: searchTerm,
    labels: labels,
    hints: hints,
  );
}

/// The hints for the whole list, by the [AppListState] they're for: they
/// take longest, growing with the square of the number of apps, so they're
/// only worked out again once something they depend on changed. Everything
/// they depend on is in [AppListState], the search settings included.
final _listHintsCache =
    Expando<({int revision, Map<String, SubstringHint?> hints})>();

Map<String, SubstringHint?> _listHints(
  AppListState apps,
  Map<String, SubstringHint?> Function() compute,
) {
  final cached = _listHintsCache[apps];
  if (cached != null && cached.revision == apps.revision) return cached.hints;
  final hints = compute();
  _listHintsCache[apps] = (revision: apps.revision, hints: hints);
  return hints;
}

Map<String, SubstringHint?> _hints(
  List<AppInfo> apps, {
  required String query,
  required String searchTerm,
  required String Function(AppInfo) labelOf,
  required bool matchOriginal,
}) {
  final labels = [for (final app in apps) labelOf(app)];
  final originals = matchOriginal
      ? [for (final app in apps) app.label]
      : labels;
  final hints = query.isEmpty
      ? computeHints(labels, originals)
      : computeHintsWithQuery(labels, originals, searchTerm);
  return {for (var i = 0; i < apps.length; i++) apps[i].key: hints[i]};
}

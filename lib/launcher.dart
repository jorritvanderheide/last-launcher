import 'package:last_launcher/features/app_drawer/app_list_state.dart';
import 'package:last_launcher/features/home/home_state.dart';
import 'package:last_launcher/features/modules/tasks/task_state.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The launcher's states, and what happens to all of them at once: at
/// start, on coming back to the front, and after a restore.
class Launcher {
  Launcher({required SharedPreferences prefs, required this.appChannel})
    : homeState = HomeState(prefs),
      appListState = AppListState(appChannel, prefs),
      settingsState = SettingsState(prefs) {
    taskState = TaskState(prefs, channel: appChannel, settings: settingsState);
    appListState.applyPrefs(settingsState.searchPrefs);
    settingsState.searchPrefsChanged.addListener(
      () => appListState.applyPrefs(settingsState.searchPrefs),
    );
  }

  final AppChannel appChannel;
  final HomeState homeState;
  final AppListState appListState;
  final SettingsState settingsState;
  late final TaskState taskState;

  /// Reads the apps before the first frame, so home shows them at once.
  Future<void> start() => Future.wait([_refreshApps(), _clearDoneIfDue()]);

  /// Apps may have been installed or removed while the launcher was away,
  /// and a synced list changed.
  Future<void> resumed() =>
      Future.wait([_refreshApps(), taskState.refresh(), _clearDoneIfDue()]);

  /// A restore replaced everything that's stored; every state reads it
  /// again, so nobody has to restart the launcher.
  void restored() {
    settingsState.reload();
    appListState.reload();
    homeState.reload();
    taskState.reload();
  }

  Future<void> _refreshApps() async {
    await appListState.loadApps();
    await homeState.pruneMissing(
      appListState.allApps,
      hasWorkProfile: appListState.hasWorkProfile,
    );
  }

  Future<void> _clearDoneIfDue() async {
    if (settingsState.clearCompletedDaily.value) {
      await taskState.clearCompletedIfNewDay();
    }
  }
}

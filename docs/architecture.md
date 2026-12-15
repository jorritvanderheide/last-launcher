# Architecture

Last Launcher is a Flutter app for Android only. The Dart side draws
everything and holds every rule; a thin Kotlin side does what only Android
can: list and open apps, read pinned shortcuts, lock the screen, read and
write a tasks app's list, and open the system's file pickers and settings.

## Where state lives

- **SharedPreferences is the record.** Settings, pinned apps, labels, hidden
  apps, search prefixes and tasks are all keys in it (see
  [Data model](data-model.md)), read at start and written on every change.
  Nothing else is stored, and nothing leaves the phone. Android's own backup
  is off (`allowBackup="false"`); Backup & restore is the way to move it.
- **The app list is asked for, not stored.** It comes from Android on start
  and every time the launcher comes back to the front, and anything pinned,
  labelled or hidden for an app that's gone is dropped then.
- **Shortcuts stay with Android.** A shortcut another app asks to pin is
  accepted by `PinShortcutActivity`, once you say yes, and kept by Android;
  the launcher lists them with the apps.
- **A synced task list stays in its tasks app.** The launcher reads it from
  Tasks.org or OpenTasks, and keeps only its order and which done tasks it
  hides.

## Layers

Screens and widgets show state and pass on what you do. The states keep the
stored keys and call the pure rules, files that don't import Flutter
themselves. The Kotlin side is only reached through `AppChannel`.

```mermaid
flowchart TD
    UI[Screens and widgets<br/>home, app drawer, modules, settings] --> state
    state[State<br/>SettingsState, HomeState, AppListState, TaskState] --> prefs[(SharedPreferences)]
    UI --> rules[Pure rules<br/>search, ranking, hints, prefixes, gestures, subtasks, synced tasks, backup]
    state --> rules
    state --> channel[AppChannel<br/>lib/shared/data/app_channel.dart]
    channel -->|MethodChannel nl.bw20.last_launcher/apps| kotlin[MainActivity.kt<br/>and a handler per concern: apps, system, files, tasks]
    kotlin --> tasks[TaskProviders.kt<br/>Tasks.org, OpenTasks]
    kotlin --> lock[LockAccessibilityService.kt]
```

| Path | What it holds |
| --- | --- |
| `lib/main.dart` | Starts the launcher, then the app |
| `lib/launcher.dart` | Builds the four states and the channel, and what happens to all of them at once: at start (the apps read before the first frame), on coming back to the front (the apps, a synced task list, and done tasks on a new day), and after a restore |
| `lib/app.dart`, `lib/app_theme.dart` | The theme from the look options and the system accent; the accent and fullscreen again whenever the launcher comes back to the front |
| **`lib/features/home/`** | **Home, and the screen everything sits on** |
| `screens/launcher_shell.dart` | The one screen: home in the middle, a module on each side, the app drawer as a sheet over it. It keeps the pointer state and animations, and launches apps |
| `shell_gestures.dart` | What a drag becomes, where it follows the finger and where it settles |
| `home_state.dart`, `screens/home_screen.dart` | The pinned apps, how many fit, and the home screen |
| **`lib/features/app_drawer/`** | **Search** |
| `search.dart`, `ranking.dart`, `drawer_results.dart`, `list_placement.dart` | Matching a query against names, the order of the results, what the drawer shows for a query (`DrawerResults`), and where its list sits with the field at the bottom |
| `prefixes.dart`, `prefix_names.dart` | Search prefixes and what they do |
| `app_list_state.dart` | The installed apps, custom labels and hidden apps |
| `widgets/app_drawer_sheet.dart` | The drawer: its list, auto-launch and Enter |
| **`lib/features/modules/`** | **The sides of home** |
| `module_kind.dart`, `launcher_module.dart`, `none_module.dart` | What can sit on a side and what is stored about it (`ModuleKind`, plain Dart), and what each one shows (`LauncherModule`, from `moduleFor`) |
| `tasks_module.dart`, `tasks/` | The task list: `task.dart`, `subtasks.dart` and `synced_tasks.dart` (its rules), `task_state.dart` (the rules applied), `task_store.dart` and `synced_task_store.dart` (where the list is kept: on the phone, or in a tasks app), `screens/task_screen.dart` |
| `launch_app_module.dart`, `launch_app/` | Launch app, and its settings page |
| **`lib/features/settings/`** | **Settings and backups** |
| `settings_state.dart` | Every setting, its key, type and default; the rules between them; `_migrate` |
| `backup.dart` | The backup file: writing, reading and restoring it |
| `screens/`, `widgets/settings_tiles.dart` | The settings pages, and the rows they're made of |
| **`lib/shared/`** | **What more than one feature uses** |
| `data/app_channel.dart` | The method channel to Kotlin |
| `data/models.dart` | Apps, pinned apps and app keys |
| `data/hints.dart`, `data/fold_for_search.dart` | Quick launch hints, and names with accents folded away |
| `search_focus_controller.dart` | When a search field opens and closes the keyboard |
| `widgets/` | Rows, the search field, the look (`appearance_scope.dart`) and the scanlines |
| `lib/l10n/` | The interface in English, Dutch and Simplified Chinese: `.arb` files and the Dart generated from them, which is committed |
| **`android/app/src/main/kotlin/nl/bw20/last_launcher/`** | **The Kotlin side** |
| `MainActivity.kt` | Sets up the window, and hands each method call to the handler for its concern. Tells the Dart side when home is pressed (`goHome`), the system asks for the settings (`openSettings`) or the synced tasks changed (`tasksChanged`) |
| `AppsHandler.kt` | The apps of every profile (skipping a paused work profile) and their shortcuts, launching, App info, links and app searches for prefixes, and whether this is the default launcher |
| `SystemHandler.kt` | Fullscreen, the system accent, quick settings, and locking the screen through the accessibility service |
| `FilesHandler.kt` | The file pickers for backups |
| `TasksHandler.kt` | The task permission, and the calls to `TaskProviders.kt`, off the main thread |
| `ChannelHandler.kt` | What a handler is, and `required`, for an argument a call can't do without |
| `PinShortcutActivity.kt` | Asks you about an "Add to home screen" request, and accepts it if you say yes. Its words are Android strings, in `res/values` and `res/values-nl` |
| `TaskProviders.kt` | Reads and writes one list in Tasks.org or OpenTasks, through their OpenTasks provider, and watches it for changes. `TasksHandler` runs its calls off the main thread, since the tasks app may have to start first |
| `LockAccessibilityService.kt` | Locks the screen |
| `test/` | Tests, named after what they test |
| `fastlane/metadata/android/` | The store listings, in English and Dutch |
| `.github/workflows/` | CI, and the release build |

## A search, from keystroke to app

1. The query is the drawer's own search field. For each change,
   `drawerResults` searches once: the prefix split off, the names matched
   with accents folded away, the quick launch hints, and the result ranked.
   The list, auto-launch and Enter all use that one `DrawerResults`, so they
   agree on which app a query means. The hints for the whole list take
   longest, so they're kept until `AppListState.revision` says something
   changed.
2. If auto-launch is on and one app is left, it opens. It waits while the
   query could still become a search prefix (`g` on the way to `g `), and,
   with Extra character, for one more letter that keeps the same app.
3. Enter opens the first result, or runs the prefix's action.
4. `LauncherShell` asks `AppChannel.launchApp`, closes the drawer, and says
   so when the app couldn't be opened.
5. `AppsHandler` opens the app, through `LauncherApps` in the work profile
   for a work app, or the shortcut, for one.

## Rules

**Every decision is in pure Dart, with a test.** Search and ranking, quick
launch hints, search prefixes, where the drawer's list sits, what a drag on
the shell becomes, subtasks, synced task lists, backups and the rules between
settings are plain Dart without widgets. Screens and the Kotlin side only
wire them up, so the rules are tested without a phone.

**It connects to nothing.** The app has no INTERNET permission. A search
prefix that opens a link hands it to another app; a synced task list is read
and written through the tasks app on the phone, and DAVx⁵ syncs it.

**The accessibility service only locks the screen.** Its configuration can't
read window content, and it must never do more.

**Every setting is declared once.** In `SettingsState`, with its key, type
and default. A stored key never changes: a setting renamed, or changed in
meaning, needs a step in `_migrate` and a test that loads the old value (see
[Compatibility](compatibility.md)).

**Rules between settings are derived, never written.** Getters such as
`autoLaunchActive` and `quickLaunchHintsAvailable` work out what's in effect,
so what you picked comes back when the rule stops applying.

**A value from another version never crashes the launcher.** A key holding
the wrong type, an unknown choice or a search prefix of an unknown type reads
as unset, and gets its default or is skipped.

**After a restore, every state reads everything again** with `reload()`
(`Launcher.restored`), so nobody has to restart the launcher.

**A module brings its own data.** A module is a `ModuleKind`, which is what
the settings store and backups read, and a `LauncherModule` for what it
shows, from `moduleFor`; the settings, the hints on home and backups pick it
up from there. Its own data, such as the tasks, is its kind's `storageKeys`,
so a backup can leave it out. The settings never import a module's widgets.

**A synced task list is the phone's list, changed by the same rules.**
`TaskState` applies the rules, and a `TaskStore` keeps the list: a
`LocalTaskStore` on the phone, or a `SyncedTaskStore`, which reads the rows
from `TaskProviders.kt` into the same flat list with `arrangeSynced`.
`syncedChanges` turns the list before and after into inserts, updates and
deletes, which `TaskProviders.kt` makes in order. Tasks added here then get
the provider's ids, and a change sent before that answer came is sent with
them (`TaskChange.withIds`). The order isn't written, since CalDAV has none
that apps share. It reads the list again when the provider says something
changed, and when the launcher comes back to the front. A read that ran
while a change was made is thrown away and done again, so it can't undo the
change. A repeating task is never ticked off here: its own app knows when it
comes next, so the launcher opens that app instead.

**A synced list only takes changes once it's read and fine** (`canChange`),
so nothing you type is lost to a list that can't take it. When it can't (the
app gone, no permission, the list gone, or a change turned down),
`TaskSyncStatus` says why, and the task list shows it with a tap to put it
right.

**A look is a set of options; Standard and Extra are worked out from them,
not stored.** `app_theme.dart` turns the options into a `ThemeData` per
brightness, and `AppearanceScope` hands the rest (text size, alignment,
effects) to the widgets. Alignment is left everywhere but on home:
`LauncherShell` wraps `HomeScreen` in a scope with the Alignment setting's
own. Glow and scanlines only show in dark mode.

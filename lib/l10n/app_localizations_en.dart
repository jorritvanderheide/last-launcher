// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Last Launcher';

  @override
  String get appTagline => 'The last launcher you\'ll ever need';

  @override
  String get settings => 'Settings';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionHome => 'Home';

  @override
  String get sectionAppDrawer => 'App drawer';

  @override
  String get sectionTasks => 'Tasks';

  @override
  String get sectionSupport => 'Support';

  @override
  String get sectionAbout => 'About';

  @override
  String get sectionSearch => 'Search';

  @override
  String get sectionWork => 'Work profile';

  @override
  String get themeTitle => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeExtra => 'Extra';

  @override
  String get themeStyleTitle => 'Style';

  @override
  String get themeStyleStandard => 'Standard';

  @override
  String get themeStyleCustom => 'Custom';

  @override
  String get fontTitle => 'Font';

  @override
  String get fontStandard => 'Standard';

  @override
  String get fontMono => 'Monospace';

  @override
  String get textSizeTitle => 'Text size';

  @override
  String get alignmentTitle => 'Alignment';

  @override
  String get alignLeft => 'Left';

  @override
  String get alignCenter => 'Center';

  @override
  String get alignRight => 'Right';

  @override
  String get verticalAlignmentTitle => 'Vertical alignment';

  @override
  String get alignTop => 'Top';

  @override
  String get alignMiddle => 'Middle';

  @override
  String get alignBottom => 'Bottom';

  @override
  String get accentColor => 'Accent color';

  @override
  String get accentColorSubtitle =>
      'Tint text and background with your system accent';

  @override
  String get tintBackground => 'Tint background';

  @override
  String get tintBackgroundSubtitle =>
      'Off keeps it black, or white in light mode';

  @override
  String get terminalPrompt => 'Terminal prompt';

  @override
  String get terminalPromptSubtitle => 'Show search as a command line';

  @override
  String get sectionEffects => 'Effects';

  @override
  String get effectsDarkOnly => 'Dark mode only';

  @override
  String get glow => 'Glow';

  @override
  String get scanlines => 'Scanlines';

  @override
  String get scanlinesOff => 'Off';

  @override
  String get scanlinesLight => 'Light';

  @override
  String get scanlinesMedium => 'Medium';

  @override
  String get scanlinesStrong => 'Strong';

  @override
  String get animations => 'Animations';

  @override
  String get animationsSubtitle =>
      'Moving scanlines, glitches and a blinking cursor';

  @override
  String get hideStatusBar => 'Fullscreen';

  @override
  String get hideStatusBarSubtitle => 'Hide status bar and navigation';

  @override
  String get showHints => 'Show hints';

  @override
  String get showHintsSubtitle => 'Show usage hints throughout the app';

  @override
  String get hidePinnedApps => 'Hide pinned apps';

  @override
  String get hidePinnedAppsSubtitle => 'Hide pinned apps from the app drawer';

  @override
  String get includeHiddenInSearch => 'Include hidden in search';

  @override
  String get includeHiddenInSearchSubtitle =>
      'Let search also match hidden apps';

  @override
  String get matchOriginalName => 'Match original name';

  @override
  String get matchOriginalNameSubtitle =>
      'Find renamed apps by their original name';

  @override
  String get hiddenApps => 'Hidden apps';

  @override
  String get hiddenAppsNone => 'None';

  @override
  String hiddenAppsCount(int count) {
    return '$count hidden';
  }

  @override
  String get noHiddenApps => 'No hidden apps';

  @override
  String get leftOfHome => 'Left module';

  @override
  String get rightOfHome => 'Right module';

  @override
  String get panelNone => 'None';

  @override
  String get lockLayout => 'Lock layout';

  @override
  String get lockLayoutSubtitle =>
      'Disable pinning and long press on the home screen';

  @override
  String get doubleTapToSleep => 'Double tap to sleep';

  @override
  String get doubleTapToSleepSubtitle =>
      'Requires accessibility service enabled in system settings';

  @override
  String get doubleTapToSleepDialogTitle => 'Turn on accessibility service';

  @override
  String get doubleTapToSleepDialog =>
      'This uses the AccessibilityService API to lock the screen when you double-tap. It does nothing else. You will be redirected to system settings to turn it on.';

  @override
  String get setAsDefault => 'Set as default home app';

  @override
  String get setAsDefaultSubtitle => 'Open the system picker';

  @override
  String get drawerMode => 'Drawer mode';

  @override
  String get drawerModeList => 'List';

  @override
  String get searchOnlyMode => 'Search only';

  @override
  String get prefixNoApp => 'No app can open this';

  @override
  String get searchAtBottom => 'Search at the bottom';

  @override
  String get searchAtBottomSubtitle =>
      'Keep the search field near your thumb, above the keyboard';

  @override
  String launchFailed(String app) {
    return 'Couldn\'t open $app';
  }

  @override
  String get prefixTypeWork => 'Work apps';

  @override
  String get prefixTypePersonal => 'Personal apps';

  @override
  String get searchPrefixes => 'Search prefixes';

  @override
  String get searchPrefixesSubtitle =>
      'Search the web or an app from the search field';

  @override
  String get prefixAdd => 'Add prefix';

  @override
  String get prefixRestoreDefaults => 'Restore work and personal prefixes';

  @override
  String get prefixTrigger => 'Prefix';

  @override
  String prefixTriggerShownAs(String trigger) {
    return 'Shown as $trigger';
  }

  @override
  String get prefixShadowWarning =>
      'Apps starting with these letters can\'t be found while this is on. End it with a space, or start it with a symbol.';

  @override
  String get prefixName => 'Name';

  @override
  String get prefixType => 'Action';

  @override
  String get prefixTypeLink => 'Open a link';

  @override
  String get prefixTypeSearchInApp => 'Search in an app';

  @override
  String get prefixTemplates => 'Start from';

  @override
  String get prefixLink => 'Link';

  @override
  String get prefixLinkHelp => '%s is where the search goes';

  @override
  String get prefixOpenWith => 'Open with';

  @override
  String get prefixAnyApp => 'Any app';

  @override
  String get prefixApp => 'App';

  @override
  String get prefixNoSearchApps => 'No apps offer their own search';

  @override
  String get prefixPersonalAppsOnly =>
      'Apps in the work profile can\'t be used here';

  @override
  String get prefixErrorEmpty => 'Enter a prefix';

  @override
  String get prefixErrorTaken => 'Another prefix already uses this';

  @override
  String get prefixErrorNoPlaceholder => 'Put %s where the search goes';

  @override
  String get prefixTemplateMaps => 'Maps';

  @override
  String get autoShowKeyboard => 'Show keyboard';

  @override
  String get autoShowKeyboardAppsSubtitle => 'Open keyboard when drawer opens';

  @override
  String get autoShowKeyboardTasksSubtitle => 'Open keyboard when tasks open';

  @override
  String get autoLaunchOnMatch => 'Auto-launch on match';

  @override
  String get autoLaunchOnMatchSubtitle => 'Launch when one app matches';

  @override
  String get quickLaunchHints => 'Quick launch hints';

  @override
  String get quickLaunchHintsSubtitle =>
      'Highlight shortest unique characters to launch';

  @override
  String get extraChar => 'Extra character';

  @override
  String get extraCharSubtitle =>
      'Require an extra character before auto-launch';

  @override
  String get panelTasks => 'tasks';

  @override
  String get panelLaunchApp => 'Launch app';

  @override
  String get panelLaunchAppHint => 'an app';

  @override
  String get launchAppLeft => 'Left app';

  @override
  String get launchAppRight => 'Right app';

  @override
  String get launchAppChoose => 'Choose an app';

  @override
  String get launchAppOnlyLeft => 'Only while this is the left module';

  @override
  String get launchAppOnlyRight => 'Only while this is the right module';

  @override
  String get removeOnComplete => 'Remove on complete';

  @override
  String get removeOnCompleteSubtitle => 'Remove tasks when marked as done';

  @override
  String get clearCompletedDaily => 'Clear completed daily';

  @override
  String get clearCompletedDailySubtitle =>
      'Remove completed tasks at the end of the day';

  @override
  String get donate => 'Donate';

  @override
  String get donateSubtitle => 'Support the development of Last Launcher';

  @override
  String get rateApp => 'Rate Last Launcher';

  @override
  String get rateAppSubtitle => 'Leave a review on the Play Store';

  @override
  String get sendFeedback => 'Send feedback';

  @override
  String get sendFeedbackSubtitle => 'Email the developer';

  @override
  String get help => 'Help';

  @override
  String get helpSubtitle => 'Answers to common questions';

  @override
  String get version => 'Version';

  @override
  String get license => 'License';

  @override
  String get openSourceLicenses => 'Open source licenses';

  @override
  String get aboutSubtitle => 'Version and licenses';

  @override
  String get backupTitle => 'Backup & restore';

  @override
  String get backupExport => 'Export backup';

  @override
  String get backupExportSubtitle =>
      'Save settings, labels, hidden and pinned apps to a file';

  @override
  String get backupRestore => 'Restore backup';

  @override
  String get backupRestoreSubtitle => 'Replace everything with a saved backup';

  @override
  String get backupAlsoInclude => 'Also include';

  @override
  String get backupRestoreConfirm =>
      'This replaces the current settings, labels, hidden and pinned apps.';

  @override
  String get backupExportAction => 'Export';

  @override
  String get backupRestoreAction => 'Restore';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String get backupRestored => 'Backup restored';

  @override
  String get backupInvalid => 'This file isn\'t a Last Launcher backup';

  @override
  String get backupTooNew =>
      'This backup is from a newer version of Last Launcher';

  @override
  String get backupFailed => 'Couldn\'t read or write the file';

  @override
  String get hintSwipeUp => 'Swipe up for apps';

  @override
  String hintSwipeRightFor(String module) {
    return 'Swipe right for $module';
  }

  @override
  String hintSwipeLeftFor(String module) {
    return 'Swipe left for $module';
  }

  @override
  String get hintLongPress => 'Long press for settings';

  @override
  String get noResults => 'No results';

  @override
  String get emptyTaskList => 'Type to add a task';

  @override
  String get returnToAddTask => 'Press return to add a task';

  @override
  String get actionRename => 'Rename';

  @override
  String get actionUnpin => 'Unpin';

  @override
  String get actionPin => 'Pin';

  @override
  String get actionPinFull => 'Full';

  @override
  String get actionHide => 'Hide';

  @override
  String get actionUnhide => 'Unhide';

  @override
  String get actionRemove => 'Remove';

  @override
  String get actionMakeSubtask => 'Make subtask';

  @override
  String get actionMakeMainTask => 'Make main task';

  @override
  String get actionClose => 'Close';

  @override
  String get actionAppInfo => 'App info';

  @override
  String get actionEnable => 'Enable';

  @override
  String get renameDialogTitle => 'Rename';

  @override
  String get renameDialogCancel => 'Cancel';

  @override
  String get renameDialogSave => 'Save';

  @override
  String get showWorkAppDot => 'Show work app dot';

  @override
  String get showWorkAppDotSubtitle =>
      'Show a small dot in front of work profile apps';

  @override
  String get showWorkAppDotOnHome => 'Show work dot on home screen';

  @override
  String get showWorkAppDotOnHomeSubtitle =>
      'Show work profile dot on pinned home screen apps';

  @override
  String get hidePersonalWhenWorkActive => 'Don\'t show non-work apps';

  @override
  String get hidePersonalWhenWorkActiveSubtitle =>
      'Non-work apps reappear when work profile is paused';

  @override
  String get homeScreenFull => 'Home screen is full';

  @override
  String get taskSourceTitle => 'Tasks from';

  @override
  String get taskSourcePhone => 'This phone';

  @override
  String taskSourceList(String list, String app) {
    return '$list in $app';
  }

  @override
  String get taskSourceNoApp =>
      'To use a task list that syncs with DAVx⁵, install Tasks.org first.';

  @override
  String taskSourceNoLists(String app) {
    return 'There are no lists in $app yet. Add one there first.';
  }

  @override
  String get deleteSyncedDone => 'Delete done tasks everywhere';

  @override
  String deleteSyncedDoneSubtitle(String app) {
    return 'Remove on complete and Clear completed daily delete them from $app, and every device it syncs with. When this is off, they\'re only hidden here.';
  }

  @override
  String taskSyncNoPermission(String app) {
    return 'Last Launcher may not read your tasks in $app. Tap to allow it.';
  }

  @override
  String taskSyncAppMissing(String app) {
    return '$app isn\'t installed. Tap to choose where your tasks come from.';
  }

  @override
  String taskSyncListGone(String app) {
    return 'This list isn\'t in $app any more. Tap to choose another.';
  }

  @override
  String taskSyncFailed(String app) {
    return 'Couldn\'t read your tasks from $app. Tap to try again.';
  }

  @override
  String taskSyncNotSaved(String app) {
    return '$app didn\'t take your last change. Tap to see your tasks as they are there.';
  }

  @override
  String taskSourceApp(String app) {
    return 'Lists in $app';
  }

  @override
  String taskRepeats(String app) {
    return 'Repeats. Tick it off in $app.';
  }
}

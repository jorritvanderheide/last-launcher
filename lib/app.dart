import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:last_launcher/app_theme.dart';
import 'package:last_launcher/l10n/app_localizations.dart';
import 'package:last_launcher/features/home/screens/launcher_shell.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/launcher.dart';
import 'package:last_launcher/shared/data/app_channel.dart';
import 'package:last_launcher/shared/widgets/appearance_scope.dart';
import 'package:last_launcher/shared/widgets/scanline_overlay.dart';
import 'package:last_launcher/shared/widgets/settings_theme.dart';

/// How strongly each scanline level draws, relative to the original look.
double _scanlineStrength(ScanlineLevel level) => switch (level) {
  ScanlineLevel.off => 0,
  ScanlineLevel.light => 0.5,
  ScanlineLevel.medium => 1,
  ScanlineLevel.strong => 2,
};

class LastLauncherApp extends StatefulWidget {
  const LastLauncherApp({required this.launcher, super.key});

  final Launcher launcher;

  @override
  State<LastLauncherApp> createState() => _LastLauncherAppState();
}

class _LastLauncherAppState extends State<LastLauncherApp>
    with WidgetsBindingObserver {
  /// The system accent, re-read on every resume since the user can change it
  /// (with the wallpaper, say) while the launcher is in the background.
  AccentColors? _accent;

  Launcher get _launcher => widget.launcher;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAccent();
    _launcher.settingsState.addListener(_syncFullscreen);
    _syncFullscreen();
  }

  @override
  void dispose() {
    _launcher.settingsState.removeListener(_syncFullscreen);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _launcher.resumed();
      _refreshAccent();
      _syncFullscreen();
    }
  }

  Future<void> _refreshAccent() async {
    final accent = await _launcher.appChannel.getAccentColors();
    if (mounted && accent != _accent) setState(() => _accent = accent);
  }

  void _syncFullscreen() {
    _launcher.appChannel.setFullscreen(
      _launcher.settingsState.hideStatusBar.value,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _launcher.settingsState.appearanceChanged,
      builder: (context, _) {
        final settings = _launcher.settingsState;
        final spec = (
          mono: settings.font.value == FontChoice.mono,
          glow: settings.glow.value,
          accent: settings.accentColor.value ? _accent : null,
          tint: settings.backgroundTintActive,
        );
        final brightness = switch (settings.themeMode.value) {
          ThemeMode.light => Brightness.light,
          ThemeMode.dark => Brightness.dark,
          ThemeMode.system => MediaQuery.platformBrightnessOf(context),
        };
        final iconBrightness = brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarIconBrightness: iconBrightness,
            systemNavigationBarIconBrightness: iconBrightness,
          ),
        );
        return MaterialApp(
          title: 'Last Launcher',
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          themeMode: settings.themeMode.value,
          theme: themeFor(Brightness.light, spec),
          darkTheme: themeFor(Brightness.dark, spec),
          builder: (context, child) => SettingsTheme(
            data: themeFor(Theme.of(context).brightness, spec, settings: true),
            child: AppearanceScope(
              labelFontSize: settings.textSize.value,
              accentAvailable: _accent != null,
              terminalPrompt: settings.terminalPrompt.value,
              animate:
                  settings.animations.value &&
                  !MediaQuery.disableAnimationsOf(context),
              child: child!,
            ),
          ),
          home: ScanlineOverlay(
            strength: _scanlineStrength(settings.scanlines.value),
            child: LauncherShell(
              appChannel: _launcher.appChannel,
              homeState: _launcher.homeState,
              appListState: _launcher.appListState,
              settingsState: _launcher.settingsState,
              taskState: _launcher.taskState,
              onRestored: _launcher.restored,
            ),
          ),
        );
      },
    );
  }
}

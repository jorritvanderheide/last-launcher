import 'package:flutter/material.dart';
import 'package:last_launcher/features/modules/launcher_module.dart';
import 'package:last_launcher/features/settings/settings_state.dart';
import 'package:last_launcher/features/settings/widgets/settings_tiles.dart';
import 'package:last_launcher/l10n/app_localizations.dart';

String _alignmentLabel(BuildContext context, LabelAlignment alignment) {
  final l10n = AppLocalizations.of(context)!;
  return switch (alignment) {
    LabelAlignment.left => l10n.alignLeft,
    LabelAlignment.center => l10n.alignCenter,
    LabelAlignment.right => l10n.alignRight,
  };
}

String _verticalLabel(BuildContext context, VerticalPosition position) {
  final l10n = AppLocalizations.of(context)!;
  return switch (position) {
    VerticalPosition.top => l10n.alignTop,
    VerticalPosition.middle => l10n.alignMiddle,
    VerticalPosition.bottom => l10n.alignBottom,
  };
}

class HomeSettingsScreen extends StatelessWidget {
  const HomeSettingsScreen({required this.settingsState, super.key});

  final SettingsState settingsState;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final s = settingsState;

    return SettingsPage(
      title: l10n.sectionHome,
      listenable: s,
      children: (context) => [
        SettingSwitch(
          setting: s.locked,
          title: l10n.lockLayout,
          subtitle: l10n.lockLayoutSubtitle,
        ),
        SettingSwitch(
          setting: s.doubleTapToSleep,
          title: l10n.doubleTapToSleep,
          subtitle: l10n.doubleTapToSleepSubtitle,
        ),
        ChoiceTile<LabelAlignment>(
          title: l10n.alignmentTitle,
          value: s.labelAlignment.value,
          options: LabelAlignment.values,
          label: _alignmentLabel,
          onChanged: (alignment) => s.labelAlignment.value = alignment,
        ),
        ChoiceTile<VerticalPosition>(
          title: l10n.verticalAlignmentTitle,
          value: s.verticalAlignment.value,
          options: VerticalPosition.values,
          label: _verticalLabel,
          onChanged: (position) => s.verticalAlignment.value = position,
        ),
        _PanelTile(
          title: l10n.leftOfHome,
          current: s.leftPanel.value,
          onChanged: s.setLeftPanel,
        ),
        _PanelTile(
          title: l10n.rightOfHome,
          current: s.rightPanel.value,
          onChanged: s.setRightPanel,
        ),
      ],
    );
  }
}

class _PanelTile extends StatelessWidget {
  const _PanelTile({
    required this.title,
    required this.current,
    required this.onChanged,
  });

  final String title;
  final ModuleKind current;
  final ValueChanged<ModuleKind> onChanged;

  @override
  Widget build(BuildContext context) {
    return ChoiceTile<ModuleKind>(
      title: title,
      value: current,
      options: ModuleKind.values,
      label: (context, kind) => moduleFor(kind).displayName(context),
      onChanged: onChanged,
    );
  }
}

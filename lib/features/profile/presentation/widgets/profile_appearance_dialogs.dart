import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/theme_controller.dart';

/// Theme selector modal (`System`, `Light`, `Dark`) synced via
/// [EdumaThemeController] + [AppPrefsSync].
class ProfileThemeDialog extends StatelessComponent {
  const ProfileThemeDialog({
    required this.open,
    required this.currentModeLabel,
    required this.onSelectMode,
    required this.onClose,
    super.key,
  });

  final bool open;
  final String currentModeLabel;
  final ValueChanged<String> onSelectMode;
  final VoidCallback onClose;

  @override
  Component build(BuildContext context) {
    const options = [
      ('Light', 'Light', 'Crisp white cards and daylight contrast', EdumaIcons.sun),
      ('Dark', 'Dark', 'Deep charcoal surfaces for low-light study', EdumaIcons.moon),
      ('System', 'System default', 'Matches your browser and OS appearance', EdumaIcons.settings02),
    ];
    return EdumaSheetDialog(
      id: 'eduma-theme-dialog',
      open: open,
      title: 'Theme',
      subtitle: 'Choose how Eduma looks on this browser',
      onClose: onClose,
      body: [
        div(classes: 'eduma-sheet__section', [
          for (final entry in options)
            button(
              type: ButtonType.button,
              classes: currentModeLabel == entry.$1 ? 'eduma-sheet__tile is-active' : 'eduma-sheet__tile',
              onClick: () {
                EdumaThemeController.applyMode(entry.$1);
                unawaited(AppPrefsSync.instance.pushRemote());
                onSelectMode(entry.$1);
                onClose();
                EdumaToast.success('Theme set to ${entry.$2}.');
              },
              [
                span(classes: 'eduma-sheet__tile-icon', [edumaIcon(entry.$4, size: 18)]),
                div(classes: 'eduma-sheet__tile-text', [
                  strong([.text(entry.$2)]),
                  span([.text(entry.$3)]),
                ]),
                if (currentModeLabel == entry.$1) edumaIcon(EdumaIcons.tickCircleFilled, size: 18),
              ],
            ),
        ]),
      ],
    );
  }
}

/// Color theme palette picker (`Eduma`, `Pink`, `Monochrome`, `Ocean`, `Forest`).
class ProfilePaletteDialog extends StatelessComponent {
  const ProfilePaletteDialog({
    required this.open,
    required this.currentPalette,
    required this.onSelectPalette,
    required this.onClose,
    super.key,
  });

  final bool open;
  final EdumaThemePalette currentPalette;
  final ValueChanged<EdumaThemePalette> onSelectPalette;
  final VoidCallback onClose;

  @override
  Component build(BuildContext context) {
    final isDark = EdumaThemeController.isEffectiveDark();
    return EdumaSheetDialog(
      id: 'eduma-palette-dialog',
      open: open,
      title: 'Color theme',
      subtitle: 'Accent colors applied across cards, buttons, and highlights',
      onClose: onClose,
      body: [
        div(classes: 'eduma-sheet__section', [
          for (final palette in EdumaThemePalette.values)
            button(
              type: ButtonType.button,
              classes: currentPalette == palette ? 'eduma-sheet__tile is-active' : 'eduma-sheet__tile',
              onClick: () {
                EdumaThemeController.applyPalette(palette);
                unawaited(AppPrefsSync.instance.pushRemote());
                onSelectPalette(palette);
                onClose();
                EdumaToast.success('Color theme set to ${palette.label}.');
              },
              [
                span(
                  classes: 'eduma-profile__palette-swatch',
                  attributes: {
                    'style': 'background:${isDark ? palette.darkHex : palette.lightHex};',
                    'aria-hidden': 'true',
                  },
                  [],
                ),
                div(classes: 'eduma-sheet__tile-text', [
                  strong([.text(palette.label)]),
                  span([.text(palette.description)]),
                ]),
                if (currentPalette == palette) edumaIcon(EdumaIcons.tickCircleFilled, size: 18),
              ],
            ),
        ]),
      ],
    );
  }
}

/// UI Typography picker (`Raleway`, `ABeeZee`, `Agbalumo`, `Bellota`, `Cal Sans`, `Cause`).
class ProfileFontDialog extends StatelessComponent {
  const ProfileFontDialog({
    required this.open,
    required this.currentFont,
    required this.onSelectFont,
    required this.onClose,
    super.key,
  });

  final bool open;
  final EdumaAppFont currentFont;
  final ValueChanged<EdumaAppFont> onSelectFont;
  final VoidCallback onClose;

  @override
  Component build(BuildContext context) => EdumaSheetDialog(
    id: 'eduma-font-dialog',
    open: open,
    title: 'Font',
    subtitle: 'Typeface used across navigation and study views',
    onClose: onClose,
    body: [
      div(classes: 'eduma-sheet__section', [
        for (final fontItem in EdumaAppFont.values)
          button(
            type: ButtonType.button,
            classes: currentFont == fontItem ? 'eduma-sheet__tile is-active' : 'eduma-sheet__tile',
            onClick: () {
              EdumaThemeController.applyFont(fontItem);
              unawaited(AppPrefsSync.instance.pushRemote());
              onSelectFont(fontItem);
              onClose();
              EdumaToast.success('Font set to ${fontItem.label}.');
            },
            [
              span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.text, size: 18)]),
              div(classes: 'eduma-sheet__tile-text', [
                strong([.text(fontItem.label)]),
                span([.text(fontItem.description)]),
              ]),
              if (currentFont == fontItem) edumaIcon(EdumaIcons.tickCircleFilled, size: 18),
            ],
          ),
      ]),
    ],
  );
}

/// Default page paper/tone/font picker synced via [AppPrefsSync.setPageStyle].
class ProfilePageStyleDialog extends StatefulComponent {
  const ProfilePageStyleDialog({
    required this.open,
    required this.onSaved,
    required this.onClose,
    super.key,
  });

  final bool open;
  final VoidCallback onSaved;
  final VoidCallback onClose;

  @override
  State<ProfilePageStyleDialog> createState() => _ProfilePageStyleDialogState();
}

class _ProfilePageStyleDialogState extends State<ProfilePageStyleDialog> {
  String _paper = AppPrefsSync.instance.pagePaper;
  String _tone = AppPrefsSync.instance.pageTone;
  String _pageFont = AppPrefsSync.instance.pageFont;
  bool _saving = false;

  @override
  void didUpdateComponent(covariant ProfilePageStyleDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      setState(() {
        _paper = AppPrefsSync.instance.pagePaper;
        _tone = AppPrefsSync.instance.pageTone;
        _pageFont = AppPrefsSync.instance.pageFont;
        _saving = false;
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    await AppPrefsSync.instance.setPageStyle(
      paper: _paper.isEmpty ? null : _paper,
      tone: _tone.isEmpty ? null : _tone,
      font: _pageFont.isEmpty ? null : _pageFont,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    component.onSaved();
    component.onClose();
    EdumaToast.success('Default page style saved.');
  }

  @override
  Component build(BuildContext context) {
    const papers = [
      ('', 'Automatic'),
      ('blank', 'Plain'),
      ('dots', 'Dots'),
      ('grid', 'Grid'),
      ('graph', 'Graph'),
      ('lined', 'Lined'),
      ('grain', 'Grain'),
    ];
    const tones = [
      ('', 'Automatic'),
      ('app', 'Match theme'),
      ('light', 'Light'),
      ('paper', 'Warm paper'),
      ('dark', 'Dark'),
      ('slate', 'Slate'),
    ];
    const fonts = [
      ('', 'Automatic'),
      ('default', 'App default'),
      ('inter', 'Inter'),
      ('georgia', 'Georgia'),
      ('garamond', 'Garamond'),
      ('times', 'Times New Roman'),
      ('arial', 'Arial'),
    ];

    return EdumaSheetDialog(
      id: 'eduma-page-style-dialog',
      open: component.open,
      title: 'Default page style',
      subtitle: 'Paper background, surface tone, and writing font for new pages',
      onClose: component.onClose,
      body: [
        div(classes: 'eduma-profile__style-group', [
          span(classes: 'eduma-profile__group-caption', [.text('PAPER')]),
          div(classes: 'eduma-profile__style-chips', [
            for (final entry in papers)
              button(
                type: ButtonType.button,
                classes: _paper == entry.$1 ? 'ai-history__chip is-active' : 'ai-history__chip',
                onClick: () => setState(() => _paper = entry.$1),
                [.text(entry.$2)],
              ),
          ]),
        ]),
        div(classes: 'eduma-profile__style-group', [
          span(classes: 'eduma-profile__group-caption', [.text('TONE')]),
          div(classes: 'eduma-profile__style-chips', [
            for (final entry in tones)
              button(
                type: ButtonType.button,
                classes: _tone == entry.$1 ? 'ai-history__chip is-active' : 'ai-history__chip',
                onClick: () => setState(() => _tone = entry.$1),
                [.text(entry.$2)],
              ),
          ]),
        ]),
        div(classes: 'eduma-profile__style-group', [
          span(classes: 'eduma-profile__group-caption', [.text('NOTE FONT')]),
          div(classes: 'eduma-profile__style-chips', [
            for (final entry in fonts)
              button(
                type: ButtonType.button,
                classes: _pageFont == entry.$1 ? 'ai-history__chip is-active' : 'ai-history__chip',
                onClick: () => setState(() => _pageFont = entry.$1),
                [.text(entry.$2)],
              ),
          ]),
        ]),
      ],
      footer: [
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn',
          disabled: _saving,
          onClick: component.onClose,
          [.text('Cancel')],
        ),
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn eduma-modal__btn--primary',
          disabled: _saving,
          onClick: () => unawaited(_save()),
          [.text(_saving ? 'Saving…' : 'Save style')],
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../widgets/profile_settings_groups.dart';

/// Labs & experimental toggles page (`/labs`) persisted via [AppPrefsSync].
class LabsPage extends StatefulComponent {
  const LabsPage({super.key});

  @override
  State<LabsPage> createState() => _LabsPageState();
}

class _LabsPageState extends State<LabsPage> {
  final _prefs = AppPrefsSync.instance;

  bool _blurEffects = AppPrefsSync.instance.blurEffects;
  bool _pressScale = AppPrefsSync.instance.pressScale;
  bool _bouncingScroll = AppPrefsSync.instance.bouncingScroll;
  bool _pageTransitions = AppPrefsSync.instance.pageTransitions;
  bool _markdownHtmlScripts = AppPrefsSync.instance.markdownHtmlScripts;

  Future<void> _setFlag(String key, bool value, VoidCallback update) async {
    update();
    await _prefs.setBool(key, value);
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _blurEffects = false;
      _pressScale = false;
      _bouncingScroll = false;
      _pageTransitions = true;
      _markdownHtmlScripts = false;
    });
    await Future.wait([
      _prefs.setBool(AppPrefsSync.blurEffectsKey, false),
      _prefs.setBool(AppPrefsSync.pressScaleKey, false),
      _prefs.setBool(AppPrefsSync.bouncingScrollKey, false),
      _prefs.setBool(AppPrefsSync.pageTransitionsKey, true),
      _prefs.setBool(AppPrefsSync.markdownHtmlScriptsKey, false),
    ]);
    EdumaToast.success('Labs reset to defaults.');
  }

  @override
  Component build(BuildContext context) {
    final groups = [
      ProfileSettingsGroupData(
        caption: 'VISUAL & MOTION',
        tab: .settings,
        items: [
          ProfileSettingsItemData(
            icon: EdumaIcons.sparkles,
            title: 'Frosted blur effects',
            subtitle: 'Translucent glass backdrops across navigation and sheets',
            switchValue: _blurEffects,
            onToggle: (val) => unawaited(
              _setFlag(AppPrefsSync.blurEffectsKey, val, () => setState(() => _blurEffects = val)),
            ),
          ),
          ProfileSettingsItemData(
            icon: EdumaIcons.flash,
            title: 'Tactile press scale',
            subtitle: 'Subtle spring feedback when tapping cards and buttons',
            switchValue: _pressScale,
            onToggle: (val) => unawaited(
              _setFlag(AppPrefsSync.pressScaleKey, val, () => setState(() => _pressScale = val)),
            ),
          ),
          ProfileSettingsItemData(
            icon: EdumaIcons.arrowTransferVertical,
            title: 'Elastic overscroll',
            subtitle: 'Bouncing scroll physics in scrollable containers',
            switchValue: _bouncingScroll,
            onToggle: (val) => unawaited(
              _setFlag(AppPrefsSync.bouncingScrollKey, val, () => setState(() => _bouncingScroll = val)),
            ),
          ),
          ProfileSettingsItemData(
            icon: EdumaIcons.element4,
            title: 'Smooth page transitions',
            subtitle: 'Animate route changes across web tabs and detail views',
            switchValue: _pageTransitions,
            onToggle: (val) => unawaited(
              _setFlag(AppPrefsSync.pageTransitionsKey, val, () => setState(() => _pageTransitions = val)),
            ),
          ),
        ],
      ),
      ProfileSettingsGroupData(
        caption: 'NOTES & RENDERING',
        tab: .settings,
        items: [
          ProfileSettingsItemData(
            icon: EdumaIcons.noteText,
            title: 'Interactive HTML/script widgets in Markdown',
            subtitle: 'Allow sandboxed interactive widgets in AI responses and notes',
            switchValue: _markdownHtmlScripts,
            onToggle: (val) => unawaited(
              _setFlag(
                AppPrefsSync.markdownHtmlScriptsKey,
                val,
                () => setState(() => _markdownHtmlScripts = val),
              ),
            ),
          ),
        ],
      ),
    ];

    return adaptivePageScaffold(
      title: 'Labs',
      subtitle: 'Experimental preview flags',
      maxWidth: 680,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/profile',
      trailing: button(
        classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
        type: ButtonType.button,
        onClick: () => unawaited(_resetDefaults()),
        [.text('Reset defaults')],
      ),
      body: [
        div(classes: 'eduma-labs-page', [
          for (final grp in groups) profileSettingsGroupSection(grp),
        ]),
      ],
    );
  }
}

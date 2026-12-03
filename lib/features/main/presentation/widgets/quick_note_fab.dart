import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../space/data/space_detail_api.dart';
import '../../../space/data/space_detail_models.dart';
import '../../../space/logic/space_detail_actions.dart';
import '../../logic/main_actions.dart';

/// Desktop Quick Note FAB matching `QuickNoteFab` in `../eduma`:
/// clicking opens the user's preferred Quick Note (or newest note in Personal
/// Space, creating `"Quick Note"` if none exist); right-clicking opens a note
/// picker popover across Personal Space pages.
class QuickNoteFab extends StatefulComponent {
  const QuickNoteFab({super.key});

  @override
  State<QuickNoteFab> createState() => _QuickNoteFabState();
}

class _QuickNoteFabState extends State<QuickNoteFab> {
  bool _opening = false;
  bool _pickerOpen = false;
  bool _loadingPages = false;
  String? _personalSpaceId;
  List<SpacePage> _pages = const [];

  Future<({String spaceId, List<SpacePage> pages})> _resolvePersonal() async {
    final session = MainActions.currentSession ?? await MainActions.restoreSession();
    if (session == null) throw StateError('Not signed in.');
    final space = await MainActions.ensurePersonalSpace(currentUserId: session.userId);
    if (space == null) throw StateError('No personal space available.');
    final detail = await SpaceDetailActions.loadSpace(session, space.id);
    return (
      spaceId: space.id,
      pages: detail.pages.where((page) => !page.isArchived).toList(),
    );
  }

  Future<void> _openQuickNote() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _pickerOpen = false;
    });
    try {
      final resolved = await _resolvePersonal();
      _personalSpaceId = resolved.spaceId;
      _pages = resolved.pages;

      final preferredId = AppPrefsSync.instance.quickNotePageId;
      SpacePage? target;
      if (preferredId.isNotEmpty) {
        for (final page in resolved.pages) {
          if (page.id == preferredId) {
            target = page;
            break;
          }
        }
      }
      if (target == null) {
        final notes = resolved.pages.where((page) => page.pageType == .staticCanvas).toList();
        target = notes.isNotEmpty ? notes.first : (resolved.pages.isNotEmpty ? resolved.pages.first : null);
      }
      target ??= await SpaceDetailApi.instance.createPage(
        resolved.spaceId,
        title: 'Quick Note',
        pageType: .staticCanvas,
      );
      AppPrefsSync.instance.setString(AppPrefsSync.quickNotePageKey, target.id);
      if (!mounted) return;
      final path = target.pageType == .dynamicCanvas ? '/spacePageCanvas' : '/spacePageStatic';
      edumaNavigate(
        context,
        Uri(path: path, queryParameters: {'id': target.id, 'spaceId': resolved.spaceId}).toString(),
      );
    } catch (_) {
      EdumaToast.error('Could not open Quick Note right now.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _openPicker() async {
    setState(() {
      _pickerOpen = true;
      _loadingPages = _pages.isEmpty;
    });
    try {
      final resolved = await _resolvePersonal();
      if (!mounted) return;
      setState(() {
        _personalSpaceId = resolved.spaceId;
        _pages = resolved.pages;
        _loadingPages = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPages = false);
    }
  }

  Future<void> _createNewQuickNote() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _pickerOpen = false;
    });
    try {
      final spaceId = _personalSpaceId ?? (await _resolvePersonal()).spaceId;
      final now = DateTime.now();
      final title = 'Quick Note · ${now.month}/${now.day}';
      final created = await SpaceDetailApi.instance.createPage(
        spaceId,
        title: title,
        pageType: .staticCanvas,
      );
      AppPrefsSync.instance.setString(AppPrefsSync.quickNotePageKey, created.id);
      if (!mounted) return;
      edumaNavigate(
        context,
        Uri(path: '/spacePageStatic', queryParameters: {'id': created.id, 'spaceId': spaceId}).toString(),
      );
    } catch (_) {
      EdumaToast.error('Could not create a Quick Note.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Component build(BuildContext context) {
    final preferredId = AppPrefsSync.instance.quickNotePageId;
    return div(classes: 'eduma-quick-note-wrap', [
      if (_pickerOpen) ...[
        button(
          type: ButtonType.button,
          classes: 'eduma-quick-note-backdrop',
          attributes: {'aria-label': 'Close quick note picker'},
          onClick: () => setState(() => _pickerOpen = false),
          [],
        ),
        div(
          classes: 'eduma-quick-note-picker',
          attributes: {'role': 'menu', 'aria-label': 'Choose Quick Note'},
          [
            div(classes: 'eduma-quick-note-picker__head', [
              strong([.text('Quick note')]),
              button(
                type: ButtonType.button,
                classes: 'eduma-quick-note-picker__new',
                onClick: () => unawaited(_createNewQuickNote()),
                [edumaIcon(EdumaIcons.add, size: 15), span([.text('New note')])],
              ),
            ]),
            if (_loadingPages)
              p(classes: 'eduma-quick-note-picker__empty', [.text('Loading Personal Space…')])
            else if (_pages.isEmpty)
              p(classes: 'eduma-quick-note-picker__empty', [.text('No notes yet — tap New note.')])
            else
              for (final page in _pages.take(8))
                button(
                  type: ButtonType.button,
                  classes: page.id == preferredId
                      ? 'eduma-quick-note-picker__item is-selected'
                      : 'eduma-quick-note-picker__item',
                  onClick: () {
                    final sid = _personalSpaceId;
                    setState(() => _pickerOpen = false);
                    if (sid == null) return;
                    AppPrefsSync.instance.setString(AppPrefsSync.quickNotePageKey, page.id);
                    final path = page.pageType == .dynamicCanvas ? '/spacePageCanvas' : '/spacePageStatic';
                    edumaNavigate(
                      context,
                      Uri(path: path, queryParameters: {'id': page.id, 'spaceId': sid}).toString(),
                    );
                  },
                  [
                    edumaIcon(page.pageType == .dynamicCanvas ? EdumaIcons.canvas : EdumaIcons.note, size: 16),
                    span(classes: 'eduma-quick-note-picker__title', [.text(page.title)]),
                    if (page.id == preferredId) edumaIcon(EdumaIcons.tickCircleFilled, size: 15),
                  ],
                ),
          ],
        ),
      ],
      button(
        type: ButtonType.button,
        classes: 'eduma-quick-note-fab',
        disabled: _opening,
        attributes: {
          'aria-label': 'Quick note (right-click to choose page)',
          'title': 'Quick note (right-click to choose page)',
        },
        events: {
          'contextmenu': (event) {
            event.preventDefault();
            unawaited(_openPicker());
          },
        },
        onClick: () => unawaited(_openQuickNote()),
        [
          if (_opening)
            span(classes: 'eduma-spinner eduma-spinner--sm', const [])
          else
            edumaIcon(EdumaIcons.quickNote, size: 25),
        ],
      ),
    ]);
  }
}

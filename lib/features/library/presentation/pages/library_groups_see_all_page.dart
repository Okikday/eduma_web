import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../logic/library_actions.dart';
import '../widgets/library_dialogs.dart';

/// Full grid of user Book Groups & saved Library Collections (`/libraryGroupsSeeAll`).
class LibraryGroupsSeeAllPage extends StatefulComponent {
  const LibraryGroupsSeeAllPage({super.key});

  @override
  State<LibraryGroupsSeeAllPage> createState() => _LibraryGroupsSeeAllPageState();
}

class _LibraryGroupsSeeAllPageState extends State<LibraryGroupsSeeAllPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;

  List<LibraryGroup> _groups = const [];
  List<LibraryCollection> _savedCollections = const [];
  bool _newGroupOpen = false;

  @override
  void initState() {
    super.initState();
    final cached = EdumaMemoryCache.instance.library;
    if (cached != null) {
      _groups = cached.groups;
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = _groups.isEmpty;
      _sessionError = null;
    });
    try {
      final session = await MainActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      setState(() => _session = session);
      final res = await Future.wait([
        LibraryActions.loadGroups(),
        LibraryActions.loadSavedCollections(),
      ]);
      if (!mounted) return;
      setState(() {
        _groups = res[0] as List<LibraryGroup>;
        _savedCollections = res[1] as List<LibraryCollection>;
      });
    } on AuthApiException catch (err) {
      if (!mounted) return;
      setState(() => _sessionError = err.message);
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  @override
  Component build(BuildContext context) => adaptivePageScaffold(
    title: 'Your groups',
    subtitle: 'Folders and saved collections',
    maxWidth: 1120,
    showEdges: false,
    fullBleed: true,
    fallbackHref: '/library',
    trailing: button(
      classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
      type: ButtonType.button,
      onClick: () => setState(() => _newGroupOpen = true),
      [
        edumaIcon(EdumaIcons.folderAdd, size: 15),
        span([.text('New group')]),
      ],
    ),
    body: [
      appSessionGateBody(
        session: _session,
        loadingSession: _loadingSession,
        sessionError: _sessionError,
        onRetrySession: () => unawaited(_load()),
        builder: (_) => [
          if (_loading)
            div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
          else if (_groups.isEmpty && _savedCollections.isEmpty)
            appFeatureStateCard(
              icon: .book,
              title: 'No groups yet',
              message: 'Create a group to organise books by course, semester, or exam.',
              actionLabel: 'Create group',
              onAction: () => setState(() => _newGroupOpen = true),
            )
          else
            div(classes: 'eduma-library-groups__grid', [
              for (final grp in _groups)
                edumaLink(
                  to: '/libraryGroup?id=${Uri.encodeQueryComponent(grp.id)}',
                  classes: 'eduma-library__shelf-card eduma-library-groups__tile',
                  attributes: {
                    'style': '--shelf-start: ${grp.tint.startHex}; --shelf-end: ${grp.tint.endHex};',
                  },
                  children: [
                    div(classes: 'eduma-library__shelf-copy', [
                      strong([.text(grp.name)]),
                      span(classes: 'eduma-library__shelf-sub', [
                        .text(
                          grp.documentIds.isEmpty
                              ? 'Nothing here'
                              : '${grp.documentIds.length} ${grp.documentIds.length == 1 ? 'book' : 'books'}',
                        ),
                      ]),
                    ]),
                  ],
                ),
              for (final col in _savedCollections)
                edumaLink(
                  to: '/libraryCollection?id=${Uri.encodeQueryComponent(col.id)}',
                  classes: 'eduma-library__shelf-card eduma-library-groups__tile',
                  attributes: {
                    'style': '--shelf-start: ${col.tint.startHex}; --shelf-end: ${col.tint.endHex};',
                  },
                  children: [
                    div(classes: 'eduma-library__shelf-copy', [
                      span(classes: 'eduma-library__shelf-badge', [.text('COLLECTION')]),
                      strong([.text(col.title)]),
                      span(classes: 'eduma-library__shelf-sub', [
                        .text(col.documentCount > 0 ? '${col.documentCount} books' : 'Saved collection'),
                      ]),
                    ]),
                  ],
                ),
            ]),
        ],
      ),
    ],
    overlays: [
      LibraryNewGroupModal(
        open: _newGroupOpen,
        onClose: () => setState(() => _newGroupOpen = false),
        onCreated: (created) => setState(() => _groups = [created, ..._groups]),
      ),
    ],
  );
}

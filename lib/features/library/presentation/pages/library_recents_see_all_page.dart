import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_confirm_dialog.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/see_all_bottom_bar.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../logic/library_actions.dart';
import '../widgets/library_document_card.dart';
import '../widgets/library_reader_dialog.dart';

/// Full list of recently opened Library books (`/libraryRecentsSeeAll`).
class LibraryRecentsSeeAllPage extends StatefulComponent {
  const LibraryRecentsSeeAllPage({super.key});

  @override
  State<LibraryRecentsSeeAllPage> createState() => _LibraryRecentsSeeAllPageState();
}

class _LibraryRecentsSeeAllPageState extends State<LibraryRecentsSeeAllPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;

  List<LibraryDocument> _recents = const [];
  List<LibraryGroup> _groups = const [];
  String _query = '';
  LibraryDocument? _readingDoc;
  bool _confirmClearOpen = false;

  @override
  void initState() {
    super.initState();
    final cached = EdumaMemoryCache.instance.library;
    if (cached != null) {
      _recents = cached.recents;
      _groups = cached.groups;
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = _recents.isEmpty;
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
        LibraryActions.loadRecents(limit: 40),
        LibraryActions.loadGroups(),
      ]);
      if (!mounted) return;
      setState(() {
        _recents = res[0] as List<LibraryDocument>;
        _groups = res[1] as List<LibraryGroup>;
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

  Future<void> _removeOne(LibraryDocument doc) async {
    setState(() => _recents = _recents.where((item) => item.id != doc.id).toList());
    try {
      await LibraryActions.removeRecent(doc.id);
      EdumaToast.success('Removed “${doc.title}” from recents.');
    } catch (_) {
      EdumaToast.error('Could not remove item.');
    }
  }

  Future<void> _clearAll() async {
    try {
      await LibraryActions.clearRecents();
      if (!mounted) return;
      setState(() => _recents = const []);
      EdumaToast.success('Cleared reading recents.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not clear recents.');
    }
  }

  @override
  Component build(BuildContext context) {
    final term = _query.trim().toLowerCase();
    final visible = term.isEmpty
        ? _recents
        : _recents
              .where(
                (doc) =>
                    doc.title.toLowerCase().contains(term) ||
                    doc.author.toLowerCase().contains(term) ||
                    doc.category.toLowerCase().contains(term),
              )
              .toList();

    return adaptivePageScaffold(
      title: 'Recently opened',
      subtitle: _recents.isEmpty ? 'Reading history' : '${_recents.length} books',
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/library',
      trailing: _recents.isEmpty
          ? null
          : button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
              type: ButtonType.button,
              onClick: () => setState(() => _confirmClearOpen = true),
              [
                edumaIcon(EdumaIcons.delete, size: 15),
                span([.text('Clear all')]),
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
            else if (visible.isEmpty)
              appFeatureStateCard(
                icon: _query.trim().isNotEmpty ? .search : .book,
                title: _query.trim().isNotEmpty ? 'No matching recents' : 'No recently opened books',
                message: _query.trim().isNotEmpty
                    ? 'Try another search term.'
                    : 'Books you open in Library show up here for quick access.',
              )
            else
              div(classes: 'eduma-library__grid eduma-library__grid--seeall', [
                for (final doc in visible)
                  div(classes: 'eduma-library-shelf__item', [
                    libraryDocumentCard(
                      doc,
                      style: .normal,
                      onOpen: () => setState(() => _readingDoc = doc),
                    ),
                    button(
                      classes: 'eduma-library-shelf__remove-btn',
                      type: ButtonType.button,
                      attributes: {'aria-label': 'Remove ${doc.title}', 'title': 'Remove from recents'},
                      onClick: () => unawaited(_removeOne(doc)),
                      [edumaIcon(EdumaIcons.closePlain, size: 14)],
                    ),
                  ]),
              ]),
          ],
        ),
      ],
      bottomFloatingBar: _session != null && _recents.isNotEmpty
          ? seeAllBottomBar(
              query: _query,
              hintText: 'Search recents…',
              onQueryChanged: (val) => setState(() => _query = val),
              filterActive: false,
              filterMenuOpen: false,
              onToggleFilterMenu: () {},
              onCloseFilterMenu: () {},
              filterMenuChildren: const [],
            )
          : null,
      overlays: [
        EdumaConfirmDialog(
          id: 'eduma-clear-recents-dialog',
          open: _confirmClearOpen,
          title: 'Clear reading history?',
          message: 'Remove all recently opened books from this list?',
          confirmLabel: 'Clear all',
          destructive: true,
          onConfirm: _clearAll,
          onClose: () => setState(() => _confirmClearOpen = false),
        ),
        libraryDocumentReaderModal(
          document: _readingDoc,
          groups: _groups,
          onClose: () => setState(() => _readingDoc = null),
          onGroupUpdated: (updated) => setState(() {
            _groups = [for (final grp in _groups) grp.id == updated.id ? updated : grp];
          }),
        ),
      ],
    );
  }
}

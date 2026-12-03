import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/see_all_bottom_bar.dart';
import '../../../auth/logic/auth_actions.dart';
import '../../data/main_canvas.dart';
import '../../data/main_pinned_page.dart';
import '../../logic/main_actions.dart';
import '../widgets/app_tab_shell.dart';
import '../widgets/main_home_icons.dart';
import '../widgets/main_home_notices.dart';

/// Full list of pinned pages across spaces (`/pinnedPagesSeeAll`).
class PinnedPagesSeeAllPage extends StatefulComponent {
  const PinnedPagesSeeAllPage({super.key});

  @override
  State<PinnedPagesSeeAllPage> createState() => _PinnedPagesSeeAllPageState();
}

class _PinnedPagesSeeAllPageState extends State<PinnedPagesSeeAllPage> {
  EdumaSession? _session = AuthActions.currentSession;
  bool _loadingSession = AuthActions.currentSession == null;
  String? _sessionError;
  List<MainPinnedPage> _pages = const [];
  String _query = '';
  MainCanvasType? _typeFilter;
  bool _filterMenuOpen = false;
  Set<String> _unpinning = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = true;
      _sessionError = null;
      _error = null;
    });
    try {
      final session = await AuthActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      setState(() => _session = session);
      final spaces = EdumaMemoryCache.instance.home?.spaces ??
          (await MainActions.loadSpaces(page: 1, currentUserId: session.userId)).spaces;
      final pinned = await MainActions.loadPinnedPages(spaces);
      if (!mounted) return;
      setState(() => _pages = pinned);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _sessionError = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not load pinned pages right now.');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _unpin(MainPinnedPage page) async {
    if (_unpinning.contains(page.id)) return;
    setState(() => _unpinning = {..._unpinning, page.id});
    try {
      final remaining = _pages
          .where((item) => item.spaceId == page.spaceId && item.id != page.id)
          .map((item) => item.id)
          .toList();
      await MainActions.setSpacePinnedPageIds(page.spaceId, remaining);
      if (!mounted) return;
      setState(() {
        _pages = _pages.where((item) => !(item.spaceId == page.spaceId && item.id == page.id)).toList();
      });
      EdumaToast.show('Removed "${page.title}" from pinned pages.');
    } catch (_) {
      EdumaToast.error('Could not unpin page right now.');
    } finally {
      if (mounted) setState(() => _unpinning = _unpinning.where((id) => id != page.id).toSet());
    }
  }

  List<MainPinnedPage> get _visible {
    final q = _query.trim().toLowerCase();
    return _pages.where((page) {
      if (_typeFilter != null && page.type != _typeFilter) return false;
      if (q.isEmpty) return true;
      return page.title.toLowerCase().contains(q) || page.spaceTitle.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Component build(BuildContext context) {
    final visible = _visible;
    final hasActiveFilter = _typeFilter != null;

    return adaptivePageScaffold(
      title: 'Pinned pages',
      subtitle: '${_pages.length} pinned ${_pages.length == 1 ? 'page' : 'pages'} across your spaces',
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/main',
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final err?) mainHomeNotice(err, isError: true),
            if (_loading && _pages.isEmpty)
              div(classes: 'eduma-page-loading', [div(classes: 'eduma-spinner', const [])])
            else if (visible.isEmpty)
              appFeatureStateCard(
                icon: MainHomeIcon.pin,
                title: _query.trim().isNotEmpty || _typeFilter != null ? 'No matching pinned pages' : 'No pinned pages yet',
                message: _query.trim().isNotEmpty || _typeFilter != null
                    ? 'Try another search term or clear your filter.'
                    : 'Pin important notes and canvases inside any space to keep them one click away.',
              )
            else
              div(classes: 'eduma-see-all__list', [
                for (final page in visible) _pinnedTile(page),
              ]),
          ],
        ),
      ],
      bottomFloatingBar: _session != null && _pages.isNotEmpty
          ? seeAllBottomBar(
              query: _query,
              hintText: 'Search pinned pages…',
              onQueryChanged: (q) => setState(() => _query = q),
              filterActive: hasActiveFilter,
              filterMenuOpen: _filterMenuOpen,
              onToggleFilterMenu: () => setState(() => _filterMenuOpen = !_filterMenuOpen),
              onCloseFilterMenu: () => setState(() => _filterMenuOpen = false),
              filterMenuChildren: [
                seeAllFilterGroup('TYPE', [
                  seeAllFilterOption(
                    icon: EdumaIcons.layer,
                    label: 'All pinned',
                    selected: _typeFilter == null,
                    onTap: () => setState(() {
                      _typeFilter = null;
                      _filterMenuOpen = false;
                    }),
                  ),
                  seeAllFilterOption(
                    icon: EdumaIcons.canvas,
                    label: 'Canvases',
                    selected: _typeFilter == .dynamicCanvas,
                    onTap: () => setState(() {
                      _typeFilter = .dynamicCanvas;
                      _filterMenuOpen = false;
                    }),
                  ),
                  seeAllFilterOption(
                    icon: EdumaIcons.note,
                    label: 'Notes',
                    selected: _typeFilter == .staticPage,
                    onTap: () => setState(() {
                      _typeFilter = .staticPage;
                      _filterMenuOpen = false;
                    }),
                  ),
                ]),
              ],
            )
          : null,
    );
  }

  Component _pinnedTile(MainPinnedPage page) {
    final isDynamic = page.type == .dynamicCanvas;
    final meta = '${page.spaceTitle} · ${isDynamic ? 'Canvas' : 'Note'}';
    final busy = _unpinning.contains(page.id);

    return div(classes: 'eduma-recent-tile eduma-recent-tile--actionable', [
      edumaLink(
        to: page.viewerRoute,
        classes: 'eduma-recent-tile__link',
        children: [
          span(classes: 'eduma-recent-tile__cover', [
            if (page.previewUrl case final cover?)
              img(src: cover, alt: '')
            else
              span(classes: 'eduma-recent-tile__placeholder', [
                edumaIcon(isDynamic ? EdumaIcons.canvas : EdumaIcons.note, size: 22),
              ]),
          ]),
          span(classes: 'eduma-recent-tile__copy', [
            strong([.text(page.title)]),
            span(classes: 'eduma-recent-tile__meta', [.text(meta)]),
          ]),
        ],
      ),
      button(
        type: ButtonType.button,
        classes: 'eduma-icon-btn',
        disabled: busy,
        attributes: {'aria-label': 'Unpin ${page.title}', 'title': 'Unpin page'},
        onClick: () => unawaited(_unpin(page)),
        [edumaIcon(EdumaIcons.pinOff, size: 17)],
      ),
    ]);
  }
}

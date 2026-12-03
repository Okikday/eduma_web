import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/see_all_bottom_bar.dart';
import '../../../auth/logic/auth_actions.dart';
import '../../data/main_space.dart';
import '../../logic/main_actions.dart';
import '../../logic/main_space_query.dart';
import '../widgets/app_tab_shell.dart';
import '../widgets/main_home_icons.dart';
import '../widgets/main_home_notices.dart';
import '../widgets/main_home_space_context_menu.dart';
import '../widgets/main_home_spaces_section.dart';

/// Full list of pinned or recent spaces (`/pinnedSpacesSeeAll` & `/recentSpacesSeeAll`),
/// matching `PinnedSpacesSeeAllView` & `RecentSpacesSeeAllView` via `adaptivePageScaffold`.
class SpacesSeeAllPage extends StatefulComponent {
  const SpacesSeeAllPage({required this.pinnedOnly, super.key});

  final bool pinnedOnly;

  @override
  State<SpacesSeeAllPage> createState() => _SpacesSeeAllPageState();
}

class _SpacesSeeAllPageState extends State<SpacesSeeAllPage> {
  EdumaSession? _session = AuthActions.currentSession;
  bool _loadingSession = AuthActions.currentSession == null;
  String? _sessionError;
  List<MainSpace> _spaces = const [];
  String _query = '';
  MainSpaceFilter _filter = .all;
  MainSpaceSort _sort = .recent;
  bool _filterMenuOpen = false;
  Set<String> _pinningIds = const {};
  MainSpace? _menuSpace;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  int _searchGen = 0;
  Timer? _searchTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = true;
      _sessionError = null;
      _error = null;
      _page = 1;
    });

    try {
      final session = await AuthActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      setState(() => _session = session);
      if (component.pinnedOnly) {
        final home = await MainActions.loadHome(session);
        if (!mounted) return;
        setState(() {
          _spaces = home.pinnedSpaces;
          _hasMore = false;
        });
      } else {
        final pageResult = await MainActions.loadSpaces(
          page: 1,
          query: _query.trim(),
          currentUserId: session.userId,
        );
        if (!mounted) return;
        setState(() {
          _spaces = pageResult.spaces;
          _hasMore = pageResult.hasMore;
        });
      }
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _sessionError = error.message);
    } on MainApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load spaces right now.');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  void _onQueryChanged(String q) {
    _searchTimer?.cancel();
    setState(() => _query = q);
    if (component.pinnedOnly) return;
    final gen = ++_searchGen;
    _searchTimer = Timer(const Duration(milliseconds: 300), () async {
      final session = _session;
      if (session == null || !mounted || gen != _searchGen) return;
      setState(() => _loading = true);
      try {
        final res = await MainActions.loadSpaces(
          page: 1,
          query: q.trim(),
          currentUserId: session.userId,
        );
        if (!mounted || gen != _searchGen) return;
        setState(() {
          _spaces = res.spaces;
          _page = 1;
          _hasMore = res.hasMore;
        });
      } catch (_) {
      } finally {
        if (mounted && gen == _searchGen) setState(() => _loading = false);
      }
    });
  }

  Future<void> _loadMore() async {
    final session = _session;
    if (session == null || _loadingMore || !_hasMore || component.pinnedOnly) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = _page + 1;
      final res = await MainActions.loadSpaces(
        page: nextPage,
        query: _query.trim(),
        currentUserId: session.userId,
      );
      if (!mounted) return;
      final existingIds = _spaces.map((item) => item.id).toSet();
      setState(() {
        _spaces = [
          ..._spaces,
          for (final spaceItem in res.spaces)
            if (!existingIds.contains(spaceItem.id)) spaceItem,
        ];
        _page = nextPage;
        _hasMore = res.hasMore;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _togglePin(MainSpace space) async {
    if (_pinningIds.contains(space.id)) return;
    final nextPinned = !space.isPinned;
    setState(() => _pinningIds = {..._pinningIds, space.id});
    try {
      await MainActions.setSpacePinned(space.id, pinned: nextPinned);
      if (!mounted) return;
      setState(() {
        if (component.pinnedOnly && !nextPinned) {
          _spaces = _spaces.where((item) => item.id != space.id).toList();
        } else {
          _spaces = [
            for (final item in _spaces) item.id == space.id ? item.copyWith(isPinned: nextPinned) : item,
          ];
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not update pin state.');
    } finally {
      if (mounted) setState(() => _pinningIds = {..._pinningIds}..remove(space.id));
    }
  }

  List<MainSpace> get _visibleSpaces {
    final sorted = MainSpaceQuery.apply(
      _spaces,
      filter: _filter,
      sort: _sort,
    );
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return sorted;
    return sorted
        .where(
          (item) => item.title.toLowerCase().contains(q) || (item.description?.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  @override
  Component build(BuildContext context) {
    final visible = _visibleSpaces;
    final hasActiveFilter = _filter != .all || _sort != .recent;
    return adaptivePageScaffold(
      title: component.pinnedOnly ? 'Pinned' : 'Spaces',
      subtitle: '${_spaces.length} ${_spaces.length == 1 ? 'space' : 'spaces'}',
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
            if (_loading && _spaces.isEmpty)
              div(classes: 'eduma-page-loading', [
                div(classes: 'eduma-spinner', const []),
              ])
            else if (visible.isEmpty)
              appFeatureStateCard(
                icon: component.pinnedOnly ? .pin : .layer,
                title: _query.trim().isNotEmpty || _filter != .all
                    ? 'No matching spaces'
                    : (component.pinnedOnly ? 'No pinned spaces' : 'No spaces yet'),
                message: _query.trim().isNotEmpty || _filter != .all
                    ? 'Try another search term or adjust your filters.'
                    : (component.pinnedOnly
                          ? 'Right-click any space on Home to pin it here.'
                          : 'Create or join a space on Home to start collaborating.'),
              )
            else
              div(classes: 'eduma-see-all__list', [
                for (final space in visible)
                  mainHomeSpaceListCard(
                    space,
                    onOpenMenu: (selected) => setState(() => _menuSpace = selected),
                  ),
                if (_hasMore)
                  div(classes: 'main-home__load-more', [
                    button(
                      classes: 'main-home__load-more-button',
                      type: ButtonType.button,
                      disabled: _loadingMore,
                      onClick: () => unawaited(_loadMore()),
                      [
                        mainHomeIcon(.refresh),
                        .text(_loadingMore ? 'Loading…' : 'Load more spaces'),
                      ],
                    ),
                  ]),
              ]),
          ],
        ),
      ],
      bottomFloatingBar: _session != null && (_spaces.isNotEmpty || _query.isNotEmpty)
          ? seeAllBottomBar(
              query: _query,
              hintText: component.pinnedOnly ? 'Search pinned spaces…' : 'Search spaces…',
              onQueryChanged: _onQueryChanged,
              filterActive: hasActiveFilter,
              filterMenuOpen: _filterMenuOpen,
              onToggleFilterMenu: () => setState(() => _filterMenuOpen = !_filterMenuOpen),
              onCloseFilterMenu: () => setState(() => _filterMenuOpen = false),
              filterMenuChildren: [
                if (!component.pinnedOnly)
                  seeAllFilterGroup('SHOW', [
                    for (final f in MainSpaceFilter.values)
                      seeAllFilterOption(
                        icon: switch (f) {
                          .all => EdumaIcons.layer,
                          .owned => EdumaIcons.crown,
                          .joined => EdumaIcons.people,
                          .pinned => EdumaIcons.pin,
                        },
                        label: f.label,
                        selected: _filter == f,
                        onTap: () => setState(() {
                          _filter = f;
                          _filterMenuOpen = false;
                        }),
                      ),
                  ]),
                seeAllFilterGroup('SORT BY', [
                  for (final s in MainSpaceSort.values)
                    seeAllFilterOption(
                      icon: switch (s) {
                        .recent => EdumaIcons.clock,
                        .name => EdumaIcons.sort,
                        .date => EdumaIcons.calendar,
                        .accessed => EdumaIcons.eye,
                      },
                      label: s.label,
                      selected: _sort == s,
                      onTap: () => setState(() {
                        _sort = s;
                        _filterMenuOpen = false;
                      }),
                    ),
                ]),
                if (hasActiveFilter)
                  seeAllFilterGroup('ACTIONS', [
                    button(
                      classes: 'eduma-see-all-bar__menu-item eduma-see-all-bar__menu-reset',
                      type: ButtonType.button,
                      onClick: () => setState(() {
                        _filter = .all;
                        _sort = .recent;
                        _filterMenuOpen = false;
                      }),
                      [
                        span(
                          classes: 'eduma-see-all-bar__menu-icon',
                          [edumaIcon(EdumaIcons.refresh, size: 16)],
                        ),
                        span(
                          classes: 'eduma-see-all-bar__menu-label',
                          [.text('Reset filters')],
                        ),
                      ],
                    ),
                  ]),
              ],
            )
          : null,
      overlays: [
        if (_session != null)
          MainHomeSpaceContextMenuDialog(
            space: _menuSpace,
            pinning: _menuSpace != null && _pinningIds.contains(_menuSpace!.id),
            onClose: () => setState(() => _menuSpace = null),
            onTogglePin: (space) => unawaited(_togglePin(space)),
            onSpaceRemoved: (space) => setState(() {
              _spaces = _spaces.where((item) => item.id != space.id).toList();
            }),
          ),
      ],
    );
  }
}

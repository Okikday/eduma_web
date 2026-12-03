import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/see_all_bottom_bar.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';
import '../../logic/library_actions.dart';
import '../widgets/library_document_card.dart';
import '../widgets/library_reader_dialog.dart';
import '../widgets/library_shelves_section.dart';

/// Full catalog browse page (`/libraryBrowseSeeAll`).
class LibraryBrowseSeeAllPage extends StatefulComponent {
  const LibraryBrowseSeeAllPage({super.key});

  @override
  State<LibraryBrowseSeeAllPage> createState() => _LibraryBrowseSeeAllPageState();
}

class _LibraryBrowseSeeAllPageState extends State<LibraryBrowseSeeAllPage> {
  static const _pageLimit = 30;

  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;

  List<LibraryDocument> _documents = const [];
  List<LibraryGroup> _groups = const [];
  List<LibraryCollection> _collections = const [];
  List<String> _categories = const [];

  String _query = '';
  String _selectedCategory = '';
  LibraryShowFilter _showFilter = .everything;
  LibrarySort _sort = .popular;
  LibraryCardStyle _cardStyle = _parseStyle(AppPrefsSync.instance.libraryCardStyle);

  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  LibraryDocument? _readingDoc;
  Timer? _debounce;
  int _generation = 0;

  static LibraryCardStyle _parseStyle(String raw) {
    for (final style in LibraryCardStyle.values) {
      if (style.name == raw) return style;
    }
    return .tall;
  }

  @override
  void initState() {
    super.initState();
    final cached = EdumaMemoryCache.instance.library;
    if (cached != null) {
      _documents = cached.documents;
      _categories = cached.categories;
      _hasMore = cached.hasMore;
      _groups = cached.groups;
      _collections = cached.collections;
    }
    unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = _documents.isEmpty;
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
      await Future.wait([
        _loadCatalog(resetPage: true),
        _loadShelves(),
      ]);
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

  Future<void> _loadShelves() async {
    final res = await Future.wait([
      LibraryActions.loadGroups(),
      LibraryActions.loadCollections(),
    ]);
    if (!mounted) return;
    setState(() {
      _groups = res[0] as List<LibraryGroup>;
      _collections = res[1] as List<LibraryCollection>;
    });
  }

  Future<void> _loadCatalog({required bool resetPage}) async {
    final nextPage = resetPage ? 1 : _page + 1;
    final token = ++_generation;
    setState(() {
      if (resetPage) {
        _loading = _documents.isEmpty;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final res = await LibraryActions.loadDocuments(
        query: _query,
        category: _selectedCategory,
        sort: _sort,
        page: nextPage,
        limit: _pageLimit,
      );
      if (!mounted || token != _generation) return;
      final merged = resetPage ? res.documents : [..._documents, ...res.documents];
      setState(() {
        _documents = merged;
        _page = nextPage;
        _hasMore = res.hasMore;
        if (_query.trim().isEmpty && _selectedCategory.isEmpty) {
          _categories = res.categories.isNotEmpty
              ? res.categories
              : LibraryCatalogLogic.categoriesFrom(merged);
        }
      });
    } on AuthApiException catch (err) {
      if (!mounted || token != _generation) return;
      setState(() => _error = err.message);
    } finally {
      if (mounted && token == _generation) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _onQueryChanged(String val) {
    setState(() => _query = val);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(_loadCatalog(resetPage: true)));
  }

  @override
  Component build(BuildContext context) {
    var visibleDocs = _documents;
    if (_showFilter == .grouped && _groups.isNotEmpty) {
      final groupedIds = {for (final grp in _groups) ...grp.documentIds};
      visibleDocs = visibleDocs.where((doc) => groupedIds.contains(doc.id)).toList();
    } else if (_showFilter == .collections && _collections.isNotEmpty) {
      final shelves = {
        for (final col in _collections)
          if (col.shelf != null) col.shelf!.toLowerCase(),
      };
      visibleDocs = visibleDocs
          .where((doc) => doc.shelf != null && shelves.contains(doc.shelf!.toLowerCase()))
          .toList();
    }
    if (_sort == .title) {
      visibleDocs = [...visibleDocs]..sort((first, second) => first.title.compareTo(second.title));
    }

    return adaptivePageScaffold(
      title: 'Browse library',
      subtitle: 'All textbooks and study resources',
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/library',
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final msg?) mainHomeNotice(msg, isError: true),
            libraryFilterRow(
              categories: _categories,
              showFilter: _showFilter,
              selectedCategory: _selectedCategory,
              hasCollections: _collections.isNotEmpty,
              hasGroups: _groups.isNotEmpty,
              sort: _sort,
              cardStyle: _cardStyle,
              onSelectShow: (filter) {
                setState(() {
                  _showFilter = filter;
                  _selectedCategory = '';
                });
                unawaited(_loadCatalog(resetPage: true));
              },
              onSelectCategory: (cat) {
                setState(() {
                  _showFilter = .everything;
                  _selectedCategory = cat;
                });
                unawaited(_loadCatalog(resetPage: true));
              },
              onSelectSort: (sort) {
                setState(() => _sort = sort);
                unawaited(_loadCatalog(resetPage: true));
              },
              onSelectCardStyle: (style) {
                setState(() => _cardStyle = style);
                unawaited(AppPrefsSync.instance.setString(AppPrefsSync.libraryCardStyleKey, style.name));
              },
            ),
            if (visibleDocs.isEmpty && !_loading)
              appFeatureStateCard(
                icon: .book,
                title: 'No matching resources',
                message: 'Try clearing your search or category filter.',
                actionLabel: 'Reset filters',
                onAction: () {
                  setState(() {
                    _query = '';
                    _selectedCategory = '';
                    _showFilter = .everything;
                  });
                  unawaited(_loadCatalog(resetPage: true));
                },
              )
            else
              div(
                classes: _cardStyle == .wide
                    ? 'eduma-library__grid is-wide eduma-library__grid--seeall'
                    : 'eduma-library__grid eduma-library__grid--seeall',
                [
                  for (final doc in visibleDocs)
                    libraryDocumentCard(
                      doc,
                      style: _cardStyle,
                      onOpen: () => setState(() => _readingDoc = doc),
                    ),
                ],
              ),
            if (_hasMore)
              div(classes: 'main-home__load-more', [
                button(
                  classes: 'main-home__load-more-button',
                  type: ButtonType.button,
                  disabled: _loadingMore,
                  onClick: () => unawaited(_loadCatalog(resetPage: false)),
                  [
                    edumaIcon(EdumaIcons.refresh, size: 16),
                    .text(_loadingMore ? 'Loading…' : 'Load more resources'),
                  ],
                ),
              ]),
          ],
        ),
      ],
      bottomFloatingBar: _session != null
          ? seeAllBottomBar(
              query: _query,
              hintText: 'Search all library books…',
              onQueryChanged: _onQueryChanged,
              filterActive: false,
              filterMenuOpen: false,
              onToggleFilterMenu: () {},
              onCloseFilterMenu: () {},
              filterMenuChildren: const [],
            )
          : null,
      overlays: [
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

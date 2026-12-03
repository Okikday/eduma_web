import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_rich_text.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/flutter_embedded_page.dart';
import '../../../../core/presentation/see_all_bottom_bar.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';
import '../../data/ai_history_api.dart';
import '../../data/ai_history_models.dart';
import '../widgets/study_set_players.dart';

enum _AiViewMode { grouped, all }

enum _AiKindFilter {
  all('All'),
  chats('Chats'),
  quizzes('Quizzes'),
  flashcards('Flashcards'),
  written('Short answers');

  const _AiKindFilter(this.label);

  final String label;
}

/// Native AI chat & study-set history screen (`/assistantHistory`), matching
/// `AssistantHistoryView` in `../eduma`.
class AssistantHistoryPage extends StatefulComponent {
  const AssistantHistoryPage({this.conversationId, super.key});

  final String? conversationId;

  @override
  State<AssistantHistoryPage> createState() => _AssistantHistoryPageState();
}

class _AssistantHistoryPageState extends State<AssistantHistoryPage> {
  static const _pageSize = 50;

  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  List<AiHistoryEntry> _entries = const [];
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _nextCursor;
  int _page = 1;
  String? _error;

  String _query = '';
  _AiViewMode _view = .grouped;
  _AiKindFilter _filter = .all;
  bool _filterMenuOpen = false;

  AiHistoryGroup? _openGroup;
  AiHistoryEntry? _openEntry;
  bool _loadingDetail = false;
  Set<String> _deletingIds = const {};
  final Map<String, Timer> _pendingDeleteTimers = {};

  AiHistoryEntry? _renamingEntry;
  String _renameDraft = '';
  bool _savingRename = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    for (final timer in _pendingDeleteTimers.values) {
      timer.cancel();
    }
    _pendingDeleteTimers.clear();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _loading = true;
      _sessionError = null;
      _error = null;
    });
    try {
      final session = await MainActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      setState(() => _session = session);
      final pageRes = await AiHistoryApi.instance.listHistory(
        limit: _pageSize,
        page: 1,
        includeConversation: false,
      );
      if (!mounted) return;
      setState(() {
        _entries = pageRes.items;
        _hasMore = pageRes.hasMore;
        _nextCursor = pageRes.nextCursor;
        _page = 1;
      });
      final requestedId = component.conversationId?.trim();
      if (requestedId != null && requestedId.isNotEmpty) {
        await _openRequestedConversation(requestedId);
      }
    } on AuthApiException catch (err) {
      if (!mounted) return;
      setState(() => _error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load AI chat history right now.');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    final nextPage = _page + 1;
    try {
      final pageRes = await AiHistoryApi.instance.listHistory(
        limit: _pageSize,
        page: nextPage,
        cursor: _nextCursor,
        includeConversation: false,
      );
      if (!mounted) return;
      final existingIds = {for (final item in _entries) item.id};
      final appended = [
        ..._entries,
        for (final item in pageRes.items)
          if (!existingIds.contains(item.id)) item,
      ];
      setState(() {
        _entries = appended;
        _hasMore = pageRes.hasMore;
        _nextCursor = pageRes.nextCursor;
        _page = nextPage;
      });
    } catch (_) {
      if (mounted) EdumaToast.error('Could not load earlier chats.');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _openRequestedConversation(String requestedId) async {
    for (final entry in _entries) {
      if (entry.id == requestedId) {
        unawaited(_openConversation(entry));
        return;
      }
    }
    try {
      final fetched = await AiHistoryApi.instance.getConversation(requestedId);
      if (!mounted) return;
      if (fetched != null) {
        setState(() {
          _entries = [fetched, ..._entries];
          _openEntry = fetched;
        });
      } else {
        setState(() => _error = 'This AI conversation is no longer available.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'This AI conversation is no longer available.');
    }
  }

  @override
  void didUpdateComponent(covariant AssistantHistoryPage oldComponent) {
    super.didUpdateComponent(oldComponent);
    final requestedId = component.conversationId?.trim();
    if (oldComponent.conversationId?.trim() == requestedId) return;
    if (requestedId == null || requestedId.isEmpty) {
      setState(() {
        _openEntry = null;
        _error = null;
      });
      return;
    }
    if (!_loading && !_loadingSession) {
      unawaited(_openRequestedConversation(requestedId));
    }
  }

  Future<void> _openConversation(AiHistoryEntry entry) async {
    setState(() {
      _openEntry = entry;
      _loadingDetail = entry.messages.isEmpty && entry.questions.isEmpty;
      _error = null;
    });
    try {
      final full = await AiHistoryApi.instance.getConversation(entry.id);
      if (!mounted || _openEntry?.id != entry.id || full == null) return;
      setState(() {
        _openEntry = full;
        _entries = [for (final item in _entries) item.id == full.id ? full : item];
      });
    } catch (_) {
      // Keep summary if detail fails.
    } finally {
      if (mounted && _openEntry?.id == entry.id) {
        setState(() => _loadingDetail = false);
      }
    }
  }

  void _deleteConversation(AiHistoryEntry entry) {
    if (_deletingIds.contains(entry.id)) return;
    final previousEntries = _entries;
    final previousGroup = _openGroup;
    final previousOpenEntry = _openEntry;

    setState(() {
      _deletingIds = {..._deletingIds, entry.id};
      _entries = _entries.where((item) => item.id != entry.id).toList();
      if (_openEntry?.id == entry.id) _openEntry = null;
      if (_openGroup != null) {
        final remaining = _openGroup!.entries.where((item) => item.id != entry.id).toList();
        _openGroup = remaining.isEmpty
            ? null
            : AiHistoryGroup(
                key: _openGroup!.key,
                title: _openGroup!.title,
                entries: remaining,
              );
      }
    });

    _pendingDeleteTimers[entry.id]?.cancel();
    _pendingDeleteTimers[entry.id] = Timer(const Duration(milliseconds: 4500), () async {
      _pendingDeleteTimers.remove(entry.id);
      try {
        await AiHistoryApi.instance.deleteConversation(entry.id);
      } catch (_) {
        if (!mounted) return;
        setState(() => _entries = previousEntries);
        EdumaToast.error('Could not delete “${entry.displayTitle}”.');
      } finally {
        if (mounted) {
          setState(() => _deletingIds = {..._deletingIds}..remove(entry.id));
        }
      }
    });

    EdumaToast.show(
      'Deleted “${entry.displayTitle}”',
      actionLabel: 'Undo',
      onAction: () {
        _pendingDeleteTimers.remove(entry.id)?.cancel();
        if (!mounted) return;
        setState(() {
          _entries = previousEntries;
          _openGroup = previousGroup;
          _openEntry = previousOpenEntry;
          _deletingIds = {..._deletingIds}..remove(entry.id);
        });
      },
    );
  }

  Future<void> _submitRename() async {
    final target = _renamingEntry;
    final nextTitle = _renameDraft.trim();
    if (target == null || nextTitle.isEmpty || _savingRename) return;
    setState(() => _savingRename = true);
    try {
      final updated = await AiHistoryApi.instance.putHistoryItem(target.id, {
        'title': nextTitle,
      });
      if (!mounted) return;
      final merged = updated ?? target.copyWith(title: nextTitle);
      setState(() {
        _entries = [for (final item in _entries) item.id == target.id ? merged : item];
        if (_openEntry?.id == target.id) _openEntry = merged;
        if (_openGroup != null) {
          _openGroup = AiHistoryGroup(
            key: _openGroup!.key,
            title: _openGroup!.title,
            entries: [
              for (final item in _openGroup!.entries) item.id == target.id ? merged : item,
            ],
          );
        }
        _renamingEntry = null;
      });
      EdumaToast.success('Title updated.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not rename item.');
    } finally {
      if (mounted) setState(() => _savingRename = false);
    }
  }

  int _countForFilter(_AiKindFilter kindFilter) => switch (kindFilter) {
    .all => _entries.length,
    .chats => _entries.where((entry) => entry.kind == .chat).length,
    .quizzes => _entries.where((entry) => entry.kind == .quiz).length,
    .flashcards => _entries.where((entry) => entry.kind == .flashcards).length,
    .written => _entries.where((entry) => entry.kind == .written).length,
  };

  List<AiHistoryEntry> get _filteredEntries {
    final q = _query.trim().toLowerCase();
    return _entries.where((entry) {
      final matchesKind = switch (_filter) {
        .all => true,
        .chats => entry.kind == .chat,
        .quizzes => entry.kind == .quiz,
        .flashcards => entry.kind == .flashcards,
        .written => entry.kind == .written,
      };
      if (!matchesKind) return false;
      if (q.isEmpty) return true;
      return entry.displayTitle.toLowerCase().contains(q) ||
          entry.preview.toLowerCase().contains(q) ||
          (entry.source.spaceTitle?.toLowerCase().contains(q) ?? false) ||
          (entry.source.pageTitle?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  List<AiHistoryGroup> _buildGroups(List<AiHistoryEntry> items) {
    final byKey = <String, List<AiHistoryEntry>>{};
    final titles = <String, String>{};
    for (final entry in items) {
      final key = entry.source.groupKey;
      titles[key] ??= entry.source.groupTitle;
      (byKey[key] ??= []).add(entry);
    }
    final groups = [
      for (final mapEntry in byKey.entries)
        AiHistoryGroup(
          key: mapEntry.key,
          title: titles[mapEntry.key] ?? 'General & other',
          entries: mapEntry.value,
        ),
    ];
    groups.sort((first, second) => second.updatedAt.compareTo(first.updatedAt));
    return groups;
  }

  @override
  Component build(BuildContext context) {
    final filtered = _filteredEntries;
    final flat = _query.trim().isNotEmpty || _view == .all;
    final groups = flat ? const <AiHistoryGroup>[] : _buildGroups(filtered);
    final hasActiveFilter = _view != .grouped || _filter != .all;

    return adaptivePageScaffold(
      title: 'AI chats',
      subtitle: _entries.isEmpty
          ? 'Chats and study sets'
          : '${_entries.length} ${_entries.length == 1 ? 'item' : 'items'}',
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/main',
      trailing: _session == null
          ? null
          : button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
              type: ButtonType.button,
              onClick: () => openAiChatOverlay(context),
              [
                edumaIcon(EdumaIcons.sparkles, size: 15),
                span([.text('New chat')]),
              ],
            ),
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final err?) mainHomeNotice(err, isError: true),
            if (_entries.isNotEmpty)
              div(classes: 'ai-history__filter-strip', [
                for (final filterKind in _AiKindFilter.values)
                  button(
                    classes: _filter == filterKind ? 'ai-history__chip is-active' : 'ai-history__chip',
                    type: ButtonType.button,
                    onClick: () => setState(() => _filter = filterKind),
                    [
                      .text('${filterKind.label} (${_countForFilter(filterKind)})'),
                    ],
                  ),
              ]),
            if (_loading && _entries.isEmpty)
              div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
            else if (_entries.isEmpty)
              appFeatureStateCard(
                icon: .ai,
                title: 'No AI chats yet',
                message: 'Ask the assistant on a canvas or a document. Your conversations and study sets sync here.',
                actionLabel: 'New chat',
                onAction: () => openAiChatOverlay(context),
              )
            else if ((flat && filtered.isEmpty) || (!flat && groups.isEmpty))
              appFeatureStateCard(
                icon: _query.trim().isNotEmpty ? .search : .ai,
                title: _query.trim().isNotEmpty ? 'No matching chats' : 'No ${_filter.label.toLowerCase()} yet',
                message: _query.trim().isNotEmpty
                    ? 'Try another search term or switch filters.'
                    : 'Switch filter or start a new study session with the assistant.',
                actionLabel: 'Reset filters',
                onAction: () => setState(() {
                  _query = '';
                  _filter = .all;
                  _view = .grouped;
                }),
              )
            else if (!flat)
              div(classes: 'ai-history__list', [
                for (final group in groups) _groupCard(group),
              ])
            else
              div(classes: 'ai-history__list', [
                for (final entry in filtered) _chatCard(entry),
              ]),
            if (_hasMore && _entries.isNotEmpty)
              div(classes: 'main-home__load-more', [
                button(
                  classes: 'main-home__load-more-button',
                  type: ButtonType.button,
                  disabled: _loadingMore,
                  onClick: () => unawaited(_loadMore()),
                  [
                    edumaIcon(EdumaIcons.refresh, size: 16),
                    .text(_loadingMore ? 'Loading…' : 'Load earlier chats'),
                  ],
                ),
              ]),
          ],
        ),
      ],
      bottomFloatingBar: _session != null && _entries.isNotEmpty
          ? seeAllBottomBar(
              query: _query,
              hintText: 'Search AI chats…',
              onQueryChanged: (q) => setState(() => _query = q),
              filterFirst: true,
              filterActive: hasActiveFilter,
              filterMenuOpen: _filterMenuOpen,
              onToggleFilterMenu: () => setState(() => _filterMenuOpen = !_filterMenuOpen),
              onCloseFilterMenu: () => setState(() => _filterMenuOpen = false),
              filterMenuChildren: [
                seeAllFilterGroup('VIEW', [
                  seeAllFilterOption(
                    icon: EdumaIcons.layer,
                    label: 'Grouped by space',
                    selected: _view == .grouped,
                    onTap: () => setState(() {
                      _view = .grouped;
                      _filterMenuOpen = false;
                    }),
                  ),
                  seeAllFilterOption(
                    icon: EdumaIcons.list,
                    label: 'All items',
                    selected: _view == .all,
                    onTap: () => setState(() {
                      _view = .all;
                      _filterMenuOpen = false;
                    }),
                  ),
                ]),
                seeAllFilterGroup('TYPE', [
                  for (final k in _AiKindFilter.values)
                    seeAllFilterOption(
                      icon: switch (k) {
                        .all => EdumaIcons.sparkles,
                        .chats => EdumaIcons.messages2,
                        .quizzes => EdumaIcons.tickCircle,
                        .flashcards => EdumaIcons.element4,
                        .written => EdumaIcons.edit,
                      },
                      label: '${k.label} (${_countForFilter(k)})',
                      selected: _filter == k,
                      onTap: () => setState(() {
                        _filter = k;
                        _filterMenuOpen = false;
                      }),
                    ),
                ]),
              ],
            )
          : null,
      overlays: [
        if (_openGroup case final group?) _groupSheet(group),
        if (_openEntry case final entry?) _conversationModal(context, entry),
        if (_renamingEntry != null)
          EdumaSheetDialog(
            id: 'ai-rename-dialog',
            open: true,
            title: 'Rename conversation',
            onClose: () => setState(() => _renamingEntry = null),
            body: [
              div(classes: 'eduma-modal__field', [
                label(htmlFor: 'ai-rename-input', [.text('Title')]),
                input<String>(
                  id: 'ai-rename-input',
                  classes: 'eduma-modal__input',
                  type: InputType.text,
                  value: _renameDraft,
                  onInput: (val) => setState(() => _renameDraft = val),
                ),
              ]),
            ],
            footer: [
              button(
                type: ButtonType.button,
                classes: 'eduma-modal__btn',
                disabled: _savingRename,
                onClick: () => setState(() => _renamingEntry = null),
                [.text('Cancel')],
              ),
              button(
                type: ButtonType.button,
                classes: 'eduma-modal__btn eduma-modal__btn--primary',
                disabled: _savingRename || _renameDraft.trim().isEmpty,
                onClick: () => unawaited(_submitRename()),
                [.text(_savingRename ? 'Saving…' : 'Save')],
              ),
            ],
          ),
      ],
    );
  }

  Component _groupCard(AiHistoryGroup group) {
    final latest = group.entries.first;
    final thumbUrl = latest.source.thumbnailUrl;
    return button(
      classes: 'ai-history__card',
      type: ButtonType.button,
      onClick: () => setState(() => _openGroup = group),
      [
        span(classes: 'ai-history__leading ai-history__leading--group', [
          if (thumbUrl != null && thumbUrl.isNotEmpty)
            img(src: thumbUrl, alt: '', classes: 'ai-history__leading-img')
          else
            edumaIcon(
              group.key.startsWith('space:')
                  ? EdumaIcons.layer
                  : group.key.startsWith('doc:')
                  ? EdumaIcons.book1
                  : EdumaIcons.sparkles,
              size: 22,
            ),
        ]),
        div(classes: 'ai-history__copy', [
          strong(classes: 'ai-history__title', [.text(group.title)]),
          span(classes: 'ai-history__preview', [.text(latest.displayTitle)]),
          div(classes: 'ai-history__meta-row', [
            span(classes: 'ai-history__counts', [.text(group.countsLabel)]),
            span(classes: 'ai-history__dot', [.text('·')]),
            span(classes: 'ai-history__when', [.text(aiRelativeTimeLabel(group.updatedAt))]),
          ]),
        ]),
        span(classes: 'ai-history__chevron', [
          edumaIcon(EdumaIcons.chevronRight, size: 16),
        ]),
      ],
    );
  }

  Component _chatCard(AiHistoryEntry entry) {
    final previewText = entry.kind.isStudy
        ? (entry.statsLabel ?? '')
        : (entry.preview.isEmpty ? '' : (entry.isPreviewFromUser ? 'You: ${entry.preview}' : entry.preview));
    final thumbUrl = entry.source.thumbnailUrl;
    return div(classes: 'ai-history__card-wrap', [
      button(
        classes: 'ai-history__card',
        type: ButtonType.button,
        onClick: () => unawaited(_openConversation(entry)),
        [
          span(classes: 'ai-history__leading', [
            if (thumbUrl != null && thumbUrl.isNotEmpty)
              img(src: thumbUrl, alt: '', classes: 'ai-history__leading-img')
            else
              edumaIcon(switch (entry.kind) {
                .chat => EdumaIcons.messages2,
                .quiz => EdumaIcons.tickCircle,
                .flashcards => EdumaIcons.element4,
                .written => EdumaIcons.edit,
              }, size: 22),
          ]),
          div(classes: 'ai-history__copy', [
            div(classes: 'ai-history__title-row', [
              strong(classes: 'ai-history__title', [.text(entry.displayTitle)]),
              span(classes: 'ai-history__when', [.text(aiRelativeTimeLabel(entry.updatedAt))]),
            ]),
            if (previewText.isNotEmpty) span(classes: 'ai-history__preview', [.text(previewText)]),
            if (entry.breadcrumbLabel.isNotEmpty) span(classes: 'ai-history__crumb', [.text(entry.breadcrumbLabel)]),
          ]),
        ],
      ),
      button(
        classes: 'ai-history__delete-btn',
        type: ButtonType.button,
        attributes: {'aria-label': 'Rename ${entry.displayTitle}', 'title': 'Rename'},
        onClick: () => setState(() {
          _renamingEntry = entry;
          _renameDraft = entry.displayTitle;
        }),
        [edumaIcon(EdumaIcons.edit, size: 15)],
      ),
      button(
        classes: 'ai-history__delete-btn',
        type: ButtonType.button,
        disabled: _deletingIds.contains(entry.id),
        attributes: {'aria-label': 'Delete ${entry.displayTitle}', 'title': 'Delete'},
        onClick: () => _deleteConversation(entry),
        [edumaIcon(EdumaIcons.delete, size: 16)],
      ),
    ]);
  }

  Component _groupSheet(AiHistoryGroup group) => div(
    classes: 'ai-history__overlay ai-history__overlay--group',
    attributes: {'role': 'dialog', 'aria-modal': 'true', 'aria-label': group.title},
    events: {
      'click': (e) {
        if (e.target == e.currentTarget) setState(() => _openGroup = null);
      },
    },
    [
      div(classes: 'ai-history__overlay-panel ai-history__overlay-panel--group', [
        div(classes: 'space-detail__modal-head', [
          div([
            h2([.text(group.title)]),
            p([.text(group.countsLabel)]),
          ]),
          button(
            classes: 'space-detail__modal-close',
            type: ButtonType.button,
            attributes: {'aria-label': 'Close'},
            onClick: () => setState(() => _openGroup = null),
            [edumaIcon(EdumaIcons.closePlain, size: 18)],
          ),
        ]),
        div(classes: 'space-detail__modal-body ai-history__sheet-list', [
          for (final entry in group.entries) _chatCard(entry),
        ]),
      ]),
    ],
  );

  Component _conversationModal(BuildContext context, AiHistoryEntry entry) {
    final sourceSpaceId = entry.source.spaceId;
    final sourcePageId = entry.source.pageId;
    final pageRoute = (sourceSpaceId != null && sourcePageId != null)
        ? Uri(
            path: entry.source.isCanvas ? '/spacePageCanvas' : '/spacePageStatic',
            queryParameters: {'id': sourcePageId, 'spaceId': sourceSpaceId},
          ).toString()
        : null;

    return div(
      classes: 'ai-history__overlay ai-history__overlay--conversation',
      attributes: {'role': 'dialog', 'aria-modal': 'true', 'aria-label': entry.displayTitle},
      events: {
        'click': (e) {
          if (e.target == e.currentTarget) setState(() => _openEntry = null);
        },
      },
      [
        div(classes: 'ai-history__overlay-panel ai-history__overlay-panel--conversation', [
          div(classes: 'space-detail__modal-head', [
            div(classes: 'ai-history__dialog-head-copy', [
              h2([.text(entry.displayTitle)]),
              p([
                .text(
                  entry.breadcrumbLabel.isEmpty
                      ? aiRelativeTimeLabel(entry.updatedAt)
                      : '${entry.breadcrumbLabel} · ${aiRelativeTimeLabel(entry.updatedAt)}',
                ),
              ]),
            ]),
            div(classes: 'space-detail__modal-head-actions', [
              if (entry.kind == .chat)
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                  type: ButtonType.button,
                  onClick: () => openAiChatOverlay(context, conversationId: entry.id),
                  [
                    edumaIcon(EdumaIcons.sparkles, size: 14),
                    span([.text('Continue chat')]),
                  ],
                ),
              if (pageRoute != null)
                edumaLink(
                  to: pageRoute,
                  classes: 'eduma-desktop-pill eduma-desktop-pill--tonal',
                  children: [
                    edumaIcon(entry.source.isCanvas ? EdumaIcons.canvas : EdumaIcons.note, size: 14),
                    span([.text(entry.source.isCanvas ? 'Open canvas' : 'Open page')]),
                  ],
                ),
              button(
                classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                type: ButtonType.button,
                attributes: {'aria-label': 'Rename', 'title': 'Rename'},
                onClick: () => setState(() {
                  _renamingEntry = entry;
                  _renameDraft = entry.displayTitle;
                }),
                [edumaIcon(EdumaIcons.edit, size: 14)],
              ),
              button(
                classes: 'space-detail__modal-close',
                type: ButtonType.button,
                attributes: {'aria-label': 'Close conversation'},
                onClick: () => setState(() => _openEntry = null),
                [edumaIcon(EdumaIcons.closePlain, size: 18)],
              ),
            ]),
          ]),
          div(classes: 'space-detail__modal-body ai-history__thread', [
            if (_loadingDetail)
              div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
            else if (entry.questions.isNotEmpty)
              AiStudySetPlayer(entry: entry)
            else if (entry.messages.isNotEmpty)
              for (final msg in entry.messages)
                div(
                  classes: msg.isUser ? 'ai-history__bubble is-user' : 'ai-history__bubble is-assistant',
                  [
                    span(classes: 'ai-history__bubble-role', [
                      .text(msg.isUser ? 'You' : 'Eduma AI'),
                    ]),
                    if (msg.isUser) p([.text(msg.content)]) else ...edumaRenderMarkdownBlocks(msg.content),
                  ],
                )
            else if (entry.preview.isNotEmpty)
              div(classes: 'ai-history__bubble is-assistant', [
                p([.text(entry.preview)]),
              ])
            else
              p(classes: 'ai-history__empty-note', [.text('No saved messages in this entry.')]),
          ]),
        ]),
      ],
    );
  }
}

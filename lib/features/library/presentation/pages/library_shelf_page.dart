import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_confirm_dialog.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/share_out_actions.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../main/presentation/widgets/main_home_notices.dart';
import '../../logic/library_actions.dart';
import '../widgets/library_dialogs.dart';
import '../widgets/library_document_card.dart';
import '../widgets/library_reader_dialog.dart';

/// Renders either a user Book Group (`/libraryGroup?id=...`) or a curated
/// Library Collection (`/libraryCollection?id=...` or `/library/collections/:id`).
class LibraryShelfPage extends StatefulComponent {
  const LibraryShelfPage({
    this.groupId,
    this.collectionId,
    super.key,
  });

  final String? groupId;
  final String? collectionId;

  @override
  State<LibraryShelfPage> createState() => _LibraryShelfPageState();
}

class _LibraryShelfPageState extends State<LibraryShelfPage> {
  EdumaSession? _session = MainActions.currentSession;
  bool _loadingSession = MainActions.currentSession == null;
  String? _sessionError;
  bool _loading = true;
  String? _error;

  LibraryGroup? _group;
  List<LibraryGroup> _allGroups = const [];
  LibraryCollectionDetail? _collectionDetail;
  LibraryReviewSummary _reviews = const LibraryReviewSummary();
  List<LibraryDocument> _documents = const [];

  LibraryDocument? _readingDoc;
  bool _editOpen = false;
  bool _confirmDeleteOpen = false;
  bool _savingSaveToggle = false;
  bool _ratingBusy = false;

  bool get _isCollection => (component.collectionId ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateComponent(covariant LibraryShelfPage oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.groupId != component.groupId ||
        oldComponent.collectionId != component.collectionId) {
      unawaited(_load());
    }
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

      if (_isCollection) {
        final colId = component.collectionId!.trim();
        final res = await Future.wait<Object?>([
          LibraryActions.loadCollectionDetail(colId),
          LibraryActions.loadCollectionReviews(colId),
          LibraryActions.loadGroups(),
        ]);
        if (!mounted) return;
        final detail = res[0] as LibraryCollectionDetail?;
        final rev = res[1] as LibraryReviewSummary;
        final groups = res[2] as List<LibraryGroup>;
        setState(() {
          _collectionDetail = detail;
          _documents = detail?.documents ?? const [];
          _reviews = rev;
          _allGroups = groups;
          if (detail == null) _error = 'This collection was not found.';
        });
      } else {
        final gId = (component.groupId ?? '').trim();
        final res = await Future.wait<Object?>([
          LibraryActions.loadGroups(),
          LibraryActions.loadDocuments(limit: 80),
          LibraryActions.loadRecents(limit: 40),
        ]);
        if (!mounted) return;
        final groups = res[0] as List<LibraryGroup>;
        final catalogDocs = (res[1] as LibraryDocumentsPageResult).documents;
        final recentDocs = res[2] as List<LibraryDocument>;
        LibraryGroup? found;
        for (final grp in groups) {
          if (grp.id == gId) {
            found = grp;
            break;
          }
        }
        final byId = <String, LibraryDocument>{
          for (final doc in recentDocs) doc.id: doc,
          for (final doc in catalogDocs) doc.id: doc,
        };
        setState(() {
          _allGroups = groups;
          _group = found;
          if (found == null) {
            _documents = const [];
            _error = 'This group was not found.';
          } else {
            _documents = [
              for (final docId in found.documentIds)
                if (byId[docId] case final doc?) doc,
            ];
          }
        });
      }
    } on AuthApiException catch (err) {
      if (!mounted) return;
      setState(() => _error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load this shelf right now.');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSession = false;
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleSaveCollection() async {
    final detail = _collectionDetail;
    if (detail == null || _savingSaveToggle) return;
    setState(() => _savingSaveToggle = true);
    final nextSaved = !detail.saved;
    try {
      if (nextSaved) {
        await LibraryActions.saveCollection(detail.collection.id);
      } else {
        await LibraryActions.unsaveCollection(detail.collection.id);
      }
      if (!mounted) return;
      setState(() {
        _collectionDetail = LibraryCollectionDetail(
          collection: detail.collection.copyWith(isSaved: nextSaved),
          documents: detail.documents,
          saved: nextSaved,
        );
      });
      EdumaToast.success(nextSaved ? 'Saved to Your groups.' : 'Removed from Your groups.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not update saved state.');
    } finally {
      if (mounted) setState(() => _savingSaveToggle = false);
    }
  }

  Future<void> _rateCollection(int stars) async {
    final detail = _collectionDetail;
    if (detail == null || _ratingBusy) return;
    setState(() => _ratingBusy = true);
    try {
      final updated = await LibraryActions.rateCollection(detail.collection.id, stars);
      if (!mounted) return;
      setState(() => _reviews = updated);
      EdumaToast.success('Saved $stars-star rating.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not save rating.');
    } finally {
      if (mounted) setState(() => _ratingBusy = false);
    }
  }

  Future<void> _removeBookFromGroup(LibraryDocument doc) async {
    final grp = _group;
    if (grp == null) return;
    final nextIds = [for (final id in grp.documentIds) if (id != doc.id) id];
    try {
      final saved = await LibraryActions.saveGroup(
        id: grp.id,
        name: grp.name,
        tint: grp.tint,
        documentIds: nextIds,
      );
      if (!mounted) return;
      final updated = saved ?? grp.copyWith(documentIds: nextIds);
      setState(() {
        _group = updated;
        _documents = _documents.where((item) => item.id != doc.id).toList();
      });
      EdumaToast.success('Removed “${doc.title}”.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not update group.');
    }
  }

  Future<void> _deleteGroup(BuildContext context) async {
    final grp = _group;
    if (grp == null) return;
    await LibraryActions.deleteGroup(grp.id);
    if (!mounted) return;
    EdumaToast.success('Deleted “${grp.name}”.');
    edumaNavigate(context, '/library', replace: true);
  }

  @override
  Component build(BuildContext context) {
    final titleText = _isCollection
        ? (_collectionDetail?.collection.title ?? 'Collection')
        : (_group?.name ?? 'Book group');
    final subtitleText = _isCollection
        ? (_collectionDetail?.collection.description.isNotEmpty == true
              ? _collectionDetail!.collection.description
              : '${_documents.length} books')
        : '${_documents.length} ${_documents.length == 1 ? 'book' : 'books'}';

    return adaptivePageScaffold(
      title: titleText,
      subtitle: _loading ? null : subtitleText,
      maxWidth: 1120,
      showEdges: false,
      fullBleed: true,
      fallbackHref: '/library',
      trailing: _session == null || _loading
          ? null
          : div(classes: 'eduma-library-shelf__actions', [
              if (_isCollection && _collectionDetail != null) ...[
                button(
                  classes: _collectionDetail!.saved
                      ? 'eduma-desktop-pill eduma-desktop-pill--tonal'
                      : 'eduma-desktop-pill eduma-desktop-pill--primary',
                  type: ButtonType.button,
                  disabled: _savingSaveToggle,
                  onClick: () => unawaited(_toggleSaveCollection()),
                  [
                    edumaIcon(
                      _collectionDetail!.saved ? EdumaIcons.bookmarkSolid : EdumaIcons.bookmarkAdd,
                      size: 15,
                    ),
                    span([.text(_collectionDetail!.saved ? 'Saved' : 'Save')]),
                  ],
                ),
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  type: ButtonType.button,
                  onClick: () => ShareOutActions.shareLink(
                    url: Uri.base.toString(),
                    title: titleText,
                  ),
                  [edumaIcon(EdumaIcons.share, size: 15)],
                ),
              ] else if (!_isCollection && _group != null) ...[
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  type: ButtonType.button,
                  onClick: () => setState(() => _editOpen = true),
                  [
                    edumaIcon(EdumaIcons.edit, size: 15),
                    span([.text('Edit')]),
                  ],
                ),
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  type: ButtonType.button,
                  onClick: () => setState(() => _confirmDeleteOpen = true),
                  [edumaIcon(EdumaIcons.delete, size: 15)],
                ),
              ],
            ]),
      body: [
        appSessionGateBody(
          session: _session,
          loadingSession: _loadingSession,
          sessionError: _sessionError,
          onRetrySession: () => unawaited(_load()),
          builder: (_) => [
            if (_error case final msg?) mainHomeNotice(msg, isError: true),
            if (_isCollection && _collectionDetail != null)
              div(classes: 'eduma-library-shelf__rating-bar', [
                span([.text('Rate this collection')]),
                div(classes: 'eduma-library-reader__stars', [
                  for (var starIdx = 1; starIdx <= 5; starIdx++)
                    button(
                      classes: starIdx <= (_reviews.myRating ?? 0)
                          ? 'eduma-library-reader__star is-active'
                          : 'eduma-library-reader__star',
                      type: ButtonType.button,
                      disabled: _ratingBusy,
                      onClick: () => unawaited(_rateCollection(starIdx)),
                      [
                        edumaIcon(
                          starIdx <= (_reviews.myRating ?? 0) ? EdumaIcons.starFilled : EdumaIcons.star,
                          size: 16,
                        ),
                      ],
                    ),
                  if (_reviews.count > 0)
                    span(classes: 'eduma-library-reader__rating-meta', [
                      .text('${_reviews.average.toStringAsFixed(1)} (${_reviews.count})'),
                    ]),
                ]),
              ]),
            if (_loading)
              div(classes: 'ai-history__loading', [span(classes: 'main-home__spinner', [])])
            else if (_documents.isEmpty)
              appFeatureStateCard(
                icon: .book,
                title: 'No books here yet',
                message: _isCollection
                    ? 'Books added to this collection will appear here.'
                    : 'Open any book in Library and add it to “${_group?.name ?? 'this group'}”.',
              )
            else
              div(classes: 'eduma-library__grid', [
                for (final doc in _documents)
                  div(classes: 'eduma-library-shelf__item', [
                    libraryDocumentCard(
                      doc,
                      style: .normal,
                      onOpen: () => setState(() => _readingDoc = doc),
                    ),
                    if (!_isCollection && _group != null)
                      button(
                        classes: 'eduma-library-shelf__remove-btn',
                        type: ButtonType.button,
                        attributes: {'aria-label': 'Remove ${doc.title}', 'title': 'Remove from group'},
                        onClick: () => unawaited(_removeBookFromGroup(doc)),
                        [edumaIcon(EdumaIcons.closePlain, size: 14)],
                      ),
                  ]),
              ]),
          ],
        ),
      ],
      overlays: [
        LibraryNewGroupModal(
          open: _editOpen,
          initialGroup: _group,
          onClose: () => setState(() => _editOpen = false),
          onCreated: (updated) => setState(() => _group = updated),
        ),
        EdumaConfirmDialog(
          id: 'eduma-delete-group-dialog',
          open: _confirmDeleteOpen,
          title: 'Delete group?',
          message: 'Remove “${_group?.name ?? 'this group'}” from your library? The books stay in the Library.',
          confirmLabel: 'Delete',
          destructive: true,
          onConfirm: () => _deleteGroup(context),
          onClose: () => setState(() => _confirmDeleteOpen = false),
        ),
        libraryDocumentReaderModal(
          document: _readingDoc,
          groups: _allGroups,
          onClose: () => setState(() => _readingDoc = null),
          onGroupUpdated: (updated) => setState(() {
            _allGroups = [for (final grp in _allGroups) grp.id == updated.id ? updated : grp];
            if (_group?.id == updated.id) _group = updated;
          }),
        ),
      ],
    );
  }
}

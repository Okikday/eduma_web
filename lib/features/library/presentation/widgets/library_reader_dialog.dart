import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_report_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/share_out_actions.dart';
import '../../../auth/data/auth_api.dart';
import '../../logic/library_actions.dart';

/// In-app PDF/document reader overlay for Library items with reading-time
/// progress sync, 1–5 star rating, group picker, download, share, and report.
Component libraryDocumentReaderModal({
  required LibraryDocument? document,
  required VoidCallback onClose,
  List<LibraryGroup> groups = const [],
  ValueChanged<LibraryGroup>? onGroupUpdated,
}) {
  if (document == null) return div([]);
  return LibraryReaderModal(
    document: document,
    groups: groups,
    onClose: onClose,
    onGroupUpdated: onGroupUpdated,
  );
}

class LibraryReaderModal extends StatefulComponent {
  const LibraryReaderModal({
    required this.document,
    required this.onClose,
    this.groups = const [],
    this.onGroupUpdated,
    super.key,
  });

  final LibraryDocument document;
  final VoidCallback onClose;
  final List<LibraryGroup> groups;
  final ValueChanged<LibraryGroup>? onGroupUpdated;

  @override
  State<LibraryReaderModal> createState() => _LibraryReaderModalState();
}

class _LibraryReaderModalState extends State<LibraryReaderModal> {
  DateTime _openedAt = DateTime.now();
  LibraryReviewSummary _reviews = const LibraryReviewSummary();
  bool _ratingBusy = false;
  bool _groupPickerOpen = false;
  bool _groupSaving = false;
  bool _reportOpen = false;

  @override
  void initState() {
    super.initState();
    _openedAt = DateTime.now();
    unawaited(_loadMeta());
  }

  @override
  void didUpdateComponent(covariant LibraryReaderModal oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.document.id != component.document.id) {
      unawaited(_flushProgress(oldComponent.document));
      _openedAt = DateTime.now();
      _reviews = const LibraryReviewSummary();
      _groupPickerOpen = false;
      _reportOpen = false;
      unawaited(_loadMeta());
    }
  }

  @override
  void dispose() {
    unawaited(_flushProgress(component.document));
    super.dispose();
  }

  Future<void> _loadMeta() async {
    final doc = component.document;
    unawaited(LibraryActions.recordRecent(doc.id));
    final summary = await LibraryActions.loadDocumentReviews(doc.id);
    if (!mounted || component.document.id != doc.id) return;
    setState(() => _reviews = summary);
  }

  Future<void> _flushProgress(LibraryDocument doc) async {
    final elapsed = DateTime.now().difference(_openedAt).inSeconds;
    if (elapsed < 3) return;
    await LibraryActions.saveProgress(
      doc.id,
      page: 1,
      totalPages: doc.pageCount,
      readingSecondsDelta: elapsed,
    );
  }

  Future<void> _rate(int stars) async {
    if (_ratingBusy) return;
    setState(() => _ratingBusy = true);
    try {
      final updated = await LibraryActions.rateDocument(component.document.id, stars);
      if (!mounted) return;
      setState(() => _reviews = updated);
      EdumaToast.success('Saved $stars-star rating.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not save your rating right now.');
    } finally {
      if (mounted) setState(() => _ratingBusy = false);
    }
  }

  Future<void> _toggleGroup(LibraryGroup group) async {
    if (_groupSaving) return;
    setState(() => _groupSaving = true);
    final docId = component.document.id;
    final hasDoc = group.documentIds.contains(docId);
    final nextIds = hasDoc
        ? [for (final id in group.documentIds) if (id != docId) id]
        : [...group.documentIds, docId];
    try {
      final saved = await LibraryActions.saveGroup(
        id: group.id,
        name: group.name,
        tint: group.tint,
        documentIds: nextIds,
      );
      if (!mounted) return;
      component.onGroupUpdated?.call(saved ?? group.copyWith(documentIds: nextIds));
      EdumaToast.success(hasDoc ? 'Removed from ${group.name}.' : 'Added to ${group.name}.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not update group.');
    } finally {
      if (mounted) setState(() => _groupSaving = false);
    }
  }

  void _handleClose() {
    unawaited(_flushProgress(component.document));
    component.onClose();
  }

  @override
  Component build(BuildContext context) {
    final doc = component.document;
    final fileUrl = doc.resolvedFileUrl(edumaApiBaseUrl);
    final authorLabel = doc.author.isNotEmpty ? doc.author : 'Library resource';
    final metaParts = [
      authorLabel,
      if (doc.pageCount case final pages? when pages > 0) '$pages pages',
      if (doc.formattedSize.isNotEmpty) doc.formattedSize,
    ];
    final currentRating = _reviews.myRating ?? 0;

    return Component.fragment([
      div(classes: 'eduma-modal-backdrop', [
        button(
          classes: 'eduma-modal-backdrop__scrim',
          type: ButtonType.button,
          attributes: {'aria-label': 'Close document reader'},
          onClick: _handleClose,
          [],
        ),
        section(
          classes: 'eduma-modal-sheet eduma-library-reader',
          attributes: {'role': 'dialog', 'aria-modal': 'true', 'aria-label': doc.title},
          [
            div(classes: 'eduma-library-reader__head', [
              div(classes: 'eduma-library-reader__meta', [
                h2([.text(doc.title)]),
                p([.text(metaParts.join(' · '))]),
              ]),
              div(classes: 'eduma-library-reader__actions', [
                div(
                  classes: 'eduma-library-reader__stars',
                  attributes: {'aria-label': 'Rate this book'},
                  [
                    for (var starIdx = 1; starIdx <= 5; starIdx++)
                      button(
                        classes: starIdx <= currentRating
                            ? 'eduma-library-reader__star is-active'
                            : 'eduma-library-reader__star',
                        type: ButtonType.button,
                        disabled: _ratingBusy,
                        attributes: {'aria-label': 'Rate $starIdx stars', 'title': 'Rate $starIdx stars'},
                        onClick: () => unawaited(_rate(starIdx)),
                        [edumaIcon(starIdx <= currentRating ? EdumaIcons.starFilled : EdumaIcons.star, size: 15)],
                      ),
                    if (_reviews.count > 0)
                      span(classes: 'eduma-library-reader__rating-meta', [
                        .text('${_reviews.average.toStringAsFixed(1)} (${_reviews.count})'),
                      ]),
                  ],
                ),
                if (component.groups.isNotEmpty)
                  div(classes: 'eduma-library-reader__popover-wrap', [
                    button(
                      classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                      type: ButtonType.button,
                      onClick: () => setState(() => _groupPickerOpen = !_groupPickerOpen),
                      [
                        edumaIcon(EdumaIcons.folderAdd, size: 15),
                        span([.text('Group')]),
                      ],
                    ),
                    if (_groupPickerOpen)
                      div(classes: 'eduma-library-reader__popover', [
                        strong([.text('Add to group')]),
                        for (final grp in component.groups)
                          button(
                            classes: 'eduma-library-reader__popover-item',
                            type: ButtonType.button,
                            disabled: _groupSaving,
                            onClick: () => unawaited(_toggleGroup(grp)),
                            [
                              span([.text(grp.name)]),
                              if (grp.documentIds.contains(doc.id))
                                edumaIcon(EdumaIcons.tickCircleFilled, size: 16),
                            ],
                          ),
                      ]),
                  ]),
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  type: ButtonType.button,
                  attributes: {'aria-label': 'Share link', 'title': 'Share link'},
                  onClick: () => ShareOutActions.shareLink(url: fileUrl, title: doc.title),
                  [edumaIcon(EdumaIcons.share, size: 15)],
                ),
                a(
                  href: fileUrl,
                  target: Target.blank,
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  attributes: {'rel': 'noopener noreferrer', 'download': ''},
                  [
                    edumaIcon(EdumaIcons.download, size: 15),
                    span([.text('Download')]),
                  ],
                ),
                button(
                  classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                  type: ButtonType.button,
                  attributes: {'aria-label': 'Report resource', 'title': 'Report resource'},
                  onClick: () => setState(() => _reportOpen = true),
                  [edumaIcon(EdumaIcons.flag03, size: 15)],
                ),
                button(
                  classes: 'eduma-modal-close',
                  type: ButtonType.button,
                  attributes: {'aria-label': 'Close reader'},
                  onClick: _handleClose,
                  [edumaIcon(EdumaIcons.closePlain, size: 18)],
                ),
              ]),
            ]),
            div(classes: 'eduma-library-reader__frame-wrap', [
              if (doc.isLocked)
                div(classes: 'eduma-library-reader__fallback', [
                  edumaIcon(EdumaIcons.lock1, size: 36),
                  h3([.text('Premium Library resource')]),
                  p([.text('Upgrade your plan to read and download this full book.')]),
                  a(
                    href: '/premium',
                    classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                    [.text('View plans')],
                  ),
                ])
              else if (doc.isImage)
                div(classes: 'eduma-library-reader__image-wrap', [
                  img(src: fileUrl, alt: doc.title, classes: 'eduma-library-reader__image'),
                ])
              else if (doc.isPdf)
                iframe(
                  src: fileUrl,
                  classes: 'eduma-library-reader__frame',
                  attributes: {'title': doc.title},
                  [],
                )
              else
                div(classes: 'eduma-library-reader__fallback', [
                  edumaIcon(EdumaIcons.book1, size: 36),
                  span(classes: 'eduma-library-reader__format-badge', [.text(doc.formatLabel)]),
                  h3([.text(doc.title)]),
                  if (doc.description.isNotEmpty) p([.text(doc.description)]),
                  div(classes: 'eduma-library-reader__fallback-actions', [
                    a(
                      href: fileUrl,
                      target: Target.blank,
                      classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                      attributes: {'rel': 'noopener noreferrer'},
                      [
                        edumaIcon(EdumaIcons.export3, size: 15),
                        span([.text('Open ${doc.formatLabel}')]),
                      ],
                    ),
                    a(
                      href: fileUrl,
                      target: Target.blank,
                      classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                      attributes: {'rel': 'noopener noreferrer', 'download': ''},
                      [
                        edumaIcon(EdumaIcons.download, size: 15),
                        span([.text('Download')]),
                      ],
                    ),
                  ]),
                ]),
            ]),
          ],
        ),
      ]),
      if (_reportOpen)
        EdumaReportDialog(
          target: EdumaReportTarget(
            type: EdumaReportTargetType.libraryDocument,
            id: doc.id,
            title: doc.title,
          ),
          onClose: () => setState(() => _reportOpen = false),
        ),
    ]);
  }
}

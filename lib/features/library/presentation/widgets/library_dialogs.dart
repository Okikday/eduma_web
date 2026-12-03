import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../logic/library_actions.dart';

/// Modal to create or rename a book group (`/library/groups/{id}`).
class LibraryNewGroupModal extends StatefulComponent {
  const LibraryNewGroupModal({
    required this.open,
    required this.onClose,
    required this.onCreated,
    this.initialGroup,
    this.initialDocumentIds = const [],
    super.key,
  });

  final bool open;
  final VoidCallback onClose;
  final ValueChanged<LibraryGroup> onCreated;
  final LibraryGroup? initialGroup;
  final List<String> initialDocumentIds;

  @override
  State<LibraryNewGroupModal> createState() => _LibraryNewGroupModalState();
}

class _LibraryNewGroupModalState extends State<LibraryNewGroupModal> {
  String _name = '';
  LibraryGroupTint _tint = .brand;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _syncFromComponent();
  }

  @override
  void didUpdateComponent(covariant LibraryNewGroupModal oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      _syncFromComponent();
    }
  }

  void _syncFromComponent() {
    final existing = component.initialGroup;
    setState(() {
      _name = existing?.name ?? '';
      _tint = existing?.tint ?? .brand;
      _saving = false;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final clean = _name.trim();
    if (clean.isEmpty) {
      setState(() => _error = 'Enter a group name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final existing = component.initialGroup;
      final id = existing?.id ?? 'grp_${DateTime.now().millisecondsSinceEpoch}';
      final docIds = existing?.documentIds ?? component.initialDocumentIds;
      final saved = await LibraryActions.saveGroup(
        id: id,
        name: clean,
        tint: _tint,
        documentIds: docIds,
      );
      if (!mounted) return;
      component.onCreated(saved ?? LibraryGroup(id: id, name: clean, tint: _tint, documentIds: docIds));
      component.onClose();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not save group on server. Keep using Library and retry later.';
        _saving = false;
      });
    }
  }

  @override
  Component build(BuildContext context) {
    if (!component.open) return div([]);
    final editing = component.initialGroup != null;
    return div(classes: 'eduma-modal-backdrop', [
      button(
        classes: 'eduma-modal-backdrop__scrim',
        type: ButtonType.button,
        attributes: {'aria-label': editing ? 'Close edit group dialog' : 'Close new group dialog'},
        onClick: component.onClose,
        [],
      ),
      section(
        classes: 'eduma-modal-sheet eduma-library-modal',
        attributes: {
          'role': 'dialog',
          'aria-modal': 'true',
          'aria-label': editing ? 'Edit group' : 'New book group',
        },
        [
          div(classes: 'eduma-library-modal__head', [
            h2([.text(editing ? 'Edit group' : 'New group')]),
            button(
              classes: 'eduma-modal-close',
              type: ButtonType.button,
              attributes: {'aria-label': 'Close'},
              onClick: component.onClose,
              [edumaIcon(EdumaIcons.closePlain, size: 18)],
            ),
          ]),
          label(classes: 'eduma-library-modal__field', [
            span([.text('Group name')]),
            input<String>(
              type: InputType.text,
              value: _name,
              attributes: {'placeholder': 'e.g. Anatomy Semester 1', 'maxlength': '60'},
              onInput: (val) => setState(() => _name = val),
            ),
          ]),
          div(classes: 'eduma-library-modal__group', [
            span(classes: 'eduma-library-modal__section-label', [.text('CARD COLOR')]),
            div(classes: 'eduma-library-modal__swatches', [
              for (final swatch in LibraryGroupTint.values)
                button(
                  classes: swatch == _tint ? 'eduma-swatch is-active' : 'eduma-swatch',
                  type: ButtonType.button,
                  attributes: {
                    'aria-label': swatch.label,
                    'title': swatch.label,
                    'style': '--swatch: ${swatch.startHex};',
                  },
                  onClick: () => setState(() => _tint = swatch),
                  [if (swatch == _tint) edumaIcon(EdumaIcons.check, size: 14)],
                ),
            ]),
          ]),
          if (_error case final msg?) p(classes: 'eduma-library-modal__error', [.text(msg)]),
          div(classes: 'eduma-library-modal__footer', [
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
              type: ButtonType.button,
              disabled: _saving,
              onClick: component.onClose,
              [.text('Cancel')],
            ),
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
              type: ButtonType.button,
              disabled: _saving || _name.trim().isEmpty,
              onClick: () => unawaited(_submit()),
              [.text(_saving ? 'Saving…' : (editing ? 'Save changes' : 'Create group'))],
            ),
          ]),
        ],
      ),
    ]);
  }
}

/// Modal to submit a study resource to the Library (`/library/submissions`)
/// and review/withdraw existing submissions (`GET /library/submissions?mine=1`).
class LibrarySubmissionsModal extends StatefulComponent {
  const LibrarySubmissionsModal({
    required this.open,
    required this.onClose,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;

  @override
  State<LibrarySubmissionsModal> createState() => _LibrarySubmissionsModalState();
}

class _LibrarySubmissionsModalState extends State<LibrarySubmissionsModal> {
  static const _fileInputId = 'eduma-library-submission-file';

  String _title = '';
  String _category = '';
  String _description = '';
  String _fileName = '';
  String _mimeType = 'application/pdf';
  Uint8List? _bytes;
  bool _submitting = false;
  bool _loadingList = false;
  String? _error;
  List<LibrarySubmission> _submissions = const [];
  Set<String> _withdrawingIds = const {};

  @override
  void initState() {
    super.initState();
    if (component.open) unawaited(_loadSubmissions());
  }

  @override
  void didUpdateComponent(covariant LibrarySubmissionsModal oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      setState(() {
        _error = null;
        _submitting = false;
      });
      unawaited(_loadSubmissions());
    }
  }

  Future<void> _loadSubmissions() async {
    setState(() => _loadingList = true);
    try {
      final list = await LibraryActions.loadMySubmissions();
      if (!mounted) return;
      setState(() => _submissions = list);
    } catch (_) {
      // Quietly keep empty list when unavailable.
    } finally {
      if (mounted) setState(() => _loadingList = false);
    }
  }

  void _pickFile() {
    final el = web.document.getElementById(_fileInputId);
    if (el != null && el.isA<web.HTMLInputElement>()) {
      (el as web.HTMLInputElement).click();
    }
  }

  void _handleFileSelected(web.Event event) {
    final target = event.target;
    if (target == null || !target.isA<web.HTMLInputElement>()) return;
    final inputEl = target as web.HTMLInputElement;
    final files = inputEl.files;
    if (files == null || files.length == 0) return;
    final file = files.item(0);
    if (file == null) return;
    final name = file.name;
    final mime = file.type.isNotEmpty ? file.type : 'application/pdf';
    file.arrayBuffer().toDart.then((buffer) {
      if (!mounted) return;
      final bytes = buffer.toDart.asUint8List();
      setState(() {
        _bytes = bytes;
        _fileName = name;
        _mimeType = mime;
        _error = null;
        if (_title.trim().isEmpty) {
          final dot = name.lastIndexOf('.');
          _title = dot > 0 ? name.substring(0, dot) : name;
        }
      });
    });
  }

  Future<void> _submit() async {
    final cleanTitle = _title.trim();
    final bytes = _bytes;
    if (cleanTitle.isEmpty || bytes == null || bytes.isEmpty || _submitting) {
      setState(() => _error = 'Choose a file and enter a title.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await LibraryActions.submitBook(
        title: cleanTitle,
        description: _description,
        category: _category,
        bytes: bytes,
        filename: _fileName.isNotEmpty ? _fileName : 'book.pdf',
        contentType: _mimeType,
      );
      if (!mounted) return;
      setState(() {
        _submissions = [created, ..._submissions];
        _title = '';
        _category = '';
        _description = '';
        _fileName = '';
        _bytes = null;
      });
      EdumaToast.success('Submitted “${created.title}” for Library review.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not upload your book right now.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _withdraw(LibrarySubmission item) async {
    if (_withdrawingIds.contains(item.id)) return;
    setState(() => _withdrawingIds = {..._withdrawingIds, item.id});
    try {
      await LibraryActions.withdrawSubmission(item.id);
      if (!mounted) return;
      setState(() => _submissions = _submissions.where((entry) => entry.id != item.id).toList());
      EdumaToast.success('Submission withdrawn.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not withdraw submission.');
    } finally {
      if (mounted) setState(() => _withdrawingIds = {..._withdrawingIds}..remove(item.id));
    }
  }

  @override
  Component build(BuildContext context) {
    if (!component.open) return div([]);
    return div(classes: 'eduma-modal-backdrop', [
      button(
        classes: 'eduma-modal-backdrop__scrim',
        type: ButtonType.button,
        attributes: {'aria-label': 'Close submit book dialog'},
        onClick: component.onClose,
        [],
      ),
      section(
        classes: 'eduma-modal-sheet eduma-library-modal eduma-library-modal--wide',
        attributes: {'role': 'dialog', 'aria-modal': 'true', 'aria-label': 'Submit a book'},
        [
          div(classes: 'eduma-library-modal__head', [
            h2([.text('Submit a book')]),
            button(
              classes: 'eduma-modal-close',
              type: ButtonType.button,
              attributes: {'aria-label': 'Close'},
              onClick: component.onClose,
              [edumaIcon(EdumaIcons.closePlain, size: 18)],
            ),
          ]),
          input(
            id: _fileInputId,
            type: InputType.file,
            attributes: {
              'accept': '.pdf,.epub,.doc,.docx,.ppt,.pptx,application/pdf',
              'style': 'display:none',
            },
            events: {'change': _handleFileSelected},
          ),
          div(classes: 'eduma-library-modal__group', [
            button(
              classes: 'eduma-library-submit__picker',
              type: ButtonType.button,
              disabled: _submitting,
              onClick: _pickFile,
              [
                edumaIcon(EdumaIcons.documentUpload, size: 20),
                span([
                  .text(_fileName.isNotEmpty ? _fileName : 'Choose a PDF or study book…'),
                ]),
              ],
            ),
          ]),
          label(classes: 'eduma-library-modal__field', [
            span([.text('Title')]),
            input<String>(
              type: InputType.text,
              value: _title,
              disabled: _submitting,
              attributes: {'placeholder': 'Book or lecture handout title'},
              onInput: (val) => setState(() => _title = val),
            ),
          ]),
          label(classes: 'eduma-library-modal__field', [
            span([.text('Category (optional)')]),
            input<String>(
              type: InputType.text,
              value: _category,
              disabled: _submitting,
              attributes: {'placeholder': 'e.g. Anatomy, Mathematics'},
              onInput: (val) => setState(() => _category = val),
            ),
          ]),
          label(classes: 'eduma-library-modal__field', [
            span([.text('Notes (optional)')]),
            textarea(
              classes: 'eduma-library-submit__textarea',
              disabled: _submitting,
              attributes: {'rows': '2', 'placeholder': 'Course code, author, or edition…'},
              onInput: (val) => setState(() => _description = val),
              [.text(_description)],
            ),
          ]),
          if (_error case final msg?) p(classes: 'eduma-library-modal__error', [.text(msg)]),
          div(classes: 'eduma-library-modal__footer', [
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
              type: ButtonType.button,
              disabled: _submitting || _bytes == null || _title.trim().isEmpty,
              onClick: () => unawaited(_submit()),
              [
                edumaIcon(EdumaIcons.bookUpload, size: 15),
                span([.text(_submitting ? 'Uploading…' : 'Submit to Library')]),
              ],
            ),
          ]),
          div(classes: 'eduma-library-submit__list', [
            span(classes: 'eduma-library-modal__section-label', [.text('YOUR SUBMISSIONS')]),
            if (_loadingList && _submissions.isEmpty)
              p(classes: 'eduma-library-submit__empty', [.text('Loading submissions…')])
            else if (_submissions.isEmpty)
              p(classes: 'eduma-library-submit__empty', [.text('Books you submit appear here while reviewed.')])
            else
              for (final item in _submissions)
                div(classes: 'eduma-library-submit__row', [
                  div(classes: 'eduma-library-submit__row-copy', [
                    strong([.text(item.title)]),
                    span(
                      classes: item.isApproved
                          ? 'eduma-library-submit__status is-approved'
                          : item.isRejected
                          ? 'eduma-library-submit__status is-rejected'
                          : 'eduma-library-submit__status',
                      [
                        .text(
                          item.isApproved
                              ? 'Approved · Added on ${formatShortDate(item.createdAt)}'
                              : item.isRejected
                              ? 'Not accepted${item.reason != null ? ' · ${item.reason}' : ''}'
                              : 'In review',
                        ),
                      ],
                    ),
                  ]),
                  if (item.isPending)
                    button(
                      classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
                      type: ButtonType.button,
                      disabled: _withdrawingIds.contains(item.id),
                      onClick: () => unawaited(_withdraw(item)),
                      [.text(_withdrawingIds.contains(item.id) ? 'Withdrawing…' : 'Withdraw')],
                    ),
                ]),
          ]),
        ],
      ),
    ]);
  }
}

String formatShortDate(DateTime? dt) =>
    dt == null ? '' : '${dt.day}/${dt.month}/${dt.year}';

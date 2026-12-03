import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/share_out_actions.dart';
import '../../logic/profile_actions.dart';

/// Personal AI Memory manager (`/users/me/memory`) with create, edit, pin,
/// delete, prompt-update, markdown export, and markdown import.
class ProfileMemoryDialog extends StatefulComponent {
  const ProfileMemoryDialog({
    required this.open,
    required this.onClose,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;

  @override
  State<ProfileMemoryDialog> createState() => _ProfileMemoryDialogState();
}

class _ProfileMemoryDialogState extends State<ProfileMemoryDialog> {
  List<ProfileMemoryItem> _items = const [];
  bool _loading = false;
  String? _error;

  bool _creating = false;
  ProfileMemoryCategory _newCategory = .studyPreference;
  String _newTitle = '';
  String _newContent = '';

  String _promptInput = '';
  bool _updatingPrompt = false;

  String? _editingId;
  String _editTitle = '';
  String _editContent = '';
  bool _savingEdit = false;

  bool _importOpen = false;
  String _importMarkdown = '';
  bool _importing = false;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    if (component.open) unawaited(_load());
  }

  @override
  void didUpdateComponent(covariant ProfileMemoryDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ProfileActions.loadMemory();
      if (!mounted) return;
      setState(() => _items = list);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not load personal memory right now.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_creating || _newContent.trim().isEmpty) return;
    setState(() => _creating = true);
    try {
      final created = await ProfileActions.createMemory(
        category: _newCategory,
        title: _newTitle.trim().isEmpty ? _newCategory.label : _newTitle.trim(),
        content: _newContent,
      );
      if (!mounted) return;
      setState(() {
        if (created != null) _items = [created, ..._items];
        _newTitle = '';
        _newContent = '';
      });
      if (created == null) unawaited(_load());
      EdumaToast.success('Memory saved.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not save memory.');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _applyPrompt() async {
    if (_updatingPrompt || _promptInput.trim().isEmpty) return;
    setState(() => _updatingPrompt = true);
    try {
      final next = await ProfileActions.updateMemoryFromPrompt(_promptInput);
      if (!mounted) return;
      setState(() {
        _items = next;
        _promptInput = '';
      });
      EdumaToast.success('Updated memory from prompt.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not apply memory prompt.');
    } finally {
      if (mounted) setState(() => _updatingPrompt = false);
    }
  }

  Future<void> _togglePin(ProfileMemoryItem item) async {
    final nextPinned = !item.pinned;
    setState(() {
      _items = [
        for (final entry in _items)
          if (entry.id == item.id) entry.copyWith(pinned: nextPinned) else entry,
      ];
    });
    try {
      await ProfileActions.updateMemory(item.id, pinned: nextPinned);
    } catch (_) {
      if (mounted) unawaited(_load());
    }
  }

  Future<void> _saveEdit(ProfileMemoryItem item) async {
    if (_savingEdit || _editContent.trim().isEmpty) return;
    setState(() => _savingEdit = true);
    try {
      final updated = await ProfileActions.updateMemory(
        item.id,
        title: _editTitle.trim().isEmpty ? item.title : _editTitle.trim(),
        content: _editContent.trim(),
      );
      if (!mounted) return;
      setState(() {
        _items = [
          for (final entry in _items)
            if (entry.id == item.id) (updated ?? entry.copyWith(title: _editTitle, content: _editContent)) else entry,
        ];
        _editingId = null;
      });
      EdumaToast.success('Memory updated.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not update memory.');
    } finally {
      if (mounted) setState(() => _savingEdit = false);
    }
  }

  Future<void> _delete(ProfileMemoryItem item) async {
    final previous = _items;
    setState(() => _items = _items.where((entry) => entry.id != item.id).toList());
    try {
      await ProfileActions.deleteMemory(item.id);
      EdumaToast.success('Memory removed.');
    } catch (_) {
      if (mounted) {
        setState(() => _items = previous);
        EdumaToast.error('Could not remove memory.');
      }
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final md = await ProfileActions.exportMemoryMarkdown();
      if (!mounted) return;
      if (md.isEmpty) {
        EdumaToast.show('No memory items to export yet.');
      } else {
        ShareOutActions.shareText(
          text: md,
          title: 'Eduma Personal Memory',
          copiedMessage: 'Copied memory export to clipboard.',
        );
      }
    } catch (_) {
      if (mounted) EdumaToast.error('Could not export memory.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _import() async {
    if (_importing || _importMarkdown.trim().isEmpty) return;
    setState(() => _importing = true);
    try {
      await ProfileActions.importMemoryMarkdown(_importMarkdown);
      if (!mounted) return;
      setState(() {
        _importOpen = false;
        _importMarkdown = '';
      });
      await _load();
      EdumaToast.success('Imported personal memory.');
    } catch (_) {
      if (mounted) EdumaToast.error('Could not import memory markdown.');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Component build(BuildContext context) => EdumaSheetDialog(
    id: 'eduma-memory-dialog',
    open: component.open,
    title: 'Personal memory',
    subtitle: 'Facts and preferences Eduma AI remembers to personalize study help',
    onClose: component.onClose,
    actions: [
      button(
        type: ButtonType.button,
        classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
        disabled: _exporting,
        onClick: () => unawaited(_export()),
        [
          edumaIcon(EdumaIcons.export3, size: 14),
          span([.text(_exporting ? 'Exporting…' : 'Export')]),
        ],
      ),
      button(
        type: ButtonType.button,
        classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
        onClick: () => setState(() => _importOpen = !_importOpen),
        [
          edumaIcon(EdumaIcons.import1, size: 14),
          span([.text('Import')]),
        ],
      ),
    ],
    body: [
      if (_error case final msg?) p(classes: 'eduma-modal__error', [.text(msg)]),
      if (_importOpen)
        div(classes: 'eduma-profile__memory-box', [
          textarea(
            classes: 'eduma-library-submit__textarea',
            attributes: {'rows': '4', 'placeholder': 'Paste exported Markdown facts here…'},
            onInput: (val) => setState(() => _importMarkdown = val),
            [.text(_importMarkdown)],
          ),
          div(classes: 'eduma-profile__memory-row-actions', [
            button(
              type: ButtonType.button,
              classes: 'eduma-modal__btn eduma-modal__btn--primary',
              disabled: _importing || _importMarkdown.trim().isEmpty,
              onClick: () => unawaited(_import()),
              [.text(_importing ? 'Importing…' : 'Import Markdown')],
            ),
          ]),
        ]),
      div(classes: 'eduma-profile__memory-box', [
        span(classes: 'eduma-profile__group-caption', [.text('TELL EDUMA IN PLAIN LANGUAGE')]),
        div(classes: 'eduma-profile__memory-prompt-row', [
          input<String>(
            classes: 'eduma-modal__input',
            type: InputType.text,
            value: _promptInput,
            disabled: _updatingPrompt,
            attributes: {'placeholder': 'e.g. I study medicine at UNILAG and prefer mnemonics'},
            onInput: (val) => setState(() => _promptInput = val),
          ),
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
            disabled: _updatingPrompt || _promptInput.trim().isEmpty,
            onClick: () => unawaited(_applyPrompt()),
            [.text(_updatingPrompt ? 'Saving…' : 'Apply')],
          ),
        ]),
      ]),
      div(classes: 'eduma-profile__memory-box', [
        span(classes: 'eduma-profile__group-caption', [.text('ADD FACT MANUALLY')]),
        select(
          classes: 'eduma-modal__input',
          onChange: (values) => setState(
            () => _newCategory = ProfileMemoryCategory.fromWire(values.isEmpty ? null : values.first),
          ),
          [
            for (final cat in ProfileMemoryCategory.values)
              option(
                value: cat.wireName,
                selected: cat == _newCategory,
                [.text(cat.label)],
              ),
          ],
        ),
        input<String>(
          classes: 'eduma-modal__input',
          type: InputType.text,
          value: _newTitle,
          disabled: _creating,
          attributes: {'placeholder': 'Short title (optional)'},
          onInput: (val) => setState(() => _newTitle = val),
        ),
        textarea(
          classes: 'eduma-library-submit__textarea',
          disabled: _creating,
          attributes: {'rows': '2', 'placeholder': 'Detail or preference…'},
          onInput: (val) => setState(() => _newContent = val),
          [.text(_newContent)],
        ),
        div(classes: 'eduma-profile__memory-row-actions', [
          button(
            type: ButtonType.button,
            classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
            disabled: _creating || _newContent.trim().isEmpty,
            onClick: () => unawaited(_create()),
            [.text(_creating ? 'Adding…' : 'Add memory')],
          ),
        ]),
      ]),
      if (_loading && _items.isEmpty)
        p(classes: 'eduma-modal__hint', [.text('Loading saved facts…')])
      else if (_items.isEmpty)
        p(classes: 'eduma-modal__hint', [.text('No saved memory items yet.')])
      else
        div(classes: 'eduma-profile__memory-list', [
          for (final item in _items)
            div(classes: 'eduma-profile__memory-item', [
              if (_editingId == item.id) ...[
                input<String>(
                  classes: 'eduma-modal__input',
                  type: InputType.text,
                  value: _editTitle,
                  onInput: (val) => setState(() => _editTitle = val),
                ),
                textarea(
                  classes: 'eduma-library-submit__textarea',
                  attributes: {'rows': '2'},
                  onInput: (val) => setState(() => _editContent = val),
                  [.text(_editContent)],
                ),
                div(classes: 'eduma-profile__memory-row-actions', [
                  button(
                    type: ButtonType.button,
                    classes: 'eduma-modal__btn',
                    onClick: () => setState(() => _editingId = null),
                    [.text('Cancel')],
                  ),
                  button(
                    type: ButtonType.button,
                    classes: 'eduma-modal__btn eduma-modal__btn--primary',
                    disabled: _savingEdit,
                    onClick: () => unawaited(_saveEdit(item)),
                    [.text(_savingEdit ? 'Saving…' : 'Save')],
                  ),
                ]),
              ] else ...[
                div(classes: 'eduma-profile__memory-head', [
                  span(classes: 'eduma-profile__memory-cat', [.text(item.category.label)]),
                  div(classes: 'eduma-profile__memory-btns', [
                    button(
                      type: ButtonType.button,
                      classes: item.pinned ? 'is-pinned' : '',
                      attributes: {'title': item.pinned ? 'Unpin' : 'Pin'},
                      onClick: () => unawaited(_togglePin(item)),
                      [edumaIcon(item.pinned ? EdumaIcons.pinSolid : EdumaIcons.pin, size: 15)],
                    ),
                    button(
                      type: ButtonType.button,
                      attributes: {'title': 'Edit'},
                      onClick: () => setState(() {
                        _editingId = item.id;
                        _editTitle = item.title;
                        _editContent = item.content;
                      }),
                      [edumaIcon(EdumaIcons.edit, size: 15)],
                    ),
                    button(
                      type: ButtonType.button,
                      attributes: {'title': 'Delete'},
                      onClick: () => unawaited(_delete(item)),
                      [edumaIcon(EdumaIcons.delete, size: 15)],
                    ),
                  ]),
                ]),
                if (item.title.isNotEmpty) strong([.text(item.title)]),
                p([.text(item.content)]),
              ],
            ]),
        ]),
    ],
  );
}

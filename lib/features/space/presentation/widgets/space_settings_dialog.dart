import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../data/space_detail_api.dart';
import '../../data/space_detail_models.dart';

/// Space Settings modal (`PATCH /spaces/{id}/settings`) for owners & admins.
class SpaceSettingsDialog extends StatefulComponent {
  const SpaceSettingsDialog({
    required this.open,
    required this.space,
    required this.onClose,
    required this.onUpdated,
    super.key,
  });

  final bool open;
  final SpaceDetailData space;
  final VoidCallback onClose;
  final ValueChanged<SpaceSettings> onUpdated;

  @override
  State<SpaceSettingsDialog> createState() => _SpaceSettingsDialogState();
}

class _SpaceSettingsDialogState extends State<SpaceSettingsDialog> {
  late SpaceSettings _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = component.space.settings;
  }

  @override
  void didUpdateComponent(covariant SpaceSettingsDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (component.open && !oldComponent.open) {
      _draft = component.space.settings;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final updated = await SpaceDetailApi.instance.updateSpaceSettings(component.space.id, _draft);
      if (!mounted) return;
      component.onUpdated(updated);
      component.onClose();
      EdumaToast.success('Space settings saved.');
    } catch (_) {
      EdumaToast.error('Could not save space settings.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Component build(BuildContext context) {
    if (!component.open) return .empty();
    return EdumaSheetDialog(
      id: 'space-settings-dialog',
      open: true,
      title: 'Space permissions',
      subtitle: 'Control what members can do inside “${component.space.title}”',
      onClose: component.onClose,
      body: [
        div(classes: 'eduma-sheet__section', [
          _switchRow(
            icon: EdumaIcons.noteAdd,
            title: 'Members can add pages',
            subtitle: 'Allow non-admins to create notes and canvases',
            value: _draft.membersCanAddPages,
            onChanged: (val) => setState(
              () => _draft = SpaceSettings(
                membersCanEditDetails: _draft.membersCanEditDetails,
                membersCanAddPages: val,
                membersCanAddEvents: _draft.membersCanAddEvents,
                membersCanInvite: _draft.membersCanInvite,
              ),
            ),
          ),
          _switchRow(
            icon: EdumaIcons.calendarAdd,
            title: 'Members can schedule events',
            subtitle: 'Allow members to add sessions to the space calendar',
            value: _draft.membersCanAddEvents,
            onChanged: (val) => setState(
              () => _draft = SpaceSettings(
                membersCanEditDetails: _draft.membersCanEditDetails,
                membersCanAddPages: _draft.membersCanAddPages,
                membersCanAddEvents: val,
                membersCanInvite: _draft.membersCanInvite,
              ),
            ),
          ),
          _switchRow(
            icon: EdumaIcons.userAdd,
            title: 'Members can invite others',
            subtitle: 'Let existing members share invite links',
            value: _draft.membersCanInvite,
            onChanged: (val) => setState(
              () => _draft = SpaceSettings(
                membersCanEditDetails: _draft.membersCanEditDetails,
                membersCanAddPages: _draft.membersCanAddPages,
                membersCanAddEvents: _draft.membersCanAddEvents,
                membersCanInvite: val,
              ),
            ),
          ),
          _switchRow(
            icon: EdumaIcons.edit,
            title: 'Members can edit details',
            subtitle: 'Allow members to rename the space or edit description',
            value: _draft.membersCanEditDetails,
            onChanged: (val) => setState(
              () => _draft = SpaceSettings(
                membersCanEditDetails: val,
                membersCanAddPages: _draft.membersCanAddPages,
                membersCanAddEvents: _draft.membersCanAddEvents,
                membersCanInvite: _draft.membersCanInvite,
              ),
            ),
          ),
        ]),
      ],
      footer: [
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn',
          disabled: _saving,
          onClick: component.onClose,
          [.text('Cancel')],
        ),
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn eduma-modal__btn--primary',
          disabled: _saving,
          onClick: () => unawaited(_save()),
          [.text(_saving ? 'Saving…' : 'Save settings')],
        ),
      ],
    );
  }

  Component _switchRow({
    required Object icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => label(classes: 'eduma-sheet__setting', [
    span(classes: 'eduma-sheet__setting-icon', [edumaIcon(icon, size: 18)]),
    span(classes: 'eduma-sheet__text', [
      strong([.text(title)]),
      span([.text(subtitle)]),
    ]),
    input<bool>(
      classes: 'eduma-switch',
      type: InputType.checkbox,
      checked: value,
      attributes: {'role': 'switch'},
      onChange: onChanged,
    ),
  ]);
}

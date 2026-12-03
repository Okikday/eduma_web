import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../auth/data/auth_api.dart';
import '../../../main/presentation/widgets/web_dialog_helper.dart';
import '../../logic/profile_actions.dart';

/// Modal `<dialog>` port of `EditProfileSheet` in `../eduma`: editable full
/// name + `@username` (with debounced availability check) + Change photo trigger.
class ProfileEditDialog extends StatefulComponent {
  const ProfileEditDialog({
    required this.open,
    required this.currentName,
    required this.currentUsername,
    required this.email,
    required this.onClose,
    required this.onSaved,
    this.onPhotoAction,
    super.key,
  });

  final bool open;
  final String currentName;
  final String currentUsername;
  final String email;
  final VoidCallback onClose;
  final ValueChanged<Map<String, dynamic>> onSaved;
  final VoidCallback? onPhotoAction;

  @override
  State<ProfileEditDialog> createState() => _ProfileEditDialogState();
}

class _ProfileEditDialogState extends State<ProfileEditDialog> {
  static const _dialogId = 'eduma-edit-profile-dialog';

  String _name = '';
  String _username = '';
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  Timer? _usernameDebounce;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _resetFromComponent();
    WebDialogHelper.syncOpen(_dialogId, component.open);
  }

  @override
  void didUpdateComponent(covariant ProfileEditDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      _resetFromComponent();
    }
    WebDialogHelper.syncOpen(_dialogId, component.open);
  }

  @override
  void dispose() {
    _usernameDebounce?.cancel();
    super.dispose();
  }

  void _resetFromComponent() {
    _usernameDebounce?.cancel();
    _name = component.currentName;
    _username = component.currentUsername;
    _checkingUsername = false;
    _usernameAvailable = null;
    _saving = false;
    _error = null;
  }

  void _dismiss() {
    if (_saving) return;
    WebDialogHelper.resetReturnValue(_dialogId);
    component.onClose();
  }

  void _onUsernameInput(String raw) {
    _usernameDebounce?.cancel();
    final problem = EditProfileLogic.usernameProblem(raw, component.currentUsername);
    final changed = EditProfileLogic.usernameChanged(raw, component.currentUsername);
    setState(() {
      _username = raw;
      _error = null;
      _usernameAvailable = null;
      _checkingUsername = changed && problem == null;
    });
    if (!changed || problem != null) return;
    _usernameDebounce = Timer(const Duration(milliseconds: 350), () async {
      final available = await ProfileActions.checkUsername(raw);
      if (!mounted || _username != raw) return;
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = available;
      });
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final canSave = EditProfileLogic.canSave(
      name: _name,
      currentName: component.currentName,
      username: _username,
      currentUsername: component.currentUsername,
      usernameAvailable: _usernameAvailable,
      isCheckingUsername: _checkingUsername,
    );
    if (!canSave) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final userChanged = EditProfileLogic.usernameChanged(_username, component.currentUsername);
      final updated = await ProfileActions.updateProfile(
        name: _name,
        username: userChanged ? _username : null,
      );
      if (!mounted) return;
      WebDialogHelper.resetReturnValue(_dialogId);
      component.onClose();
      component.onSaved(updated);
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not update your profile right now.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Component build(BuildContext context) {
    final usernameProblem = EditProfileLogic.usernameProblem(_username, component.currentUsername);
    final usernameChanged = EditProfileLogic.usernameChanged(_username, component.currentUsername);
    final canSave = EditProfileLogic.canSave(
      name: _name,
      currentName: component.currentName,
      username: _username,
      currentUsername: component.currentUsername,
      usernameAvailable: _usernameAvailable,
      isCheckingUsername: _checkingUsername,
    );

    String? usernameStatusText;
    if (usernameProblem != null) {
      usernameStatusText = usernameProblem;
    } else if (usernameChanged) {
      if (_checkingUsername) {
        usernameStatusText = 'Checking availability…';
      } else if (_usernameAvailable == true) {
        usernameStatusText = 'Username is available';
      } else if (_usernameAvailable == false) {
        usernameStatusText = 'That username is already taken';
      }
    }

    return dialog(
      id: _dialogId,
      classes: 'eduma-modal',
      attributes: {
        ...WebDialogHelper.openAttr(component.open),
        'closedby': 'any',
        'aria-labelledby': 'eduma-edit-profile-title',
      },
      events: {
        'close': (_) {
          if (component.open) _dismiss();
        },
      },
      [
        div(classes: 'eduma-modal__header', [
          div(classes: 'eduma-modal__title', [
            h2(id: 'eduma-edit-profile-title', [.text('Edit Profile')]),
            p([.text('Update your name, @username, or profile photo')]),
          ]),
          if (component.onPhotoAction case final photoFn?)
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
              type: ButtonType.button,
              onClick: () {
                component.onClose();
                photoFn();
              },
              [
                edumaIcon(EdumaIcons.camera, size: 15),
                span([.text('Photo')]),
              ],
            ),
        ]),
        form(
          events: {
            'submit': (event) {
              event.preventDefault();
              unawaited(_submit());
            },
          },
          [
            div(classes: 'eduma-modal__body', [
              div(classes: 'eduma-modal__field', [
                label(htmlFor: 'eduma-profile-name', [.text('Full Name')]),
                div(classes: 'eduma-modal__input-wrap', [
                  edumaIcon(EdumaIcons.user, size: 20),
                  input<String>(
                    id: 'eduma-profile-name',
                    classes: 'eduma-modal__input',
                    type: InputType.text,
                    value: _name,
                    disabled: _saving,
                    attributes: {'placeholder': 'Enter your name', 'autocomplete': 'name'},
                    onInput: (value) => setState(() {
                      _name = value;
                      _error = null;
                    }),
                  ),
                ]),
              ]),
              div(classes: 'eduma-modal__field', [
                label(htmlFor: 'eduma-profile-username', [.text('Username')]),
                div(classes: 'eduma-modal__input-wrap', [
                  edumaIcon(EdumaIcons.userTag, size: 20),
                  input<String>(
                    id: 'eduma-profile-username',
                    classes: 'eduma-modal__input',
                    type: InputType.text,
                    value: _username,
                    disabled: _saving,
                    attributes: {'placeholder': 'username', 'autocomplete': 'username'},
                    onInput: _onUsernameInput,
                  ),
                ]),
                if (usernameStatusText != null)
                  p(
                    classes: usernameProblem != null || _usernameAvailable == false
                        ? 'eduma-modal__error'
                        : 'eduma-modal__hint',
                    [.text(usernameStatusText)],
                  ),
              ]),
              div(classes: 'eduma-modal__field', [
                label(htmlFor: 'eduma-profile-email', [.text('Email')]),
                div(classes: 'eduma-modal__input-wrap', [
                  edumaIcon(EdumaIcons.mail, size: 20),
                  input<String>(
                    id: 'eduma-profile-email',
                    classes: 'eduma-modal__input',
                    type: InputType.email,
                    value: component.email,
                    disabled: true,
                    attributes: {'readonly': ''},
                  ),
                ]),
              ]),
              if (_error case final msg?) p(classes: 'eduma-modal__error', attributes: {'role': 'alert'}, [.text(msg)]),
            ]),
            div(classes: 'eduma-modal__footer', [
              button(
                classes: 'eduma-modal__btn eduma-modal__btn--primary',
                type: ButtonType.submit,
                disabled: _saving || !canSave,
                [.text(_saving ? 'Saving…' : 'Save Changes')],
              ),
            ]),
          ],
        ),
      ],
    );
  }
}

import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_confirm_dialog.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/public_user_profile_dialog.dart';
import '../../../main/presentation/widgets/main_home_helpers.dart';
import '../../data/space_detail_api.dart';
import '../../data/space_detail_models.dart';

/// Full interactive Members, Username Invite, Pending Invitations & Join Requests
/// modal matching `SpaceMembersBottomSheet` in `../eduma`.
class SpaceMembersSheet extends StatefulComponent {
  const SpaceMembersSheet({
    required this.open,
    required this.space,
    required this.members,
    required this.currentUserId,
    required this.permissions,
    required this.mutatingMemberIds,
    required this.onClose,
    required this.onOpenInviteLink,
    required this.onToggleAdmin,
    required this.onRemoveMember,
    required this.onMembersChanged,
    super.key,
  });

  final bool open;
  final SpaceDetailData space;
  final List<SpaceMember> members;
  final String currentUserId;
  final SpacePermissionsLogic permissions;
  final Set<String> mutatingMemberIds;
  final VoidCallback onClose;
  final VoidCallback onOpenInviteLink;
  final void Function(SpaceMember member, bool promote) onToggleAdmin;
  final ValueChanged<SpaceMember> onRemoveMember;
  final VoidCallback onMembersChanged;

  @override
  State<SpaceMembersSheet> createState() => _SpaceMembersSheetState();
}

class _SpaceMembersSheetState extends State<SpaceMembersSheet> {
  int _tab = 0; // 0: Members, 1: Requests, 2: Invitations
  List<SpaceJoinRequest> _requests = const [];
  List<SpacePendingInvite> _invites = const [];
  bool _loadingExtra = false;

  String _userSearch = '';
  List<SpaceUserSearchResult> _searchResults = const [];
  bool _searchingUsers = false;
  Timer? _searchTimer;
  Set<String> _busyIds = const {};

  SpaceMember? _confirmRemove;
  PublicUserProfileArgs? _inspectingUser;

  @override
  void didUpdateComponent(covariant SpaceMembersSheet oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (component.open && !oldComponent.open) {
      _tab = 0;
      _userSearch = '';
      _searchResults = const [];
      _confirmRemove = null;
      _inspectingUser = null;
      if (component.permissions.canManageMembers) {
        unawaited(_loadManagerLists());
      }
    }
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadManagerLists() async {
    setState(() => _loadingExtra = true);
    try {
      final results = await Future.wait([
        SpaceDetailApi.instance.listJoinRequests(component.space.id),
        SpaceDetailApi.instance.listInvites(component.space.id),
      ]);
      if (!mounted) return;
      setState(() {
        _requests = results[0] as List<SpaceJoinRequest>;
        _invites = results[1] as List<SpacePendingInvite>;
      });
    } finally {
      if (mounted) setState(() => _loadingExtra = false);
    }
  }

  void _onSearchUsers(String query) {
    _searchTimer?.cancel();
    setState(() => _userSearch = query);
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = const [];
        _searchingUsers = false;
      });
      return;
    }
    setState(() => _searchingUsers = true);
    _searchTimer = Timer(const Duration(milliseconds: 280), () async {
      try {
        final results = await SpaceDetailApi.instance.searchUsers(query, spaceId: component.space.id);
        if (!mounted) return;
        setState(() {
          _searchResults = results;
          _searchingUsers = false;
        });
      } catch (_) {
        if (mounted) setState(() => _searchingUsers = false);
      }
    });
  }

  Future<void> _inviteUser(SpaceUserSearchResult user) async {
    if (_busyIds.contains(user.id)) return;
    setState(() => _busyIds = {..._busyIds, user.id});
    try {
      await SpaceDetailApi.instance.sendInvites(component.space.id, [user.id]);
      if (!mounted) return;
      EdumaToast.success('Invited ${user.name}.');
      setState(() {
        _searchResults = _searchResults.where((item) => item.id != user.id).toList();
      });
      unawaited(_loadManagerLists());
      component.onMembersChanged();
    } catch (_) {
      EdumaToast.error('Could not invite ${user.name}.');
    } finally {
      if (mounted) setState(() => _busyIds = _busyIds.where((id) => id != user.id).toSet());
    }
  }

  Future<void> _respondRequest(SpaceJoinRequest req, {required bool approve}) async {
    if (_busyIds.contains(req.id)) return;
    setState(() => _busyIds = {..._busyIds, req.id});
    try {
      await SpaceDetailApi.instance.respondJoinRequest(component.space.id, req.id, approve: approve);
      if (!mounted) return;
      setState(() => _requests = _requests.where((r) => r.id != req.id).toList());
      EdumaToast.success(approve ? 'Approved ${req.userName}.' : 'Declined request.');
      if (approve) component.onMembersChanged();
    } catch (_) {
      EdumaToast.error('Could not update join request.');
    } finally {
      if (mounted) setState(() => _busyIds = _busyIds.where((id) => id != req.id).toSet());
    }
  }

  Future<void> _revokeInvite(SpacePendingInvite invite) async {
    if (_busyIds.contains(invite.id)) return;
    setState(() => _busyIds = {..._busyIds, invite.id});
    try {
      await SpaceDetailApi.instance.revokeInvite(component.space.id, invite.id);
      if (!mounted) return;
      setState(() => _invites = _invites.where((item) => item.id != invite.id).toList());
      EdumaToast.show('Invite revoked.');
    } catch (_) {
      EdumaToast.error('Could not revoke invite.');
    } finally {
      if (mounted) setState(() => _busyIds = _busyIds.where((id) => id != invite.id).toSet());
    }
  }

  @override
  Component build(BuildContext context) {
    if (!component.open) return .empty();

    if (_inspectingUser case final args?) {
      return PublicUserProfileDialog(
        args: args,
        onClose: () => setState(() => _inspectingUser = null),
      );
    }

    final perms = component.permissions;
    final canManage = perms.canManageMembers;
    final existingMemberIds = {for (final m in component.members) m.id};

    return .fragment([
      EdumaSheetDialog(
        id: 'space-members-dialog',
        open: true,
        title: 'Members (${component.members.length})',
        subtitle: canManage ? 'Manage roles, invitations and join requests' : 'People with access to this space',
        onClose: component.onClose,
        actions: [
          if (perms.canInvite)
            button(
              type: ButtonType.button,
              classes: 'eduma-desktop-pill eduma-desktop-pill--tonal',
              onClick: () {
                component.onClose();
                component.onOpenInviteLink();
              },
              [edumaIcon(EdumaIcons.link, size: 15), span([.text('Share link')])],
            ),
        ],
        body: [
          if (canManage)
            div(classes: 'space-members__tabs', [
              _tabBtn('Members (${component.members.length})', 0),
              _tabBtn('Requests (${_requests.length})', 1),
              _tabBtn('Invitations (${_invites.length})', 2),
            ]),
          if (perms.canInvite && _tab == 0)
            div(classes: 'space-members__invite-search', [
              div(classes: 'onb-search-wrap', [
                span(classes: 'onb-search-wrap__icon', [edumaIcon(EdumaIcons.userSearch, size: 17)]),
                input<String>(
                  type: InputType.text,
                  classes: 'onb-search-wrap__input',
                  value: _userSearch,
                  onInput: _onSearchUsers,
                  attributes: {'placeholder': 'Invite classmate by @username or name', 'autocomplete': 'off'},
                ),
                if (_userSearch.isNotEmpty)
                  button(
                    type: ButtonType.button,
                    classes: 'onb-search-wrap__clear',
                    attributes: {'aria-label': 'Clear search'},
                    onClick: () => _onSearchUsers(''),
                    [edumaIcon(EdumaIcons.closePlain, size: 15)],
                  ),
              ]),
              if (_searchingUsers)
                p(classes: 'eduma-modal__hint', [.text('Searching users…')])
              else if (_searchResults.isNotEmpty)
                div(classes: 'space-members__search-results', [
                  for (final user in _searchResults.where((usr) => !existingMemberIds.contains(usr.id)))
                    div(classes: 'space-detail__member-card', [
                      div(classes: 'space-detail__member-avatar', [
                        if (user.avatarUrl case final url?)
                          img(src: url, alt: '')
                        else
                          .text(mainHomeInitials(user.name)),
                      ]),
                      div(classes: 'space-detail__member-copy', [
                        strong([.text(user.name)]),
                        if (user.username case final uname?) span(classes: 'space-detail__member-handle', [.text('@$uname')]),
                      ]),
                      button(
                        type: ButtonType.button,
                        classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                        disabled: _busyIds.contains(user.id),
                        onClick: () => unawaited(_inviteUser(user)),
                        [edumaIcon(EdumaIcons.userAdd, size: 15), span([.text('Invite')])],
                      ),
                    ]),
                ]),
            ]),
          if (_tab == 0)
            div(classes: 'space-detail__members-list', [
              for (final member in component.members)
                _memberRow(member, perms),
            ])
          else if (_tab == 1) ...[
            if (_loadingExtra && _requests.isEmpty)
              p(classes: 'eduma-modal__hint', [.text('Loading requests…')])
            else if (_requests.isEmpty)
              p(classes: 'eduma-modal__hint', [.text('No pending join requests.')])
            else
              div(classes: 'space-detail__members-list', [
                for (final req in _requests)
                  div(classes: 'space-detail__member-card', [
                    div(classes: 'space-detail__member-avatar', [
                      if (req.avatarUrl case final url?)
                        img(src: url, alt: '')
                      else
                        .text(mainHomeInitials(req.userName)),
                    ]),
                    div(classes: 'space-detail__member-copy', [
                      strong([.text(req.userName)]),
                      if (req.username case final uname?) span(classes: 'space-detail__member-handle', [.text('@$uname')]),
                    ]),
                    button(
                      type: ButtonType.button,
                      classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
                      disabled: _busyIds.contains(req.id),
                      onClick: () => unawaited(_respondRequest(req, approve: true)),
                      [.text('Approve')],
                    ),
                    button(
                      type: ButtonType.button,
                      classes: 'eduma-desktop-pill',
                      disabled: _busyIds.contains(req.id),
                      onClick: () => unawaited(_respondRequest(req, approve: false)),
                      [.text('Decline')],
                    ),
                  ]),
              ]),
          ] else ...[
            if (_loadingExtra && _invites.isEmpty)
              p(classes: 'eduma-modal__hint', [.text('Loading invitations…')])
            else if (_invites.isEmpty)
              p(classes: 'eduma-modal__hint', [.text('No pending direct invitations.')])
            else
              div(classes: 'space-detail__members-list', [
                for (final invite in _invites)
                  div(classes: 'space-detail__member-card', [
                    div(classes: 'space-detail__member-avatar', [
                      if (invite.avatarUrl case final url?)
                        img(src: url, alt: '')
                      else
                        .text(mainHomeInitials(invite.userName)),
                    ]),
                    div(classes: 'space-detail__member-copy', [
                      strong([.text(invite.userName)]),
                      if (invite.username case final uname?) span(classes: 'space-detail__member-handle', [.text('@$uname')]),
                    ]),
                    button(
                      type: ButtonType.button,
                      classes: 'eduma-desktop-pill',
                      disabled: _busyIds.contains(invite.id),
                      onClick: () => unawaited(_revokeInvite(invite)),
                      [.text('Revoke')],
                    ),
                  ]),
              ]),
          ],
        ],
      ),
      EdumaConfirmDialog(
        id: 'space-remove-member-confirm',
        open: _confirmRemove != null,
        title: 'Remove member?',
        message: _confirmRemove == null
            ? ''
            : 'Remove ${_confirmRemove!.name} from “${component.space.title}”?',
        confirmLabel: 'Remove',
        destructive: true,
        onClose: () => setState(() => _confirmRemove = null),
        onConfirm: () {
          final target = _confirmRemove;
          setState(() => _confirmRemove = null);
          if (target != null) component.onRemoveMember(target);
          return Future<void>.value();
        },
      ),
    ]);
  }

  Component _tabBtn(String labelText, int idx) => button(
    type: ButtonType.button,
    classes: _tab == idx ? 'eduma-pill-button is-active' : 'eduma-pill-button',
    onClick: () => setState(() => _tab = idx),
    [.text(labelText)],
  );

  Component _memberRow(SpaceMember member, SpacePermissionsLogic perms) {
    final isSelf = member.id == component.currentUserId;
    final busy = component.mutatingMemberIds.contains(member.id);
    final canPromoteOrDemote = perms.isOwner && !isSelf && member.role != .owner;
    // Admins can only remove regular members, never owner or sibling admins.
    final canRemove = !isSelf &&
        member.role != .owner &&
        (perms.isOwner || (perms.canManageMembers && member.role == .member));
    final initials = mainHomeInitials(member.name);

    return div(classes: 'space-detail__member-card', [
      button(
        type: ButtonType.button,
        classes: 'space-detail__member-tap',
        onClick: () => setState(
          () => _inspectingUser = PublicUserProfileArgs(
            userId: member.id,
            name: member.name,
            username: member.username,
            avatarUrl: member.avatarUrl,
            isVerified: member.isVerified,
            spaceId: component.space.id,
            spaceRole: member.role.name,
          ),
        ),
        [
          div(classes: 'space-detail__member-avatar', [
            if (member.avatarUrl case final url?) img(src: url, alt: '') else .text(initials.isEmpty ? 'E' : initials),
            if (member.isOnline)
              span(classes: 'space-detail__online-dot', attributes: {'aria-label': 'Online'}, []),
          ]),
          div(classes: 'space-detail__member-copy', [
            div(classes: 'space-detail__member-name', [
              span([.text(isSelf ? '${member.name} (you)' : member.name)]),
              if (member.isVerified) edumaIcon(EdumaIcons.verify, size: 15),
            ]),
            if (member.username case final uname?) span(classes: 'space-detail__member-handle', [.text('@$uname')]),
          ]),
        ],
      ),
      span(
        classes: 'space-detail__role-chip space-detail__role-chip--${member.role.name}',
        [.text(member.role.label)],
      ),
      if (canPromoteOrDemote)
        button(
          classes: 'space-detail__icon-btn',
          type: ButtonType.button,
          disabled: busy,
          attributes: {
            'aria-label': member.role == .admin ? 'Demote ${member.name}' : 'Make ${member.name} admin',
            'title': member.role == .admin ? 'Demote admin' : 'Promote to admin',
          },
          onClick: () => component.onToggleAdmin(member, member.role != .admin),
          [edumaIcon(EdumaIcons.shieldTick, size: 16)],
        ),
      if (canRemove)
        button(
          classes: 'space-detail__icon-btn space-detail__icon-btn--danger',
          type: ButtonType.button,
          disabled: busy,
          attributes: {'aria-label': 'Remove ${member.name}', 'title': 'Remove member'},
          onClick: () => setState(() => _confirmRemove = member),
          [edumaIcon(EdumaIcons.delete, size: 16)],
        ),
    ]);
  }
}

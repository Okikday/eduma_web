import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../features/auth/data/auth_api.dart';
import '../../features/main/data/main_space.dart';
import '../../features/main/presentation/widgets/main_home_helpers.dart';
import '../data/eduma_memory_cache.dart';
import 'eduma_cover_fallback.dart';
import 'eduma_icons.dart';
import 'eduma_link.dart';
import 'eduma_report_dialog.dart';
import 'eduma_sheet_dialog.dart';

class PublicUserProfileArgs {
  const PublicUserProfileArgs({
    required this.userId,
    this.name,
    this.username,
    this.avatarUrl,
    this.isVerified = false,
    this.spaceId,
    this.spaceRole,
  });

  final String userId;
  final String? name;
  final String? username;
  final String? avatarUrl;
  final bool isVerified;
  final String? spaceId;
  final String? spaceRole;
}

/// Modal showing someone's public profile (`GET /users/{id}`), shared spaces,
/// and "Report" option, matching `UserProfileSheet` in `../eduma`.
class PublicUserProfileDialog extends StatefulComponent {
  const PublicUserProfileDialog({
    required this.args,
    required this.onClose,
    super.key,
  });

  final PublicUserProfileArgs args;
  final VoidCallback onClose;

  @override
  State<PublicUserProfileDialog> createState() => _PublicUserProfileDialogState();
}

class _PublicUserProfileDialogState extends State<PublicUserProfileDialog> {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  bool _loading = true;
  bool _notFound = false;
  String? _error;
  Map<String, dynamic>? _profile;
  bool _showReport = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateComponent(covariant PublicUserProfileDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.args.userId != component.args.userId) {
      _showReport = false;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final id = component.args.userId.trim();
    if (id.isEmpty) {
      setState(() {
        _loading = false;
        _notFound = true;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _notFound = false;
    });
    try {
      final payload = await EdumaAuthApi.instance.getAuthenticated('/users/${Uri.encodeComponent(id)}');
      if (!mounted) return;
      final raw = payload['user'] is Map
          ? Map<String, dynamic>.from(payload['user'] as Map)
          : payload;
      setState(() {
        _profile = raw;
        _loading = false;
      });
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _notFound = error.statusCode == 404;
        _error = error.statusCode == 404 ? null : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "We couldn't load this profile.";
      });
    }
  }

  List<MainSpace> _sharedSpaces() {
    final id = component.args.userId.trim();
    if (id.isEmpty) return const [];
    final cached = EdumaMemoryCache.instance.home?.spaces ?? const <MainSpace>[];
    return [
      for (final s in cached)
        if (!s.isPersonal &&
            (s.id == component.args.spaceId || s.memberPreview.any((m) => m.id == id)))
          s,
    ].take(8).toList();
  }

  @override
  Component build(BuildContext context) {
    final myId = EdumaAuthApi.instance.currentSession?.userId ?? '';
    final isSelf = component.args.userId.isNotEmpty && component.args.userId == myId;
    final profile = _profile;
    final name = '${profile?['name'] ?? component.args.name ?? 'Member'}'.trim();
    final username = '${profile?['username'] ?? component.args.username ?? ''}'.trim();
    final avatarUrl = mainHomeSafeImageUrl(profile?['avatarUrl'] ?? profile?['photoUrl'] ?? component.args.avatarUrl);
    final isVerified = (profile?['isVerified'] == true) || component.args.isVerified;
    final bio = '${profile?['bio'] ?? ''}'.trim();
    final roleLabel = switch ('${profile?['role'] ?? ''}'.toLowerCase()) {
      'tutor' => 'Tutor',
      'admin' => 'Eduma team',
      'student' => 'Student',
      _ => null,
    };
    final spaceRoleLabel = switch ((component.args.spaceRole ?? '').toLowerCase()) {
      'owner' => 'Space owner',
      'admin' => 'Space admin',
      _ => null,
    };
    final joinedAt = DateTime.tryParse('${profile?['createdAt'] ?? profile?['joinedAt'] ?? ''}');
    final joinedLabel = joinedAt == null ? null : 'Joined ${_months[joinedAt.month - 1]} ${joinedAt.year}';
    final shared = isSelf ? const <MainSpace>[] : _sharedSpaces();

    if (_showReport) {
      return EdumaReportDialog(
        target: EdumaReportTarget(
          type: EdumaReportTargetType.user,
          id: component.args.userId,
          spaceId: component.args.spaceId,
          title: name,
        ),
        onClose: () => setState(() => _showReport = false),
      );
    }

    return EdumaSheetDialog(
      id: 'eduma-public-profile-dialog',
      open: true,
      title: isSelf ? '$name (you)' : name,
      subtitle: username.isNotEmpty ? '@$username' : null,
      onClose: component.onClose,
      body: [
        div(classes: 'eduma-public-profile__hero', [
          div(classes: 'eduma-public-profile__avatar', [
            if (avatarUrl != null)
              img(src: avatarUrl, alt: name)
            else
              span([.text(mainHomeInitials(name).isEmpty ? 'E' : mainHomeInitials(name))]),
          ]),
          div(classes: 'eduma-public-profile__name-row', [
            strong([.text(isSelf ? '$name (you)' : name)]),
            if (isVerified)
              span(classes: 'eduma-public-profile__verified', attributes: {'title': 'Verified'}, [
                edumaIcon(EdumaIcons.verify, size: 18),
              ]),
          ]),
          if (username.isNotEmpty) span(classes: 'eduma-public-profile__handle', [.text('@$username')]),
          div(classes: 'eduma-public-profile__badges', [
            if (roleLabel case final r?) span(classes: 'eduma-badge', [.text(r)]),
            if (spaceRoleLabel case final sr?) span(classes: 'eduma-badge eduma-badge--soft', [.text(sr)]),
            if (joinedLabel case final j?) span(classes: 'eduma-public-profile__joined', [.text(j)]),
          ]),
          if (_loading)
            p(classes: 'eduma-modal__hint', [.text('Loading details…')]),
          if (bio.isNotEmpty) p(classes: 'eduma-public-profile__bio', [.text(bio)]),
        ]),
        if (_notFound)
          p(classes: 'eduma-modal__hint', [.text("This account isn't available any more.")])
        else if (_error case final err?)
          div(classes: 'eduma-modal__error', [
            span([.text(err)]),
            button(
              classes: 'eduma-modal__btn',
              type: ButtonType.button,
              onClick: () => unawaited(_load()),
              [.text('Retry')],
            ),
          ]),
        if (isSelf)
          div(classes: 'eduma-sheet__section', [
            edumaLink(
              to: '/profile',
              classes: 'eduma-sheet__tile',
              onClick: component.onClose,
              children: [
                span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.user, size: 20)]),
                span(classes: 'eduma-sheet__text', [
                  strong([.text('Open your profile')]),
                ]),
              ],
            ),
          ]),
        if (shared.isNotEmpty)
          div(classes: 'eduma-sheet__section', [
            h3(classes: 'eduma-sheet__section-title', [.text('SPACES YOU SHARE')]),
            for (final space in shared)
              edumaLink(
                to: '/spaceDetail?id=${Uri.encodeQueryComponent(space.id)}',
                classes: 'eduma-sheet__tile',
                onClick: component.onClose,
                children: [
                  span(classes: 'eduma-sheet__tile-icon', [
                    if (mainHomeSafeImageUrl(space.coverUrl) case final url?)
                      img(src: url, alt: space.title)
                    else
                      edumaCoverFallback(logoPercent: 60),
                  ]),
                  span(classes: 'eduma-sheet__text', [
                    strong([.text(space.title.isEmpty ? 'Untitled space' : space.title)]),
                    if (space.memberCount > 0)
                      span([.text(mainHomeMemberLabel(space.memberCount))]),
                  ]),
                ],
              ),
          ]),
        if (!isSelf && !_notFound)
          div(classes: 'eduma-sheet__section eduma-sheet__section--danger', [
            button(
              type: ButtonType.button,
              classes: 'eduma-sheet__tile eduma-sheet__tile--danger',
              onClick: () => setState(() => _showReport = true),
              [
                span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.flag, size: 20)]),
                span(classes: 'eduma-sheet__text', [
                  strong([.text(name.isEmpty ? 'Report this person' : 'Report $name')]),
                  span([.text('Private · the Eduma team reviews it')]),
                ]),
              ],
            ),
          ]),
      ],
    );
  }
}

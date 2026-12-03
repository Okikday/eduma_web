import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../auth/data/auth_api.dart';
import '../../logic/profile_actions.dart';

/// Exports the signed-in user's profile, stats, preferences, spaces & recents
/// as a local `.json` archive.
class ProfileBackupDialog extends StatefulComponent {
  const ProfileBackupDialog({
    required this.open,
    required this.session,
    required this.stats,
    required this.onClose,
    super.key,
  });

  final bool open;
  final EdumaSession session;
  final ProfileStats stats;
  final VoidCallback onClose;

  @override
  State<ProfileBackupDialog> createState() => _ProfileBackupDialogState();
}

class _ProfileBackupDialogState extends State<ProfileBackupDialog> {
  bool _exporting = false;

  Future<void> _downloadJson() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final cache = EdumaMemoryCache.instance;
      final payload = {
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        'user': component.session.user,
        'stats': {
          'notebooks': component.stats.notebooks,
          'spaces': component.stats.spaces,
          'studySeconds': component.stats.studySeconds,
        },
        'preferences': {
          'themeMode': AppPrefsSync.instance.getString('eduma_theme_mode'),
          'autoZoom': AppPrefsSync.instance.autoZoom,
          'elementSheet': AppPrefsSync.instance.elementSheet,
          'checklistProgress': AppPrefsSync.instance.checklistProgress,
          'pageStyle': AppPrefsSync.instance.pageStyleSummary,
        },
        if (cache.home case final homeData?)
          'spaces': [
            for (final sp in homeData.spaces)
              {'id': sp.id, 'title': sp.title, 'description': sp.description},
          ],
      };
      final formatted = const JsonEncoder.withIndent('  ').convert(payload);
      final blob = web.Blob(
        [formatted.toJS].toJS,
        web.BlobPropertyBag(type: 'application/json;charset=utf-8'),
      );
      final url = web.URL.createObjectURL(blob);
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
      anchor.href = url;
      anchor.download = 'eduma-backup-${DateTime.now().millisecondsSinceEpoch}.json';
      web.document.body?.append(anchor);
      anchor.click();
      anchor.remove();
      web.URL.revokeObjectURL(url);
      if (!mounted) return;
      EdumaToast.success('Downloaded JSON backup.');
      component.onClose();
    } catch (_) {
      if (mounted) EdumaToast.error('Could not generate backup file.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Component build(BuildContext context) => EdumaSheetDialog(
    id: 'eduma-backup-dialog',
    open: component.open,
    title: 'Backup & export',
    subtitle: 'Download your Eduma account profile, spaces index, and preferences as JSON',
    onClose: component.onClose,
    body: [
      p(classes: 'eduma-modal__copy', [
        .text(
          'Your spaces, pages, library progress, and streaks stay synced with your account. '
          'Exporting saves a snapshot you can keep offline.',
        ),
      ]),
    ],
    footer: [
      button(
        type: ButtonType.button,
        classes: 'eduma-modal__btn',
        disabled: _exporting,
        onClick: component.onClose,
        [.text('Cancel')],
      ),
      button(
        type: ButtonType.button,
        classes: 'eduma-modal__btn eduma-modal__btn--primary',
        disabled: _exporting,
        onClick: () => unawaited(_downloadJson()),
        [
          edumaIcon(EdumaIcons.download, size: 15),
          span([.text(_exporting ? 'Preparing…' : 'Download JSON')]),
        ],
      ),
    ],
  );
}

/// Help & Feedback modal calling `POST /feedback`, with `mailto:support@eduma.app`
/// fallback if the feedback endpoint returns 404/405/501.
class ProfileFeedbackDialog extends StatefulComponent {
  const ProfileFeedbackDialog({
    required this.open,
    required this.onClose,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;

  @override
  State<ProfileFeedbackDialog> createState() => _ProfileFeedbackDialogState();
}

class _ProfileFeedbackDialogState extends State<ProfileFeedbackDialog> {
  String _category = 'bug';
  String _message = '';
  bool _sending = false;
  String? _error;

  @override
  void didUpdateComponent(covariant ProfileFeedbackDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!oldComponent.open && component.open) {
      setState(() {
        _category = 'bug';
        _message = '';
        _sending = false;
        _error = null;
      });
    }
  }

  Future<void> _submit() async {
    final trimmed = _message.trim();
    if (_sending || trimmed.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ProfileActions.sendFeedback(category: _category, message: trimmed);
      if (!mounted) return;
      EdumaToast.success('Thanks! Feedback sent.');
      component.onClose();
    } on AuthApiException catch (err) {
      if (!mounted) return;
      if (err.statusCode == 404 || err.statusCode == 405 || err.statusCode == 501) {
        final mailto = Uri(
          scheme: 'mailto',
          path: 'support@eduma.app',
          queryParameters: {'subject': 'Eduma Web [$_category]', 'body': trimmed},
        ).toString();
        web.window.open(mailto, '_blank');
        EdumaToast.show('Opened your email app to send feedback.');
        component.onClose();
        return;
      }
      setState(() => _error = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not send feedback right now.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Component build(BuildContext context) => EdumaSheetDialog(
    id: 'eduma-feedback-dialog',
    open: component.open,
    title: 'Help & Feedback',
    subtitle: 'Report a bug, suggest a feature, or ask a question',
    onClose: component.onClose,
    body: [
      div(classes: 'eduma-profile__style-chips', [
        for (final pair in const [('bug', 'Bug'), ('feature', 'Feature'), ('general', 'General')])
          button(
            type: ButtonType.button,
            classes: _category == pair.$1 ? 'ai-history__chip is-active' : 'ai-history__chip',
            onClick: () => setState(() => _category = pair.$1),
            [.text(pair.$2)],
          ),
      ]),
      div(classes: 'eduma-modal__field', [
        label(htmlFor: 'eduma-feedback-msg', [.text('Message')]),
        textarea(
          id: 'eduma-feedback-msg',
          classes: 'eduma-library-submit__textarea',
          disabled: _sending,
          attributes: {'rows': '4', 'placeholder': 'Tell us what happened or what would help…'},
          onInput: (val) => setState(() => _message = val),
          [.text(_message)],
        ),
      ]),
      if (_error case final msg?) p(classes: 'eduma-modal__error', [.text(msg)]),
    ],
    footer: [
      button(
        type: ButtonType.button,
        classes: 'eduma-modal__btn',
        disabled: _sending,
        onClick: component.onClose,
        [.text('Cancel')],
      ),
      button(
        type: ButtonType.button,
        classes: 'eduma-modal__btn eduma-modal__btn--primary',
        disabled: _sending || _message.trim().isEmpty,
        onClick: () => unawaited(_submit()),
        [.text(_sending ? 'Sending…' : 'Send feedback')],
      ),
    ],
  );
}

/// About Eduma dialog with version & direct legal links.
class ProfileAboutDialog extends StatelessComponent {
  const ProfileAboutDialog({
    required this.open,
    required this.onClose,
    super.key,
  });

  final bool open;
  final VoidCallback onClose;

  @override
  Component build(BuildContext context) => EdumaSheetDialog(
    id: 'eduma-about-dialog',
    open: open,
    title: 'About Eduma',
    subtitle: 'Collaborative study spaces, library, and AI tools on the web',
    onClose: onClose,
    body: [
      p(classes: 'eduma-modal__copy', [
        .text('Eduma Web keeps your spaces, study streaks, calendar schedule, library, and AI assistant in sync across devices.'),
      ]),
      div(classes: 'eduma-sheet__section', [
        edumaLink(
          to: '/legalDocument?id=terms',
          classes: 'eduma-sheet__tile',
          children: [
            span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.document, size: 18)]),
            div(classes: 'eduma-sheet__tile-text', [
              strong([.text('Terms of Service')]),
              span([.text('Rules and platform agreement')]),
            ]),
            span(classes: 'eduma-sheet__tile-trail', [edumaIcon(EdumaIcons.chevronRight, size: 16)]),
          ],
        ),
        edumaLink(
          to: '/legalDocument?id=privacy',
          classes: 'eduma-sheet__tile',
          children: [
            span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.securitySafe, size: 18)]),
            div(classes: 'eduma-sheet__tile-text', [
              strong([.text('Privacy Policy')]),
              span([.text('How Eduma handles your account and data')]),
            ]),
            span(classes: 'eduma-sheet__tile-trail', [edumaIcon(EdumaIcons.chevronRight, size: 16)]),
          ],
        ),
        edumaLink(
          to: '/legalDocument?id=refund',
          classes: 'eduma-sheet__tile',
          children: [
            span(classes: 'eduma-sheet__tile-icon', [edumaIcon(EdumaIcons.crown, size: 18)]),
            div(classes: 'eduma-sheet__tile-text', [
              strong([.text('Refund Policy')]),
              span([.text('Subscription billing and refund terms')]),
            ]),
            span(classes: 'eduma-sheet__tile-trail', [edumaIcon(EdumaIcons.chevronRight, size: 16)]),
          ],
        ),
      ]),
    ],
  );
}

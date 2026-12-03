import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../features/auth/data/auth_api.dart';
import '../../features/main/data/main_space.dart';
import '../../features/main/presentation/widgets/web_dialog_helper.dart';
import 'eduma_icons.dart';
import 'eduma_toast.dart';

/// Supported report targets matching `ReportTargetType` in `../eduma`.
enum EdumaReportTargetType {
  space,
  page,
  comment,
  user,
  libraryDocument,
  notebook,
  lesson;

  String get kindLabel => switch (this) {
    space => 'space',
    page => 'page',
    comment => 'comment',
    user => 'person',
    libraryDocument => 'document',
    notebook => 'notebook',
    lesson => 'lesson',
  };
}

class EdumaReportTarget {
  const EdumaReportTarget({
    required this.type,
    required this.id,
    this.spaceId,
    this.pageId,
    this.notebookId,
    this.title = '',
  });

  final EdumaReportTargetType type;
  final String id;
  final String? spaceId;
  final String? pageId;
  final String? notebookId;
  final String title;
}

/// Unified report dialog matching `ReportSheet` (`POST /reports`) in `../eduma`.
class EdumaReportDialog extends StatefulComponent {
  const EdumaReportDialog({
    required this.target,
    required this.onClose,
    super.key,
  });

  final EdumaReportTarget target;
  final VoidCallback onClose;

  @override
  State<EdumaReportDialog> createState() => _EdumaReportDialogState();
}

class _EdumaReportDialogState extends State<EdumaReportDialog> {
  static const _dialogId = 'eduma-unified-report-dialog';
  static const _reasons = {
    'spam': 'Spam or scam',
    'harassment': 'Harassment or bullying',
    'inappropriate': 'Inappropriate or explicit content',
    'hate': 'Hate speech',
    'copyright': 'Copyright or plagiarism',
    'misinformation': 'Misleading information',
    'other': 'Something else',
  };

  String? _reason;
  String _details = '';
  String? _error;
  bool _sending = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (mounted) WebDialogHelper.syncOpen(_dialogId, true);
    });
  }

  @override
  void didUpdateComponent(covariant EdumaReportDialog oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.target.id != component.target.id ||
        oldComponent.target.type != component.target.type) {
      _reason = null;
      _details = '';
      _error = null;
      _submitted = false;
    }
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final t = component.target;
      final trimmedDetails = _details.trim();
      await EdumaAuthApi.instance.postAuthenticated(
        '/reports',
        body: {
          'targetType': t.type.name,
          'targetId': t.id,
          if (t.spaceId != null && t.spaceId!.isNotEmpty) 'spaceId': t.spaceId,
          if (t.type == EdumaReportTargetType.comment && t.pageId != null) 'pageId': t.pageId,
          if (t.type == EdumaReportTargetType.lesson && t.notebookId != null) 'notebookId': t.notebookId,
          'reason': reason,
          if (trimmedDetails.isNotEmpty) 'details': trimmedDetails,
        },
      );
      if (!mounted) return;
      setState(() {
        _sending = false;
        _submitted = true;
      });
      EdumaToast.success('Report sent. Thank you for helping keep Eduma safe.');
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.message;
      });
    } on MainApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.message;
      });
    }
  }

  @override
  Component build(BuildContext context) {
    final title = component.target.title.trim();
    final heading = title.isEmpty
        ? 'Report ${component.target.type.kindLabel}'
        : 'Report “$title”';
    return dialog(
      id: _dialogId,
      classes: 'eduma-modal main-home__report-dialog',
      attributes: {
        ...WebDialogHelper.openAttr(true),
        'aria-labelledby': 'eduma-unified-report-title',
        'closedby': 'any',
      },
      events: {
        'close': (_) {
          WebDialogHelper.resetReturnValue(_dialogId);
          component.onClose();
        },
      },
      [
        div(classes: 'eduma-modal__header', [
          div(classes: 'eduma-modal__heading', [
            h2(id: 'eduma-unified-report-title', [
              .text(_submitted ? 'Report sent' : heading),
            ]),
            p([
              .text(
                _submitted
                    ? 'The Eduma team will review your report.'
                    : 'Reports are private. The Eduma team reviews every one.',
              ),
            ]),
          ]),
          button(
            classes: 'eduma-modal__close',
            type: ButtonType.button,
            attributes: {'aria-label': 'Close report dialog'},
            onClick: component.onClose,
            [edumaIcon(EdumaIcons.closePlain, size: 16)],
          ),
        ]),
        if (!_submitted) ...[
          div(classes: 'eduma-modal__body', [
            div(
              classes: 'main-home__report-reasons',
              attributes: {'role': 'group', 'aria-label': 'What is wrong?'},
              [
                for (final entry in _reasons.entries)
                  button(
                    type: ButtonType.button,
                    classes: 'main-home__report-reason',
                    attributes: {'aria-pressed': '${_reason == entry.key}'},
                    onClick: () => setState(() => _reason = entry.key),
                    [
                      span(classes: 'main-home__report-radio', [
                        if (_reason == entry.key) span([]),
                      ]),
                      span([.text(entry.value)]),
                    ],
                  ),
              ],
            ),
            div(classes: 'eduma-modal__field', [
              label(htmlFor: 'eduma-unified-report-details', [.text('Details (optional)')]),
              textarea(
                id: 'eduma-unified-report-details',
                classes: 'eduma-modal__textarea',
                disabled: _sending,
                attributes: {'maxlength': '500', 'rows': '3'},
                onInput: (value) => setState(() => _details = value),
                [.text(_details)],
              ),
            ]),
            if (_error case final error?) p(classes: 'eduma-modal__error', attributes: {'role': 'alert'}, [.text(error)]),
          ]),
          div(classes: 'eduma-modal__footer', [
            button(
              classes: 'eduma-modal__btn',
              type: ButtonType.button,
              disabled: _sending,
              onClick: component.onClose,
              [.text('Cancel')],
            ),
            button(
              classes: 'eduma-modal__btn eduma-modal__btn--primary',
              type: ButtonType.button,
              disabled: _reason == null || _sending,
              onClick: () => unawaited(_submit()),
              [.text(_sending ? 'Sending…' : 'Send report')],
            ),
          ]),
        ] else
          div(classes: 'eduma-modal__footer', [
            button(
              classes: 'eduma-modal__btn eduma-modal__btn--primary',
              type: ButtonType.button,
              onClick: component.onClose,
              [.text('Done')],
            ),
          ]),
      ],
    );
  }
}

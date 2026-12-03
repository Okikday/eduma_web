import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../logic/sign_up_store.dart';

/// Modal prompting agreement to Eduma's Terms of Service and Privacy Policy
/// before completing Sign in or Google sign-in when this device hasn't agreed
/// to the current legal version ([SignUpStore.legalTermsVersion]).
class LegalConsentDialog extends StatelessComponent {
  const LegalConsentDialog({
    required this.open,
    required this.onClose,
    required this.onAgree,
    this.isUpdate = false,
    super.key,
  });

  final bool open;
  final bool isUpdate;
  final VoidCallback onClose;
  final VoidCallback onAgree;

  @override
  Component build(BuildContext context) {
    final title = isUpdate ? 'Updated terms and privacy' : 'Terms and privacy';
    final message = isUpdate
        ? "We've updated Eduma's Terms of Service and Privacy Policy. To continue, agree to the new versions."
        : "To continue, agree to Eduma's Terms of Service and acknowledge its Privacy Policy.";

    return EdumaSheetDialog(
      id: 'eduma-legal-consent-dialog',
      open: open,
      title: title,
      onClose: onClose,
      body: [
        p(classes: 'auth-legal-modal__copy', [.text(message)]),
        div(classes: 'auth-legal-modal__links', [
          a(
            href: '/legalDocument?id=terms',
            classes: 'auth-link',
            events: {
              'click': (event) {
                event.preventDefault();
                edumaNavigate(context, '/legalDocument?id=terms');
              },
            },
            [.text('Read Terms of Service')],
          ),
          span(classes: 'auth-legal-modal__dot', [.text(' · ')]),
          a(
            href: '/legalDocument?id=privacy',
            classes: 'auth-link',
            events: {
              'click': (event) {
                event.preventDefault();
                edumaNavigate(context, '/legalDocument?id=privacy');
              },
            },
            [.text('Read Privacy Policy')],
          ),
        ]),
      ],
      footer: [
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn',
          onClick: onClose,
          [.text('Cancel')],
        ),
        button(
          type: ButtonType.button,
          classes: 'eduma-modal__btn eduma-modal__btn--primary',
          onClick: () {
            SignUpStore.acceptCurrentTerms();
            onAgree();
          },
          [.text('Agree')],
        ),
      ],
    );
  }
}

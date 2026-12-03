import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_router/jaspr_router.dart';
import 'package:web/web.dart' as web;

import '../../../../core/presentation/eduma_link.dart';
import '../../../onboarding/data/onboarding_api.dart';
import '../../data/auth_api.dart' show edumaGoogleSignInConfigured;
import '../../logic/auth_actions.dart';
import '../../logic/sign_up_logic.dart';
import '../../logic/sign_up_store.dart';
import '../widgets/auth_frame.dart';
import '../widgets/legal_consent_dialog.dart';

class SignInPage extends StatefulComponent {
  const SignInPage({super.key, this.email = ''});

  final String email;

  @override
  State<SignInPage> createState() => SignInPageState();
}

class SignInPageState extends State<SignInPage> {
  String _email = '';
  String _password = '';
  bool _passwordVisible = false;
  bool _termsAccepted = false;
  bool _showConsentModal = false;
  bool _pendingEmailSubmit = false;
  String _pendingGoogleToken = '';
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = component.email;
    _termsAccepted = SignUpStore.hasAcceptedCurrentTerms();
  }

  void _showValidationError(String message, String targetId) {
    setState(() => _error = message);
    unawaited(
      Future<void>.delayed(Duration.zero, () {
        if (!mounted) return;
        (web.document.getElementById(targetId) as web.HTMLElement?)?.focus();
      }),
    );
  }

  Future<void> _submit() async {
    final email = _email.trim();
    if (!SignUpLogic.validEmail(email)) {
      _showValidationError('Enter a valid email address.', 'auth-email');
      return;
    }
    if (_password.length < 8) {
      _showValidationError('Please enter a valid password.', 'auth-password');
      return;
    }
    if (!_termsAccepted && !SignUpStore.hasAcceptedCurrentTerms()) {
      setState(() {
        _pendingEmailSubmit = true;
        _showConsentModal = true;
      });
      return;
    }
    unawaited(SignUpStore.acceptCurrentTerms());

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await AuthActions.signIn(email: email, password: _password);
      await SignUpStore.markSignedInHere();
      unawaited(SignUpStore.flushPendingPhoto(email: session.email.isNotEmpty ? session.email : email));
      if (!mounted) return;
      final needsSetup = !OnboardingApi.currentProfile().isSettled && !SignUpStore.hasDismissedAboutYou();
      edumaNavigate(context, needsSetup ? '/profileSetup' : '/main', replace: true);
    } on AuthApiException catch (error) {
      if (error.isEmailNotVerified) {
        await AuthActions.acceptPendingSession(error);
        if (mounted) {
          edumaNavigate(
            context,
            Uri(
              path: '/verify-email',
              queryParameters: {'email': email},
            ).toString(),
            replace: true,
          );
        }
      } else if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeGoogleSignIn(String idToken) async {
    if (idToken.isEmpty || _loading) return;
    if (!_termsAccepted && !SignUpStore.hasAcceptedCurrentTerms()) {
      setState(() {
        _pendingGoogleToken = idToken;
        _showConsentModal = true;
      });
      return;
    }
    if (!edumaGoogleSignInConfigured) {
      setState(
        () => _error = 'Google sign-in needs a web client ID. Use email sign-in for now.',
      );
      return;
    }

    unawaited(SignUpStore.acceptCurrentTerms());
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await AuthActions.googleSignIn(idToken);
      await SignUpStore.markSignedInHere();
      if (!mounted) return;
      final needsSetup = !OnboardingApi.currentProfile().isSettled && !SignUpStore.hasDismissedAboutYou();
      edumaNavigate(context, needsSetup ? '/profileSetup' : '/main', replace: true);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _googleButtonPressed() {
    setState(() {
      _error = !_termsAccepted
          ? 'Please agree to the Terms of Service and acknowledge the Privacy Policy before continuing.'
          : 'Google sign-in needs a web client ID. Use email sign-in for now.';
    });
  }

  @override
  Component build(BuildContext context) {
    final signedInBefore = SignUpStore.hasSignedInHere();
    final title = signedInBefore ? 'Welcome back' : 'Welcome to Eduma';
    final subtitle = signedInBefore
        ? 'Sign in to access your books and spaces'
        : 'Sign in, or create an account to get started';

    return authDesktopFrame(
      main_(
        classes: 'auth-page auth-page--sign-in',
        [
          input<String>(
            id: 'google-id-token',
            classes: 'auth-hidden-input',
            type: InputType.hidden,
            value: '',
            onInput: (token) => unawaited(_completeGoogleSignIn(token)),
            attributes: {'aria-hidden': 'true', 'tabindex': '-1'},
          ),
          div(classes: 'auth-header auth-header--sign-in', [
            h1(classes: 'auth-title', [
              .text(title),
            ]),
            p(classes: 'auth-subtitle', [
              .text(subtitle),
            ]),
          ]),
          form(
            classes: 'auth-form auth-form--sign-in',
            noValidate: true,
            events: {
              'submit': (event) {
                event.preventDefault();
                if (!_loading) unawaited(_submit());
              },
            },
            [
              if (_error case final message?) authError(message),
              authField(
                labelText: 'Email Address',
                name: 'email',
                value: _email,
                type: InputType.email,
                autocomplete: 'username',
                identifier: true,
                placeholder: 'Enter your email address',
                icon: 'mail01',
                onInput: (value) => setState(() {
                  _email = value;
                  _error = null;
                }),
                suffix: _email.isEmpty
                    ? null
                    : button(
                        classes: 'auth-field-suffix',
                        type: ButtonType.button,
                        onClick: () => setState(() {
                          _email = '';
                          _error = null;
                        }),
                        attributes: {'aria-label': 'Clear email address'},
                        [authIcon('cancel-circle', size: 18)],
                      ),
              ),
              authField(
                labelText: 'Password',
                name: 'password',
                value: _password,
                type: _passwordVisible ? InputType.text : InputType.password,
                autocomplete: 'current-password',
                placeholder: '••••••••',
                icon: 'lock',
                onInput: (value) => setState(() {
                  _password = value;
                  _error = null;
                }),
                suffix: button(
                  classes: 'auth-field-suffix',
                  type: ButtonType.button,
                  onClick: () => setState(() => _passwordVisible = !_passwordVisible),
                  attributes: {
                    'aria-label': _passwordVisible ? 'Hide password' : 'Show password',
                  },
                  [authIcon(_passwordVisible ? 'eye' : 'eye-off')],
                ),
              ),
              div(classes: 'auth-row--end', [
                Link(
                  to: Uri(
                    path: '/forgot-password',
                    queryParameters: {
                      if (_email.trim().isNotEmpty) 'email': _email.trim(),
                    },
                  ).toString(),
                  child: span(classes: 'auth-link auth-link-button', [
                    .text('Forgot password?'),
                  ]),
                ),
              ]),
              authSubmitButton(
                'Sign In',
                loading: _loading,
                enabled: SignUpLogic.validEmail(_email.trim()) && _password.length >= 8,
              ),
            ],
          ),
          div(classes: 'auth-social-section', [
            authDivider(
              trailing: authGoogleButton(
                termsAccepted: _termsAccepted,
                onUnavailable: _googleButtonPressed,
              ),
            ),
          ]),
          div(classes: 'auth-sign-in-footer', [
            p(classes: 'auth-switch', [
              .text('New to Eduma? '),
              Link(
                to: '/sign-up',
                child: span(classes: 'auth-link', [
                  .text('Create an account'),
                ]),
              ),
            ]),
          ]),
          LegalConsentDialog(
            open: _showConsentModal,
            isUpdate: SignUpStore.acceptedTermsVersion() != null,
            onClose: () => setState(() {
              _showConsentModal = false;
              _pendingEmailSubmit = false;
              _pendingGoogleToken = '';
            }),
            onAgree: () {
              final submitEmail = _pendingEmailSubmit;
              final token = _pendingGoogleToken;
              setState(() {
                _showConsentModal = false;
                _termsAccepted = true;
                _pendingEmailSubmit = false;
                _pendingGoogleToken = '';
              });
              if (token.isNotEmpty) {
                unawaited(_completeGoogleSignIn(token));
              } else if (submitEmail) {
                unawaited(_submit());
              }
            },
          ),
        ],
      ),
    );
  }
}

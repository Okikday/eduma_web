import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../onboarding/data/onboarding_api.dart';
import '../../data/auth_api.dart';
import '../../logic/auth_actions.dart';
import '../../logic/sign_up_store.dart';
import '../widgets/auth_frame.dart';

class VerifyEmailPage extends StatefulComponent {
  const VerifyEmailPage({
    super.key,
    this.email = '',
    this.token = '',
    this.codeJustSent = false,
  });

  final String email;
  final String token;
  final bool codeJustSent;

  @override
  State<VerifyEmailPage> createState() => VerifyEmailPageState();
}

class VerifyEmailPageState extends State<VerifyEmailPage> {
  static const _codeLength = 6;

  String _email = '';
  String _code = '';
  String _pendingToken = '';
  bool _loading = false;
  bool _checkingLink = false;
  bool _resending = false;
  bool _verified = false;
  bool _codeFocused = false;
  bool _shakeOtp = false;
  DateTime? _resendAvailableAt;
  DateTime? _lockedUntil;
  Timer? _countdownTimer;
  Timer? _shakeTimer;
  String? _error;

  String get _resolvedEmail =>
      _email.trim().isNotEmpty ? _email.trim() : (EdumaAuthApi.instance.currentSession?.email ?? '').trim();

  bool get _hasSession => EdumaAuthApi.instance.currentSession != null;

  int get _resendSecondsRemaining {
    final until = _resendAvailableAt;
    if (until == null) return 0;
    final seconds = until.difference(DateTime.now()).inSeconds;
    return seconds > 0 ? seconds : 0;
  }

  int get _lockSecondsRemaining {
    final until = _lockedUntil;
    if (until == null) return 0;
    final seconds = until.difference(DateTime.now()).inSeconds;
    return seconds > 0 ? seconds : 0;
  }

  @override
  void initState() {
    super.initState();
    _email = component.email;
    _pendingToken = component.token;
    if (_pendingToken.isNotEmpty) {
      AuthActions.scrubTokenFromAddressBar();
      Future<void>.microtask(_verify);
    } else if (component.codeJustSent) {
      _startResendCooldown();
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _shakeTimer?.cancel();
    super.dispose();
  }

  void _startResendCooldown([int seconds = 60]) {
    _resendAvailableAt = DateTime.now().add(Duration(seconds: seconds));
    _startCountdown();
  }

  void _startLock([int seconds = 0]) {
    if (seconds > 0) _lockedUntil = DateTime.now().add(Duration(seconds: seconds));
    _startCountdown();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsRemaining == 0 && _lockSecondsRemaining == 0) {
        timer.cancel();
      }
      setState(() {});
    });
  }

  Future<void> _verify() async {
    final token = _pendingToken;
    final code = token.isNotEmpty ? '' : _code.replaceAll(RegExp(r'\D'), '');
    final email = _resolvedEmail;
    if (token.isEmpty && code.length != _codeLength) {
      _triggerShake('Enter the six-digit code from your email.');
      return;
    }
    if (token.isEmpty && email.isEmpty && !_hasSession) {
      setState(() => _error = 'Sign in to enter your code.');
      return;
    }
    if (_lockSecondsRemaining > 0) return;

    setState(() {
      _loading = true;
      _checkingLink = token.isNotEmpty;
      _error = null;
      _pendingToken = '';
    });
    try {
      final session = await AuthActions.verifyEmail(
        code: code,
        email: email,
        token: token,
      );
      if (!mounted) return;
      if (session != null) {
        await SignUpStore.markSignedInHere();
        unawaited(SignUpStore.flushPendingPhoto(email: session.email.isNotEmpty ? session.email : email));
        if (!mounted) return;
        EdumaToast.success('Email verified!');
        final needsSetup = !OnboardingApi.currentProfile().isSettled && !SignUpStore.hasDismissedAboutYou();
        edumaNavigate(context, needsSetup ? '/profileSetup' : '/main', replace: true);
      } else {
        setState(() => _verified = true);
      }
    } on AuthApiException catch (error) {
      if (!mounted) return;
      final retryAfter = int.tryParse('${error.details['retryAfter'] ?? ''}');
      if (error.statusCode == 429 && retryAfter != null && retryAfter > 0) {
        _startLock(retryAfter);
      }
      final codeName = (error.code ?? '').toUpperCase();
      final message = switch (codeName) {
        'INVALID_CODE' => "That code isn't right. Check the email and try again.",
        'EXPIRED' || 'CODE_EXPIRED' => 'That code has expired. Send yourself a new one.',
        _ when error.statusCode == 401 && email.isEmpty => 'Sign in to enter your code.',
        _ => error.message,
      };
      _triggerShake(message);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _checkingLink = false;
        });
      }
    }
  }

  void _triggerShake(String message) {
    _shakeTimer?.cancel();
    setState(() {
      _error = message;
      _shakeOtp = true;
    });
    _shakeTimer = Timer(const Duration(milliseconds: 420), () {
      if (mounted) setState(() => _shakeOtp = false);
    });
  }

  Future<void> _signOutAndSwitch() async {
    await AuthActions.signOut();
    if (mounted) edumaNavigate(context, '/sign-in', replace: true);
  }

  Future<void> _resend() async {
    if (_resendSecondsRemaining > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await AuthActions.resendVerification(email: _resolvedEmail);
      if (mounted) _startResendCooldown();
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      final retryAfter = int.tryParse('${error.details['retryAfter'] ?? ''}');
      if (error.statusCode == 429 && retryAfter != null && retryAfter > 0) {
        _startResendCooldown(retryAfter);
      }
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _onCodeChanged(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final code = digits.length <= _codeLength ? digits : digits.substring(0, _codeLength);
    setState(() {
      _pendingToken = '';
      _code = code;
      _error = null;
    });
    if (code.length == _codeLength && !_loading) unawaited(_verify());
  }

  String get _subtitle => _email.isEmpty
      ? 'Enter the 6-digit code from the email we sent you.'
      : 'Enter the 6-digit code we sent to ${_email.trim()}.';

  String get _resendLabel => _resending
      ? 'Sending…'
      : _resendSecondsRemaining > 0
      ? 'Resend code in ${_resendSecondsRemaining}s'
      : 'Resend code';

  @override
  Component build(BuildContext context) {
    final showSignedOutCard =
        !_verified && !_checkingLink && !_hasSession && _resolvedEmail.isEmpty && _pendingToken.isEmpty;

    return authDesktopFrame(
      main_(
        classes: 'auth-page auth-page--route',
        [
          authRouteTopBar(
            title: 'Verify your email',
            label: _hasSession ? 'Not now' : 'Back to sign in',
            onBack: () => edumaNavigate(context, '/sign-in'),
          ),
          div(classes: 'auth-verify-scroll', [
            if (showSignedOutCard)
              section(classes: 'auth-verify-content', [
                div(classes: 'auth-empty-card', [
                  div(classes: 'auth-empty-card__icon', [
                    edumaIcon(EdumaIcons.smsNotification, size: 26),
                  ]),
                  h1(classes: 'auth-empty-card__title', [
                    .text("We couldn't verify your email"),
                  ]),
                  p(classes: 'auth-empty-card__body', [
                    .text('This link has expired. Sign in, then enter the code from your email.'),
                  ]),
                  edumaLink(
                    to: '/sign-in',
                    classes: 'auth-empty-card__cta',
                    children: [
                      edumaIcon(EdumaIcons.login, size: 15),
                      span([.text('Sign in')]),
                    ],
                  ),
                ]),
              ])
            else
              section(
                classes: _verified ? 'auth-verify-content' : 'auth-verify-content',
                [
                  if (_verified)
                    div(classes: 'auth-empty-card', [
                      div(classes: 'auth-empty-card__icon', [
                        authIcon('check', size: 26),
                      ]),
                      h1(classes: 'auth-empty-card__title', [
                        .text('Email verified'),
                      ]),
                      p(classes: 'auth-empty-card__body', [
                        .text('Thanks for confirming your email address. Sign in to continue.'),
                      ]),
                      edumaLink(
                        to: '/sign-in',
                        classes: 'auth-empty-card__cta',
                        children: [
                          edumaIcon(EdumaIcons.login, size: 15),
                          span([.text('Sign in')]),
                        ],
                      ),
                    ])
                  else ...[
                    div(classes: 'auth-icon-tile', [
                      authIcon('sms-tracking', size: 22),
                    ]),
                    p(classes: 'auth-verify-copy', [
                      .text(_subtitle),
                    ]),
                    if (_checkingLink && _loading)
                      p(classes: 'auth-verify-status', [
                        .text('Confirming your email…'),
                      ])
                    else ...[
                      form(
                        classes: 'auth-verify-form',
                        noValidate: true,
                        events: {
                          'submit': (event) {
                            event.preventDefault();
                            if (!_loading) unawaited(_verify());
                          },
                        },
                        [
                          div(
                            classes: [
                              'auth-otp',
                              if (_codeFocused) 'auth-otp--focused',
                              if (_shakeOtp) 'is-shaking',
                            ].join(' '),
                            [
                              for (var index = 0; index < _codeLength; index++)
                                span(
                                  classes: [
                                    'auth-otp-digit',
                                    if (_codeFocused && index == _code.length.clamp(0, _codeLength - 1))
                                      'auth-otp-digit--active',
                                    if (_error != null) 'auth-otp-digit--error',
                                    if (_loading || _lockSecondsRemaining > 0) 'auth-otp-digit--disabled',
                                  ].join(' '),
                                  [
                                    .text(index < _code.length ? _code[index] : ''),
                                  ],
                                ),
                              input<String>(
                                id: 'verify-code',
                                classes: 'auth-otp-input',
                                type: InputType.text,
                                name: 'verificationCode',
                                value: _code,
                                disabled: _loading || _lockSecondsRemaining > 0,
                                onInput: _onCodeChanged,
                                events: {
                                  'focus': (_) => setState(() => _codeFocused = true),
                                  'blur': (_) => setState(() => _codeFocused = false),
                                },
                                attributes: {
                                  'aria-label': 'Six-digit verification code',
                                  'aria-describedby': 'verify-code-status',
                                  if (_error != null) 'aria-invalid': 'true',
                                  'autocomplete': 'one-time-code',
                                  'autofocus': '',
                                  'inputmode': 'numeric',
                                  'maxlength': '6',
                                  'pattern': '[0-9]*',
                                  'required': '',
                                  'spellcheck': 'false',
                                  'enterkeyhint': 'done',
                                },
                              ),
                            ],
                          ),
                          div(
                            id: 'verify-code-status',
                            classes: 'auth-verify-status',
                            attributes: {'role': 'status', 'aria-live': 'polite'},
                            [
                              if (_lockSecondsRemaining > 0)
                                .text(
                                  'Too many attempts. Try again in ${_lockSecondsRemaining}s.',
                                )
                              else if (_error case final message?)
                                .text(message),
                            ],
                          ),
                          button(
                            classes: 'auth-submit auth-verify-button',
                            type: ButtonType.submit,
                            disabled: _loading || _lockSecondsRemaining > 0 || _code.length != _codeLength,
                            [
                              .text('Verify'),
                              if (_loading) span(classes: 'auth-spinner', []),
                            ],
                          ),
                        ],
                      ),
                      div(classes: 'auth-resend-row', [
                        span([.text("Didn't get it? Check spam, or")]),
                        button(
                          classes: 'auth-text-button',
                          type: ButtonType.button,
                          disabled: _resending || _resendSecondsRemaining > 0,
                          onClick: _resend,
                          [.text(_resendLabel)],
                        ),
                      ]),
                      if (_hasSession)
                        div(classes: 'auth-resend-row', [
                          button(
                            classes: 'auth-text-button',
                            type: ButtonType.button,
                            onClick: () => unawaited(_signOutAndSwitch()),
                            [.text('Sign out')],
                          ),
                        ]),
                    ],
                  ],
                ],
              ),
          ]),
        ],
      ),
    );
  }
}

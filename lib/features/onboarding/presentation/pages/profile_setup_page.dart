import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/onboarding_api.dart';
import '../../data/onboarding_catalog.dart';
import '../widgets/onboarding_step_widgets.dart';

/// Multi-step "About you" onboarding screen (`/profileSetup`) matching `OnboardingFlowView`.
class ProfileSetupPage extends StatefulComponent {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  late LearnerProfileData _draft;
  OnboardingStep _step = OnboardingStep.role;
  String _schoolQuery = '';
  List<InstitutionData> _schoolResults = const [];
  bool _schoolLoading = false;
  String _fieldQuery = '';
  bool _saving = false;
  LearnerSyncOutcome? _outcome;
  Timer? _schoolTimer;

  @override
  void initState() {
    super.initState();
    _draft = OnboardingApi.currentProfile();
    _schoolResults = InstitutionCatalog.popular(_draft.learnerType);
    _restoreIfSignedOut();
  }

  Future<void> _restoreIfSignedOut() async {
    final session = await EdumaAuthApi.instance.restoreSession();
    if (!mounted) return;
    if (session == null) {
      edumaNavigate(context, '/sign-in', replace: true);
      return;
    }
    setState(() {
      _draft = OnboardingApi.currentProfile();
      _schoolResults = InstitutionCatalog.popular(_draft.learnerType);
    });
  }

  @override
  void dispose() {
    _schoolTimer?.cancel();
    super.dispose();
  }

  List<OnboardingStep> get _questions => OnboardingLogic.questionsFor(_draft.learnerType);
  int get _questionIndex => _questions.indexOf(_step).clamp(0, _questions.length);
  bool get _isDone => _step == OnboardingStep.done;
  bool get _isFirst => _step == OnboardingStep.role;
  bool get _isLastQuestion => _questions.isNotEmpty && _step == _questions.last;
  bool get _canContinue => OnboardingLogic.isAnswered(_step, _draft);

  void _onSchoolQueryChanged(String value) {
    _schoolTimer?.cancel();
    setState(() => _schoolQuery = value);
    if (value.trim().isEmpty) {
      setState(() {
        _schoolResults = InstitutionCatalog.popular(_draft.learnerType);
        _schoolLoading = false;
      });
      return;
    }
    setState(() => _schoolLoading = true);
    _schoolTimer = Timer(const Duration(milliseconds: 220), () async {
      final results = await OnboardingApi.searchInstitutions(value, type: _draft.learnerType);
      if (!mounted) return;
      setState(() {
        _schoolResults = results;
        _schoolLoading = false;
      });
    });
  }

  void _selectRole(LearnerType type) {
    final nextDraft = OnboardingLogic.applyType(_draft, type);
    final nextStep = OnboardingLogic.next(OnboardingStep.role, type) ?? OnboardingStep.done;
    setState(() {
      _draft = nextDraft;
      _step = nextStep;
      if (_schoolQuery.trim().isEmpty) {
        _schoolResults = InstitutionCatalog.popular(type);
      }
    });
  }

  void _back() {
    if (_saving || _isDone) return;
    final prev = OnboardingLogic.previous(_step, _draft.learnerType);
    if (prev == null) {
      unawaited(_notNow());
      return;
    }
    setState(() => _step = prev);
  }

  void _skip() {
    if (_saving || _isDone) return;
    if (_isLastQuestion) {
      unawaited(_finish());
      return;
    }
    final next = OnboardingLogic.next(_step, _draft.learnerType);
    if (next != null) setState(() => _step = next);
  }

  void _primary() {
    if (_saving) return;
    if (_isDone) {
      edumaNavigate(context, '/main', replace: true);
      return;
    }
    if (!_canContinue) return;
    if (_isLastQuestion) {
      unawaited(_finish());
      return;
    }
    final next = OnboardingLogic.next(_step, _draft.learnerType);
    if (next != null) setState(() => _step = next);
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    final res = await OnboardingApi.saveProfile(_draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _draft = res.profile;
      _outcome = res.outcome;
      _step = OnboardingStep.done;
    });
  }

  Future<void> _notNow() async {
    await OnboardingApi.dismissAboutYou();
    if (mounted) edumaNavigate(context, '/main', replace: true);
  }

  @override
  Component build(BuildContext context) {
    final userName = '${EdumaAuthApi.instance.currentSession?.user['name'] ?? ''}'.trim();
    final copy = OnboardingLogic.copyFor(
      _step,
      _draft.learnerType,
      firstName: OnboardingLogic.firstName(userName),
    );
    final count = _questions.length;
    final filled = _isDone ? count : _questionIndex + 1;
    final ctaLabel = _isDone ? 'Start learning' : (_isLastQuestion ? 'Finish' : 'Continue');

    return main_(
      classes: 'onb-flow-page',
      attributes: {'tabindex': '0'},
      events: {
        'keydown': (event) {
          final dynamic e = event;
          final key = e.key?.toString() ?? '';
          final tag = e.target?.tagName?.toString().toUpperCase() ?? '';
          final typing = tag == 'INPUT' || tag == 'TEXTAREA';
          if (key == 'Enter' && !typing) {
            _primary();
          } else if (key == 'Escape' && !typing && !_isDone) {
            _back();
          }
        },
      },
      [
        div(classes: 'onb-flow-card', [
          header(classes: 'auth-signup-topbar onb-flow-topbar', [
            button(
              type: ButtonType.button,
              classes: _isDone ? 'auth-topbar-button auth-skip--hidden' : 'auth-topbar-button',
              disabled: _isDone,
              attributes: {'aria-label': 'Not now'},
              onClick: () => unawaited(_notNow()),
              [edumaIcon(EdumaIcons.closePlain, size: 18)],
            ),
            div(
              classes: 'auth-step-progress',
              attributes: {
                'role': 'progressbar',
                'aria-valuemin': '1',
                'aria-valuemax': '$count',
                'aria-valuenow': '$filled',
              },
              [
                for (var i = 0; i < count; i++)
                  span(
                    classes: i < filled
                        ? 'auth-step-progress__segment auth-step-progress__segment--filled'
                        : 'auth-step-progress__segment',
                    [],
                  ),
              ],
            ),
            button(
              type: ButtonType.button,
              classes: _isDone ? 'auth-skip auth-skip--hidden' : 'auth-skip',
              disabled: _isDone || _saving,
              onClick: _skip,
              [.text('Skip')],
            ),
          ]),
          section(classes: 'onb-flow-body', [
            div(classes: 'auth-step-header', [
              h1(classes: 'auth-title', [.text(copy.title)]),
              p(classes: 'auth-subtitle', [.text(copy.helper)]),
            ]),
            buildOnboardingStepContent(
              step: _step,
              draft: _draft,
              schoolQuery: _schoolQuery,
              schoolResults: _schoolResults,
              schoolLoading: _schoolLoading,
              fieldQuery: _fieldQuery,
              saveOutcome: _outcome,
              onSelectRole: _selectRole,
              onSchoolQueryChanged: _onSchoolQueryChanged,
              onSelectSchool: (inst) => setState(() {
                _draft = _draft.copyWith(institution: () => inst);
              }),
              onSelectLevel: (levelCode) => setState(() {
                _draft = _draft.copyWith(level: () => levelCode);
              }),
              onFieldQueryChanged: (q) => setState(() => _fieldQuery = q),
              onSelectField: (field) => setState(() {
                _draft = _draft.copyWith(fieldOfStudy: () => field);
              }),
              onToggleGoal: (goalCode) => setState(() {
                _draft = _draft.copyWith(goals: OnboardingLogic.toggleGoal(_draft.goals, goalCode));
              }),
            ),
          ]),
          footer(classes: 'auth-bottom-bar onb-flow-footer', [
            div(classes: 'auth-step-actions', [
              if (!_isFirst && !_isDone)
                button(
                  type: ButtonType.button,
                  classes: 'auth-secondary-button',
                  disabled: _saving,
                  onClick: _back,
                  [.text('Back')],
                ),
              button(
                type: ButtonType.button,
                classes: 'auth-submit',
                disabled: _saving || !_canContinue,
                onClick: _primary,
                [
                  .text(ctaLabel),
                  if (_saving)
                    span(classes: 'auth-spinner', [])
                  else
                    span(classes: 'auth-button-trailing', [edumaIcon(EdumaIcons.chevronRight, size: 18)]),
                ],
              ),
            ]),
          ]),
        ]),
      ],
    );
  }
}

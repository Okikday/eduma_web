import 'dart:async';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_sheet_dialog.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../auth/data/auth_api.dart';
import '../../data/onboarding_api.dart';
import '../../data/onboarding_catalog.dart';
import 'onboarding_step_widgets.dart';

/// Profile -> "About you" overview + per-step editor modal matching
/// `AboutYouSheet` + `AboutYouStepSheet` in `../eduma`.
class AboutYouDialog extends StatefulComponent {
  const AboutYouDialog({
    required this.onClose,
    this.onSaved,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<LearnerProfileData>? onSaved;

  @override
  State<AboutYouDialog> createState() => _AboutYouDialogState();
}

class _AboutYouDialogState extends State<AboutYouDialog> {
  late LearnerProfileData _saved;
  late LearnerProfileData _draft;
  OnboardingStep? _editingStep;
  String _schoolQuery = '';
  List<InstitutionData> _schoolResults = const [];
  bool _schoolLoading = false;
  String _fieldQuery = '';
  bool _saving = false;
  Timer? _schoolTimer;
  bool _pending = false;
  bool _deviceOnly = false;

  @override
  void initState() {
    super.initState();
    _saved = OnboardingApi.currentProfile();
    _draft = _saved;
    final uid = EdumaAuthApi.instance.currentSession?.userId ?? '';
    final cached = OnboardingApi.readCached(uid);
    _pending = cached?.pending == true;
    _deviceOnly = cached?.deviceOnly == true;
    _schoolResults = InstitutionCatalog.popular(_draft.learnerType);
  }

  @override
  void dispose() {
    _schoolTimer?.cancel();
    super.dispose();
  }

  EdumaIconData _stepIcon(OnboardingStep step) => switch (step) {
    OnboardingStep.role => EdumaIcons.userTag,
    OnboardingStep.school => EdumaIcons.archiveBook,
    OnboardingStep.level => EdumaIcons.ranking,
    OnboardingStep.field => EdumaIcons.book1,
    OnboardingStep.goals => EdumaIcons.flag,
    OnboardingStep.done => EdumaIcons.tickCircle,
  };

  void _openStep(OnboardingStep step) {
    setState(() {
      _draft = _saved;
      _editingStep = step;
      _schoolQuery = '';
      _fieldQuery = '';
      _schoolResults = InstitutionCatalog.popular(_draft.learnerType);
    });
  }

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

  Future<void> _saveEdit() async {
    setState(() => _saving = true);
    final res = await OnboardingApi.saveProfile(_draft);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = res.profile;
      _editingStep = null;
      _pending = res.outcome == LearnerSyncOutcome.savedOnDevice;
      _deviceOnly = res.outcome == LearnerSyncOutcome.deviceOnly;
    });
    component.onSaved?.call(res.profile);
    EdumaToast.success(
      switch (res.outcome) {
        LearnerSyncOutcome.synced => 'Saved.',
        LearnerSyncOutcome.savedOnDevice => "Saved on this device. It syncs when you're back online.",
        LearnerSyncOutcome.deviceOnly => 'Saved on this device.',
      },
    );
  }

  @override
  Component build(BuildContext context) {
    final editing = _editingStep;
    if (editing != null) {
      final copy = OnboardingLogic.copyFor(editing, _draft.learnerType);
      return EdumaSheetDialog(
        id: 'eduma-about-you-step-dialog',
        open: true,
        title: copy.title,
        subtitle: copy.helper,
        onClose: () => setState(() => _editingStep = null),
        body: [
          buildOnboardingStepContent(
            step: editing,
            draft: _draft,
            schoolQuery: _schoolQuery,
            schoolResults: _schoolResults,
            schoolLoading: _schoolLoading,
            fieldQuery: _fieldQuery,
            saveOutcome: null,
            onSelectRole: (type) => setState(() => _draft = OnboardingLogic.applyType(_draft, type)),
            onSchoolQueryChanged: _onSchoolQueryChanged,
            onSelectSchool: (inst) => setState(() => _draft = _draft.copyWith(institution: () => inst)),
            onSelectLevel: (levelCode) => setState(() => _draft = _draft.copyWith(level: () => levelCode)),
            onFieldQueryChanged: (q) => setState(() => _fieldQuery = q),
            onSelectField: (f) => setState(() => _draft = _draft.copyWith(fieldOfStudy: () => f)),
            onToggleGoal: (c) => setState(
              () => _draft = _draft.copyWith(goals: OnboardingLogic.toggleGoal(_draft.goals, c)),
            ),
          ),
        ],
        footer: [
          button(
            type: ButtonType.button,
            classes: 'eduma-modal__btn',
            disabled: _saving,
            onClick: () => setState(() => _editingStep = null),
            [.text('Back')],
          ),
          button(
            type: ButtonType.button,
            classes: 'eduma-modal__btn eduma-modal__btn--primary',
            disabled: _saving,
            onClick: () => unawaited(_saveEdit()),
            [.text(_saving ? 'Saving…' : 'Save')],
          ),
        ],
      );
    }

    final answers = {
      for (final pair in OnboardingLogic.answers(_saved)) pair.$1: pair.$2,
    };
    final note = _pending
        ? "Saved on this device. It syncs when you're back online."
        : (_deviceOnly ? 'Saved on this device.' : null);

    return EdumaSheetDialog(
      id: 'eduma-about-you-dialog',
      open: true,
      title: 'About you',
      subtitle: 'Eduma uses this to fit how you learn',
      onClose: component.onClose,
      body: [
        div(classes: 'eduma-sheet__section', [
          for (final step in OnboardingLogic.questionsFor(_saved.learnerType))
            button(
              type: ButtonType.button,
              classes: 'eduma-sheet__tile',
              onClick: () => _openStep(step),
              [
                span(classes: 'eduma-sheet__tile-icon', [edumaIcon(_stepIcon(step), size: 18)]),
                div(classes: 'eduma-sheet__tile-text', [
                  strong([.text(step.label)]),
                  span([.text(answers[step] ?? 'Add')]),
                ]),
                span(classes: 'eduma-sheet__tile-trail', [edumaIcon(EdumaIcons.chevronRight, size: 16)]),
              ],
            ),
        ]),
        if (note != null)
          p(classes: 'onb-done-note', [
            edumaIcon(EdumaIcons.infoCircle, size: 16),
            span([.text(note)]),
          ]),
      ],
    );
  }
}

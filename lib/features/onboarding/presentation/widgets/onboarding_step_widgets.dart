import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../data/onboarding_api.dart';
import '../../data/onboarding_catalog.dart';

EdumaIconData onboardingTypeIcon(LearnerType type) => switch (type) {
  LearnerType.secondary => EdumaIcons.book1,
  LearnerType.undergraduate => EdumaIcons.archiveBook,
  LearnerType.postgraduate => EdumaIcons.award,
  LearnerType.phd => EdumaIcons.magicStar,
  LearnerType.teacher => EdumaIcons.teacher,
  LearnerType.selfLearner => EdumaIcons.lampCharge,
  LearnerType.other => EdumaIcons.userTag,
};

EdumaIconData onboardingGoalIcon(String code) => switch (code) {
  'exam_prep' => EdumaIcons.taskSquare,
  'understand' => EdumaIcons.lampCharge,
  'organise_notes' => EdumaIcons.note2,
  'practice' => EdumaIcons.flash,
  'group_study' => EdumaIcons.people,
  'deadlines' => EdumaIcons.calendar,
  'research' => EdumaIcons.documentText1,
  'writing' => EdumaIcons.edit,
  'lesson_prep' => EdumaIcons.archiveBook,
  'share_materials' => EdumaIcons.share,
  'make_quizzes' => EdumaIcons.noteText,
  'routine' => EdumaIcons.timer,
  _ => EdumaIcons.magicStar,
};

Component buildOnboardingStepContent({
  required OnboardingStep step,
  required LearnerProfileData draft,
  required String schoolQuery,
  required List<InstitutionData> schoolResults,
  required bool schoolLoading,
  required String fieldQuery,
  required LearnerSyncOutcome? saveOutcome,
  required ValueChanged<LearnerType> onSelectRole,
  required ValueChanged<String> onSchoolQueryChanged,
  required ValueChanged<InstitutionData?> onSelectSchool,
  required ValueChanged<String> onSelectLevel,
  required ValueChanged<String> onFieldQueryChanged,
  required ValueChanged<String> onSelectField,
  required ValueChanged<String> onToggleGoal,
}) => switch (step) {
  OnboardingStep.role => div(classes: 'onb-choice-list', [
    for (final type in LearnerType.values)
      button(
        type: ButtonType.button,
        classes: draft.learnerType == type ? 'onb-choice-tile onb-choice-tile--selected' : 'onb-choice-tile',
        onClick: () => onSelectRole(type),
        [
          span(classes: 'onb-choice-tile__icon', [edumaIcon(onboardingTypeIcon(type), size: 20)]),
          div(classes: 'onb-choice-tile__text', [
            strong([.text(type.label)]),
            span([.text(type.blurb)]),
          ]),
          if (draft.learnerType == type)
            span(classes: 'onb-choice-tile__check', [edumaIcon(EdumaIcons.tickCircleFilled, size: 20)])
          else
            span(classes: 'onb-choice-tile__radio', attributes: {'aria-hidden': 'true'}, []),
        ],
      ),
  ]),
  OnboardingStep.school => _schoolStep(
    draft: draft,
    query: schoolQuery,
    results: schoolResults,
    loading: schoolLoading,
    onQueryChanged: onSchoolQueryChanged,
    onSelect: onSelectSchool,
  ),
  OnboardingStep.level => _levelStep(draft: draft, onSelect: onSelectLevel),
  OnboardingStep.field => _fieldStep(
    draft: draft,
    query: fieldQuery,
    onQueryChanged: onFieldQueryChanged,
    onSelect: onSelectField,
  ),
  OnboardingStep.goals => div(classes: 'onb-choice-list', [
    for (final g in OnboardingCatalog.goalsFor(draft.learnerType))
      button(
        type: ButtonType.button,
        classes: draft.goals.contains(g.code) ? 'onb-choice-tile onb-choice-tile--selected' : 'onb-choice-tile',
        onClick: () => onToggleGoal(g.code),
        [
          span(classes: 'onb-choice-tile__icon', [edumaIcon(onboardingGoalIcon(g.code), size: 20)]),
          div(classes: 'onb-choice-tile__text', [
            strong([.text(g.label)]),
            if (g.blurb case final blurb?) span([.text(blurb)]),
          ]),
          if (draft.goals.contains(g.code))
            span(classes: 'onb-choice-tile__check', [edumaIcon(EdumaIcons.tickCircleFilled, size: 20)])
          else
            span(classes: 'onb-choice-tile__radio', attributes: {'aria-hidden': 'true'}, []),
        ],
      ),
  ]),
  OnboardingStep.done => _doneStep(draft: draft, outcome: saveOutcome),
};

Component _schoolStep({
  required LearnerProfileData draft,
  required String query,
  required List<InstitutionData> results,
  required bool loading,
  required ValueChanged<String> onQueryChanged,
  required ValueChanged<InstitutionData?> onSelect,
}) {
  final cleaned = OnboardingLogic.cleanName(query);
  final showAdd =
      cleaned != null &&
      !OnboardingLogic.hasExact(results.map((inst) => inst.name), cleaned) &&
      (draft.institution?.name.toLowerCase() != cleaned.toLowerCase());
  final heading = query.trim().isEmpty ? 'Popular' : 'Matches';

  return div(classes: 'onb-search-step', [
    div(classes: 'onb-search-wrap', [
      span(classes: 'onb-search-wrap__icon', [edumaIcon(EdumaIcons.search, size: 18)]),
      input<String>(
        type: InputType.text,
        classes: 'onb-search-wrap__input',
        value: query,
        onInput: onQueryChanged,
        attributes: {
          'autocomplete': 'off',
          'placeholder': 'Search your school, polytechnic or university',
        },
      ),
      if (query.isNotEmpty)
        button(
          type: ButtonType.button,
          classes: 'onb-search-wrap__clear',
          attributes: {'aria-label': 'Clear search'},
          onClick: () => onQueryChanged(''),
          [edumaIcon(EdumaIcons.closePlain, size: 16)],
        ),
    ]),
    if (draft.institution case final selected?)
      div(classes: 'onb-selected-pill', [
        span(classes: 'onb-selected-pill__label', [
          edumaIcon(EdumaIcons.archiveBook, size: 16),
          strong([.text(selected.name)]),
        ]),
        button(
          type: ButtonType.button,
          classes: 'onb-selected-pill__remove',
          onClick: () => onSelect(null),
          [.text('Clear')],
        ),
      ]),
    if (loading)
      p(classes: 'onb-hint', [.text('Searching schools…')])
    else ...[
      if (results.isNotEmpty) p(classes: 'onb-group-title', [.text(heading)]),
      div(classes: 'onb-choice-list', [
        for (final inst in results)
          button(
            type: ButtonType.button,
            classes: draft.institution == inst ? 'onb-choice-tile onb-choice-tile--selected' : 'onb-choice-tile',
            onClick: () => onSelect(inst),
            [
              div(classes: 'onb-choice-tile__text', [
                strong([.text(inst.name)]),
                if (inst.shortName != null || inst.location != null)
                  span([
                    .text([
                      if (inst.shortName != null) inst.shortName!,
                      if (inst.location != null) inst.location!,
                    ].join(' · ')),
                  ]),
              ]),
              if (draft.institution == inst)
                span(classes: 'onb-choice-tile__check', [edumaIcon(EdumaIcons.tickCircleFilled, size: 20)]),
            ],
          ),
        if (showAdd)
          button(
            type: ButtonType.button,
            classes: 'onb-choice-tile onb-choice-tile--add',
            onClick: () => onSelect(InstitutionData(name: cleaned)),
            [
              span(classes: 'onb-choice-tile__icon', [edumaIcon(EdumaIcons.add, size: 18)]),
              div(classes: 'onb-choice-tile__text', [
                strong([.text('Add "$cleaned"')]),
                span([.text('Use this school name')]),
              ]),
            ],
          ),
      ]),
    ],
  ]);
}

Component _levelStep({
  required LearnerProfileData draft,
  required ValueChanged<String> onSelect,
}) {
  final groups = OnboardingCatalog.levelsFor(draft.learnerType);
  return div(classes: 'onb-level-groups', [
    for (final group in groups)
      div(classes: 'onb-level-group', [
        if (group.title case final title?) p(classes: 'onb-group-title', [.text(title)]),
        if (group.options.any((o) => o.blurb != null))
          div(classes: 'onb-choice-list', [
            for (final opt in group.options)
              button(
                type: ButtonType.button,
                classes: draft.level == opt.code ? 'onb-choice-tile onb-choice-tile--selected' : 'onb-choice-tile',
                onClick: () => onSelect(opt.code),
                [
                  div(classes: 'onb-choice-tile__text', [
                    strong([.text(opt.label)]),
                    if (opt.blurb case final blurb?) span([.text(blurb)]),
                  ]),
                  if (draft.level == opt.code)
                    span(classes: 'onb-choice-tile__check', [edumaIcon(EdumaIcons.tickCircleFilled, size: 20)]),
                ],
              ),
          ])
        else
          div(classes: 'onb-chip-grid', [
            for (final opt in group.options)
              button(
                type: ButtonType.button,
                classes: draft.level == opt.code ? 'onb-chip onb-chip--selected' : 'onb-chip',
                onClick: () => onSelect(opt.code),
                [.text(opt.label)],
              ),
          ]),
      ]),
  ]);
}

Component _fieldStep({
  required LearnerProfileData draft,
  required String query,
  required ValueChanged<String> onQueryChanged,
  required ValueChanged<String> onSelect,
}) {
  final matches = OnboardingLogic.fieldMatches(draft.learnerType, query);
  final cleaned = OnboardingLogic.cleanName(query, max: OnboardingLogic.maxField);
  final showAdd =
      cleaned != null &&
      !OnboardingLogic.hasExact(matches, cleaned) &&
      draft.fieldOfStudy?.toLowerCase() != cleaned.toLowerCase();

  return div(classes: 'onb-search-step', [
    div(classes: 'onb-search-wrap', [
      span(classes: 'onb-search-wrap__icon', [edumaIcon(EdumaIcons.search, size: 18)]),
      input<String>(
        type: InputType.text,
        classes: 'onb-search-wrap__input',
        value: query,
        onInput: onQueryChanged,
        attributes: {
          'autocomplete': 'off',
          'placeholder': 'Search or type your own',
        },
      ),
      if (query.isNotEmpty)
        button(
          type: ButtonType.button,
          classes: 'onb-search-wrap__clear',
          attributes: {'aria-label': 'Clear search'},
          onClick: () => onQueryChanged(''),
          [edumaIcon(EdumaIcons.closePlain, size: 16)],
        ),
    ]),
    div(classes: 'onb-chip-grid', [
      for (final f in matches)
        button(
          type: ButtonType.button,
          classes: draft.fieldOfStudy == f ? 'onb-chip onb-chip--selected' : 'onb-chip',
          onClick: () => onSelect(f),
          [.text(f)],
        ),
    ]),
    if (showAdd)
      button(
        type: ButtonType.button,
        classes: 'onb-choice-tile onb-choice-tile--add',
        onClick: () => onSelect(cleaned),
        [
          span(classes: 'onb-choice-tile__icon', [edumaIcon(EdumaIcons.add, size: 18)]),
          div(classes: 'onb-choice-tile__text', [
            strong([.text('Add "$cleaned"')]),
            span([.text('Use this as your field')]),
          ]),
        ],
      ),
  ]);
}

Component _doneStep({
  required LearnerProfileData draft,
  required LearnerSyncOutcome? outcome,
}) {
  final answers = OnboardingLogic.answers(draft);
  final note = switch (outcome) {
    LearnerSyncOutcome.savedOnDevice => "Saved on this device. It syncs when you're back online.",
    LearnerSyncOutcome.deviceOnly => 'Saved on this device.',
    _ => null,
  };

  return div(classes: 'onb-done-step', [
    if (answers.isNotEmpty)
      div(classes: 'onb-done-card', [
        for (final pair in answers)
          div(classes: 'onb-done-row', [
            span(classes: 'onb-done-row__label', [.text(pair.$1.label)]),
            strong(classes: 'onb-done-row__value', [.text(pair.$2)]),
          ]),
      ]),
    if (note != null)
      p(classes: 'onb-done-note', [
        edumaIcon(EdumaIcons.infoCircle, size: 16),
        span([.text(note)]),
      ]),
  ]);
}

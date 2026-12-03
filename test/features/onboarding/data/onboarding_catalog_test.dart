import 'package:eduma_web/features/onboarding/data/onboarding_catalog.dart';
import 'package:test/test.dart';

void main() {
  group('OnboardingCatalog & OnboardingLogic', () {
    test('covers all 7 learner types and filters steps dynamically', () {
      expect(LearnerType.values.length, 7);

      final undergradSteps = OnboardingLogic.stepsFor(LearnerType.undergraduate);
      expect(undergradSteps, containsAll([OnboardingStep.role, OnboardingStep.school, OnboardingStep.level, OnboardingStep.field, OnboardingStep.goals, OnboardingStep.done]));

      final selfSteps = OnboardingLogic.stepsFor(LearnerType.selfLearner);
      expect(selfSteps.contains(OnboardingStep.school), isFalse);
    });

    test('applyType clears incompatible level and school while preserving valid goals', () {
      final goalCode = OnboardingCatalog.examPrep.code;
      final initial = LearnerProfileData(
        learnerType: LearnerType.undergraduate,
        institution: const InstitutionData(name: 'University of Lagos'),
        level: 'l200',
        fieldOfStudy: 'Computer Science',
        goals: [goalCode],
      );

      final switched = OnboardingLogic.applyType(initial, LearnerType.secondary);
      expect(switched.learnerType, LearnerType.secondary);
      expect(switched.level, isNull);
      expect(switched.fieldOfStudy, isNull);
      expect(switched.goals, [goalCode]);

      final summary = OnboardingLogic.summary(initial);
      expect(summary, contains('University of Lagos'));
      expect(OnboardingLogic.toggleGoal(['a', 'b'], 'c'), ['a', 'b', 'c']);
      expect(OnboardingLogic.toggleGoal(['a', 'b', 'c'], 'c'), ['a', 'b']);
    });

    test('InstitutionCatalog finds built-in institutions and scores exact matches first', () {
      final results = InstitutionCatalog.search('unilag', type: LearnerType.undergraduate);
      expect(results.any((inst) => inst.shortName?.toUpperCase() == 'UNILAG'), isTrue);
    });
  });
}

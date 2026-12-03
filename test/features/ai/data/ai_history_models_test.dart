import 'package:eduma_web/features/ai/data/ai_history_models.dart';
import 'package:test/test.dart';

void main() {
  group('AiHistoryModels & StudyGradeLogic', () {
    test('parses canvas vs static source pages and study questions', () {
      final canvasEntry = AiHistoryEntry.tryParse({
        'id': 'hist-1',
        'kind': 'quiz',
        'title': 'Cardiology Quiz',
        'updatedAt': '2026-11-20T12:00:00.000Z',
        'source': {
          'type': 'space_page',
          'spaceId': 'sp-1',
          'spaceTitle': 'Anatomy',
          'pageId': 'pg-1',
          'pageTitle': 'Heart Valves',
          'pageType': 'dynamic_canvas',
        },
        'set': {
          'questions': [
            {
              'id': 'q-1',
              'question': 'Which valve separates left atrium and left ventricle?',
              'options': ['Mitral valve', 'Aortic valve'],
              'correctIndex': 0,
              'explanation': 'Also known as the bicuspid valve.',
            },
          ],
        },
      });

      expect(canvasEntry, isNotNull);
      expect(canvasEntry!.source.isCanvas, isTrue);
      expect(canvasEntry.questions.single.answer, 'Mitral valve');

      final noteEntry = AiHistoryEntry.tryParse({
        'id': 'hist-2',
        'kind': 'written',
        'source': {'type': 'note', 'pageType': 'static_note'},
      });
      expect(noteEntry!.source.isCanvas, isFalse);
    });

    test('gradeLocally evaluates keyPoints and keyword overlap accurately', () {
      final strong = AiStudyGradeLogic.gradeLocally(
        answer: 'Mitochondria generate ATP through oxidative phosphorylation.',
        expected: 'Mitochondria produce ATP via oxidative phosphorylation.',
        keyPoints: const ['ATP production', 'oxidative phosphorylation'],
      );
      expect(strong.isCorrect, isTrue);
      expect(strong.covered.length, 2);

      final blank = AiStudyGradeLogic.gradeLocally(
        answer: '   ',
        expected: 'Mitosis produces two identical daughter cells.',
        keyPoints: const ['identical daughter cells'],
      );
      expect(blank.isCorrect, isFalse);
      expect(blank.score, 0);
    });
  });
}

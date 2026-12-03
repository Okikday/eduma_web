import 'dart:async';
import 'dart:math';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../data/ai_history_api.dart';
import '../../data/ai_history_models.dart';

/// Interactive player for AI study sets: MCQ Quiz, Flip-card Flashcards, and
/// Short-answer (Written) grading via `POST /ai/study/grade`.
class AiStudySetPlayer extends StatefulComponent {
  const AiStudySetPlayer({required this.entry, super.key});

  final AiHistoryEntry entry;

  @override
  State<AiStudySetPlayer> createState() => _AiStudySetPlayerState();
}

class _AiStudySetPlayerState extends State<AiStudySetPlayer> {
  // Quiz state
  Map<int, String> _selectedAnswers = {};

  // Flashcard state
  List<int> _deckOrder = [];
  int _deckPos = 0;
  bool _flipped = false;
  Set<int> _knownIndices = {};
  Set<int> _learningIndices = {};
  bool _deckCompleted = false;

  // Written state
  Map<int, String> _writtenDrafts = {};
  Map<int, AiStudyGradeResult> _writtenResults = {};
  Set<int> _gradingIndices = {};

  @override
  void initState() {
    super.initState();
    _resetAll();
  }

  @override
  void didUpdateComponent(covariant AiStudySetPlayer oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (oldComponent.entry.id != component.entry.id) {
      _resetAll();
    }
  }

  void _resetAll() {
    final len = component.entry.questions.length;
    _selectedAnswers = {};
    _deckOrder = List<int>.generate(len, (idx) => idx);
    _deckPos = 0;
    _flipped = false;
    _knownIndices = {};
    _learningIndices = {};
    _deckCompleted = false;
    _writtenDrafts = {};
    _writtenResults = {};
    _gradingIndices = {};
  }

  void _shuffleDeck() {
    final nextOrder = List<int>.from(_deckOrder)..shuffle(Random());
    setState(() {
      _deckOrder = nextOrder;
      _deckPos = 0;
      _flipped = false;
      _deckCompleted = false;
    });
  }

  void _markFlashcard({required bool known}) {
    if (_deckOrder.isEmpty) return;
    final actualIdx = _deckOrder[_deckPos];
    setState(() {
      if (known) {
        _knownIndices = {..._knownIndices, actualIdx};
        _learningIndices = {..._learningIndices}..remove(actualIdx);
      } else {
        _learningIndices = {..._learningIndices, actualIdx};
        _knownIndices = {..._knownIndices}..remove(actualIdx);
      }
      _flipped = false;
      if (_deckPos + 1 < _deckOrder.length) {
        _deckPos++;
      } else {
        _deckCompleted = true;
      }
    });
  }

  void _reviewMissed() {
    final missed = _learningIndices.isNotEmpty
        ? _learningIndices.toList()
        : [
            for (var idx = 0; idx < component.entry.questions.length; idx++)
              if (!_knownIndices.contains(idx)) idx,
          ];
    if (missed.isEmpty) return;
    setState(() {
      _deckOrder = missed..sort();
      _deckPos = 0;
      _flipped = false;
      _deckCompleted = false;
    });
  }

  Future<void> _gradeWritten(int idx) async {
    if (_gradingIndices.contains(idx)) return;
    final question = component.entry.questions[idx];
    final draft = (_writtenDrafts[idx] ?? '').trim();
    if (draft.isEmpty) return;

    setState(() => _gradingIndices = {..._gradingIndices, idx});
    try {
      final result = await AiHistoryApi.instance.gradeWrittenAnswer(
        question: question.prompt,
        expected: question.answer ?? '',
        answer: draft,
        keyPoints: question.keyPoints,
        setId: component.entry.id,
        questionId: question.id,
        spaceId: component.entry.source.spaceId,
        pageId: component.entry.source.pageId,
      );
      if (!mounted) return;
      setState(() => _writtenResults = {..._writtenResults, idx: result});
    } finally {
      if (mounted) {
        setState(() => _gradingIndices = {..._gradingIndices}..remove(idx));
      }
    }
  }

  @override
  Component build(BuildContext context) {
    final questions = component.entry.questions;
    if (questions.isEmpty) return div([]);

    if (component.entry.kind == .flashcards) {
      return _buildFlashcards(questions);
    }
    if (component.entry.kind == .written ||
        (component.entry.kind != .quiz && questions.every((q) => q.options.isEmpty))) {
      return _buildWritten(questions);
    }
    return _buildQuiz(questions);
  }

  Component _buildQuiz(List<AiStudyQuestion> questions) {
    final answeredCount = _selectedAnswers.length;
    var correctCount = 0;
    for (final entry in _selectedAnswers.entries) {
      final expected = questions[entry.key].answer?.trim();
      if (expected != null && entry.value.trim() == expected) {
        correctCount++;
      }
    }

    return div(classes: 'eduma-study-player', [
      div(classes: 'eduma-study-player__bar', [
        span(classes: 'eduma-study-player__score', [
          .text(
            answeredCount == 0
                ? '${questions.length} questions'
                : '$correctCount / ${questions.length} correct ($answeredCount answered)',
          ),
        ]),
        if (answeredCount > 0)
          button(
            classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
            type: ButtonType.button,
            onClick: () => setState(() => _selectedAnswers = {}),
            [
              edumaIcon(EdumaIcons.refresh, size: 14),
              span([.text('Try again')]),
            ],
          ),
      ]),
      for (var idx = 0; idx < questions.length; idx++) _quizCard(idx, questions[idx]),
    ]);
  }

  Component _quizCard(int idx, AiStudyQuestion item) {
    final chosen = _selectedAnswers[idx];
    final hasChosen = chosen != null;
    final correctAns = item.answer?.trim();

    return div(classes: 'ai-history__study-card', [
      strong([.text('${idx + 1}. ${item.prompt}')]),
      if (item.options.isNotEmpty)
        div(classes: 'eduma-study-quiz__options', [
          for (final opt in item.options)
            () {
              final isPicked = chosen == opt;
              final isCorrectOpt = correctAns != null && opt.trim() == correctAns;
              final cls = !hasChosen
                  ? 'eduma-study-quiz__opt'
                  : isCorrectOpt
                  ? 'eduma-study-quiz__opt is-correct'
                  : isPicked
                  ? 'eduma-study-quiz__opt is-wrong'
                  : 'eduma-study-quiz__opt is-dim';
              return button(
                classes: cls,
                type: ButtonType.button,
                onClick: () => setState(() {
                  _selectedAnswers = {..._selectedAnswers, idx: opt};
                }),
                [
                  span([.text(opt)]),
                  if (hasChosen && isCorrectOpt) edumaIcon(EdumaIcons.tickCircleFilled, size: 16),
                ],
              );
            }(),
        ])
      else if (item.answer case final ans?)
        p(classes: 'ai-history__study-answer', [.text('Answer: $ans')]),
      if (hasChosen && item.explanation != null)
        p(classes: 'ai-history__study-exp', [.text(item.explanation!)]),
    ]);
  }

  Component _buildFlashcards(List<AiStudyQuestion> questions) {
    if (_deckOrder.isEmpty) return div([]);
    if (_deckCompleted) {
      final total = questions.length;
      final knownCount = _knownIndices.length;
      final hasMissed = knownCount < total;
      return div(classes: 'eduma-study-flash__complete', [
        edumaIcon(EdumaIcons.award, size: 32),
        h3([.text('Deck complete')]),
        p([.text('Marked $knownCount of $total cards as known.')]),
        div(classes: 'eduma-study-flash__complete-actions', [
          if (hasMissed)
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
              type: ButtonType.button,
              onClick: _reviewMissed,
              [.text('Review missed (${total - knownCount})')],
            ),
          button(
            classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
            type: ButtonType.button,
            onClick: () => setState(() {
              _deckOrder = List<int>.generate(questions.length, (idx) => idx);
              _deckPos = 0;
              _flipped = false;
              _knownIndices = {};
              _learningIndices = {};
              _deckCompleted = false;
            }),
            [.text('Restart deck')],
          ),
        ]),
      ]);
    }

    final actualIdx = _deckOrder[_deckPos];
    final card = questions[actualIdx];
    final backText = card.answer ?? card.explanation ?? 'No back text recorded';

    return div(classes: 'eduma-study-player', [
      div(classes: 'eduma-study-player__bar', [
        span(classes: 'eduma-study-player__score', [
          .text('Card ${_deckPos + 1} of ${_deckOrder.length} · ${_knownIndices.length} known'),
        ]),
        button(
          classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
          type: ButtonType.button,
          onClick: _shuffleDeck,
          [
            edumaIcon(EdumaIcons.refresh, size: 14),
            span([.text('Shuffle')]),
          ],
        ),
      ]),
      button(
        classes: _flipped ? 'eduma-study-flash__card is-flipped' : 'eduma-study-flash__card',
        type: ButtonType.button,
        onClick: () => setState(() => _flipped = !_flipped),
        [
          span(classes: 'eduma-study-flash__side', [
            .text(_flipped ? 'BACK · TAP TO FLIP' : 'FRONT · TAP TO FLIP'),
          ]),
          div(classes: 'eduma-study-flash__text', [
            .text(_flipped ? backText : card.prompt),
          ]),
          if (_flipped && card.answer != null && card.explanation != null)
            p(classes: 'eduma-study-flash__note', [.text(card.explanation!)]),
        ],
      ),
      div(classes: 'eduma-study-flash__controls', [
        button(
          classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
          type: ButtonType.button,
          disabled: _deckPos == 0,
          onClick: () => setState(() {
            _deckPos--;
            _flipped = false;
          }),
          [.text('Previous')],
        ),
        div(classes: 'eduma-study-flash__grade-btns', [
          button(
            classes: 'eduma-study-flash__btn is-learning',
            type: ButtonType.button,
            onClick: () => _markFlashcard(known: false),
            [.text('Still learning')],
          ),
          button(
            classes: 'eduma-study-flash__btn is-known',
            type: ButtonType.button,
            onClick: () => _markFlashcard(known: true),
            [
              edumaIcon(EdumaIcons.check, size: 15),
              span([.text('Got it')]),
            ],
          ),
        ]),
        button(
          classes: 'eduma-desktop-pill eduma-desktop-pill--outlined',
          type: ButtonType.button,
          onClick: () => setState(() {
            _flipped = false;
            if (_deckPos + 1 < _deckOrder.length) {
              _deckPos++;
            } else {
              _deckCompleted = true;
            }
          }),
          [.text('Next')],
        ),
      ]),
    ]);
  }

  Component _buildWritten(List<AiStudyQuestion> questions) => div(classes: 'eduma-study-player', [
    for (var idx = 0; idx < questions.length; idx++)
      () {
        final item = questions[idx];
        final draft = _writtenDrafts[idx] ?? '';
        final result = _writtenResults[idx];
        final grading = _gradingIndices.contains(idx);
        return div(classes: 'ai-history__study-card eduma-study-written__card', [
          strong([.text('${idx + 1}. ${item.prompt}')]),
          textarea(
            classes: 'eduma-study-written__input',
            disabled: grading,
            attributes: {
              'rows': '3',
              'placeholder': 'Write your answer in your own words…',
            },
            onInput: (val) => setState(() => _writtenDrafts = {..._writtenDrafts, idx: val}),
            [.text(draft)],
          ),
          div(classes: 'eduma-study-written__actions', [
            button(
              classes: 'eduma-desktop-pill eduma-desktop-pill--primary',
              type: ButtonType.button,
              disabled: grading || draft.trim().isEmpty,
              onClick: () => unawaited(_gradeWritten(idx)),
              [
                edumaIcon(EdumaIcons.magicStar, size: 15),
                span([.text(grading ? 'Checking…' : 'Check answer')]),
              ],
            ),
          ]),
          if (result != null)
            div(
              classes: result.isCorrect
                  ? 'eduma-study-written__result is-correct'
                  : 'eduma-study-written__result',
              [
                div(classes: 'eduma-study-written__verdict', [
                  strong([.text(result.isCorrect ? 'Great work' : 'Keep refining')]),
                  span([.text('${result.score}%')]),
                ]),
                p([.text(result.feedback)]),
                if (result.covered.isNotEmpty)
                  p(classes: 'eduma-study-written__points is-covered', [
                    .text('Covered: ${result.covered.join(' · ')}'),
                  ]),
                if (result.missing.isNotEmpty)
                  p(classes: 'eduma-study-written__points is-missing', [
                    .text('Missing: ${result.missing.join(' · ')}'),
                  ]),
                if (result.modelAnswer.isNotEmpty)
                  p(classes: 'ai-history__study-answer', [
                    .text('Model answer: ${result.modelAnswer}'),
                  ]),
              ],
            ),
        ]);
      }(),
  ]);
}

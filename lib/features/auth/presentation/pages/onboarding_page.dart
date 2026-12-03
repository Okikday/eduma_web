import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../logic/sign_up_store.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.titleLead,
    required this.accent,
    required this.titleTail,
    required this.line,
    required this.toneClass,
    required this.scene,
  });

  final String titleLead;
  final String accent;
  final String titleTail;
  final String line;
  final String toneClass;
  final String scene;
}

/// First-run 3-slide welcome story matching `OnboardingView` in `../eduma`.
class OnboardingPage extends StatefulComponent {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _slides = [
    _OnboardingSlide(
      titleLead: 'All your study,\n',
      accent: 'one calm space',
      titleTail: '',
      line: 'Notes, files and courses, side by side.',
      toneClass: 'onboarding-stage--bubble',
      scene: 'space',
    ),
    _OnboardingSlide(
      titleLead: 'Learn ',
      accent: 'together',
      titleTail: ',\nnot alone',
      line: 'Share your space with classmates.',
      toneClass: 'onboarding-stage--mint',
      scene: 'together',
    ),
    _OnboardingSlide(
      titleLead: 'Help that knows\n',
      accent: 'your notes',
      titleTail: '',
      line: 'Ask anything, get flashcards back.',
      toneClass: 'onboarding-stage--lilac',
      scene: 'assistant',
    ),
  ];

  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  void _next() {
    if (!_isLast) {
      setState(() => _index++);
      return;
    }
    _complete('/sign-in');
  }

  void _prev() {
    if (_index > 0) setState(() => _index--);
  }

  void _complete(String target) {
    SignUpStore.markOnboardingSeen();
    edumaNavigate(context, target, replace: true);
  }

  @override
  Component build(BuildContext context) {
    final slide = _slides[_index];

    return main_(
      classes: 'onboarding-page',
      attributes: {'tabindex': '0'},
      events: {
        'keydown': (event) {
          final dynamic e = event;
          final key = e.key?.toString() ?? '';
          if (key == 'ArrowRight') {
            _next();
          } else if (key == 'ArrowLeft') {
            _prev();
          }
        },
      },
      [
        div(classes: 'onboarding-shell', [
          section(classes: 'onboarding-stage ${slide.toneClass}', [
            header(classes: 'onboarding-topbar', [
              div(classes: 'onboarding-brand', [
                img(src: 'assets/logo/logo.png', alt: ''),
                span([.text('Eduma')]),
              ]),
              if (!_isLast)
                button(
                  type: ButtonType.button,
                  classes: 'onboarding-skip',
                  onClick: () => _complete('/sign-in'),
                  [.text('Skip')],
                ),
            ]),
            div(classes: 'onboarding-scene', [_buildScene(slide.scene)]),
            if (_index > 0)
              button(
                type: ButtonType.button,
                classes: 'onboarding-arrow onboarding-arrow--prev',
                attributes: {'aria-label': 'Previous slide'},
                onClick: _prev,
                [edumaIcon(EdumaIcons.arrowLeft, size: 18)],
              ),
            if (!_isLast)
              button(
                type: ButtonType.button,
                classes: 'onboarding-arrow onboarding-arrow--next',
                attributes: {'aria-label': 'Next slide'},
                onClick: _next,
                [edumaIcon(EdumaIcons.chevronRight, size: 18)],
              ),
          ]),
          div(classes: 'onboarding-body', [
            div(classes: 'onboarding-dots', [
              for (var i = 0; i < _slides.length; i++)
                button(
                  type: ButtonType.button,
                  classes: i == _index ? 'onboarding-dot onboarding-dot--active' : 'onboarding-dot',
                  attributes: {'aria-label': 'Slide ${i + 1}'},
                  onClick: () => setState(() => _index = i),
                  [],
                ),
            ]),
            h1(classes: 'onboarding-title', [
              .text(slide.titleLead),
              span(classes: 'onboarding-title__accent', [.text(slide.accent)]),
              if (slide.titleTail.isNotEmpty) .text(slide.titleTail),
            ]),
            p(classes: 'onboarding-line', [.text(slide.line)]),
            div(classes: 'onboarding-actions', [
              button(
                type: ButtonType.button,
                classes: 'auth-submit onboarding-cta',
                onClick: _next,
                [.text(_isLast ? 'Sign in' : 'Continue')],
              ),
              p(classes: 'auth-switch onboarding-signup-row', [
                .text('New to Eduma? '),
                button(
                  type: ButtonType.button,
                  classes: 'onboarding-inline-link',
                  onClick: () => _complete('/signup'),
                  [.text('Create an account')],
                ),
              ]),
            ]),
          ]),
        ]),
      ],
    );
  }

  Component _buildScene(String scene) => switch (scene) {
    'space' => div(classes: 'onboarding-cards onboarding-cards--space', [
      div(classes: 'onboarding-toon-card onboarding-toon-card--back', [
        span(classes: 'onboarding-toon-chip', [edumaIcon(EdumaIcons.note2, size: 16), .text('BIO 201')]),
        div(classes: 'onboarding-toon-lines', [span([]), span([])]),
      ]),
      div(classes: 'onboarding-toon-card onboarding-toon-card--front', [
        div(classes: 'onboarding-toon-badge', [edumaIcon(EdumaIcons.book1, size: 22)]),
        strong([.text('Cell Biology Space')]),
        span([.text('4 notes · 2 PDFs · Canvas')]),
      ]),
    ]),
    'together' => div(classes: 'onboarding-cards onboarding-cards--together', [
      div(classes: 'onboarding-toon-card onboarding-toon-card--front', [
        div(classes: 'onboarding-toon-avatars', [
          span([.text('A')]),
          span([.text('T')]),
          span([.text('K')]),
        ]),
        strong([.text('CSC 301 Study Group')]),
        span([.text('Live edits · Shared deadline')]),
      ]),
    ]),
    _ => div(classes: 'onboarding-cards onboarding-cards--assistant', [
      div(classes: 'onboarding-toon-card onboarding-toon-card--back', [
        span(classes: 'onboarding-toon-chip', [edumaIcon(EdumaIcons.flash, size: 16), .text('Quiz ready')]),
        strong([.text('Which enzyme unwinds DNA?')]),
      ]),
      div(classes: 'onboarding-toon-card onboarding-toon-card--front', [
        div(classes: 'onboarding-toon-badge', [edumaIcon(EdumaIcons.flash, size: 22)]),
        strong([.text('Ask Eduma AI')]),
        span([.text('Turns your notes into flashcards')]),
      ]),
    ]),
  };
}

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_link.dart';
import '../../logic/sign_up_store.dart';
import '../widgets/auth_frame.dart';
import '../widgets/onboarding_scenes.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.title,
    required this.accent,
    required this.line,
    required this.tone,
  });

  final String title;
  final String accent;
  final String line;
  final String tone;
}

class OnboardingPage extends StatefulComponent {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      title: 'All your study,\none calm space',
      accent: 'one calm space',
      line: 'Notes, files and courses, side by side.',
      tone: 'bubble',
    ),
    _OnboardingSlide(
      title: 'Learn together,\nnot alone',
      accent: 'together',
      line: 'Share your space with classmates.',
      tone: 'mint',
    ),
    _OnboardingSlide(
      title: 'Help that knows\nyour notes',
      accent: 'your notes',
      line: 'Ask anything, get flashcards back.',
      tone: 'lilac',
    ),
  ];

  int _index = 0;

  void _goTo(int next) {
    final clamped = next.clamp(0, _slides.length - 1);
    if (clamped == _index) return;
    setState(() => _index = clamped);
  }

  void _next() {
    if (_index < _slides.length - 1) {
      setState(() => _index += 1);
    } else {
      _complete('/sign-in');
    }
  }

  void _complete(String target) {
    SignUpStore.markOnboardingSeen();
    edumaNavigate(context, target, replace: true);
  }

  @override
  Component build(BuildContext context) {
    final slide = _slides[_index];
    final isLast = _index == _slides.length - 1;
    final at = slide.title.indexOf(slide.accent);
    final before = at < 0 ? slide.title : slide.title.substring(0, at);
    final after = at < 0 ? '' : slide.title.substring(at + slide.accent.length);

    return authDesktopFrame(
      main_(
        classes: 'onboarding-page onb-tone--${slide.tone}',
        attributes: {'tabindex': '0'},
        events: {
          'keydown': (event) {
            final key = (event as dynamic).key as String?;
            if (key == 'ArrowRight') {
              _next();
            } else if (key == 'ArrowLeft') {
              _goTo(_index - 1);
            }
          },
        },
        [
          div(
            classes: 'onboarding-stage',
            attributes: {'aria-hidden': 'true'},
            [
              div(classes: 'onboarding-stage__halftone', []),
              logoFacetsSvg(classes: 'onboarding-stage__facets'),
            ],
          ),
          div(classes: 'onboarding-slide-layer', [
            div(classes: 'onboarding-hero-wrap', [
              onboardingSceneWidget(_index),
            ]),
            div(classes: 'onboarding-copy', [
              h1(classes: 'onboarding-title', [
                .text(before),
                if (at >= 0)
                  span(classes: 'onboarding-title__accent', [.text(slide.accent)]),
                .text(after),
              ]),
              p(classes: 'onboarding-line', [.text(slide.line)]),
            ]),
          ]),
          header(classes: 'onboarding-topbar', [
            div(classes: 'onboarding-brand', [
              edumaLogoMarkSvg(size: 22, classes: 'onboarding-brand__logo'),
              span(classes: 'onboarding-brand__name', [.text('Eduma')]),
            ]),
            button(
              classes: isLast ? 'onboarding-skip onboarding-skip--hidden' : 'onboarding-skip',
              type: ButtonType.button,
              disabled: isLast,
              onClick: () => _complete('/sign-in'),
              [.text('Skip')],
            ),
          ]),
          div(
            classes: 'onboarding-dots',
            attributes: {
              'role': 'tablist',
              'aria-label': 'Onboarding slides',
            },
            [
              for (var i = 0; i < _slides.length; i++)
                button(
                  classes: i == _index ? 'onboarding-dot onboarding-dot--active' : 'onboarding-dot',
                  type: ButtonType.button,
                  onClick: () => _goTo(i),
                  attributes: {
                    'role': 'tab',
                    'aria-selected': i == _index ? 'true' : 'false',
                    'aria-label': 'Slide ${i + 1} of ${_slides.length}',
                  },
                  [],
                ),
            ],
          ),
          div(classes: 'onboarding-bottom', [
            button(
              classes: 'auth-submit onboarding-cta',
              type: ButtonType.button,
              onClick: _next,
              [.text(isLast ? 'Sign in' : 'Continue')],
            ),
            div(classes: 'onboarding-create-row', [
              span(classes: 'onboarding-create-muted', [.text('New to Eduma?')]),
              button(
                classes: 'onboarding-inline-link',
                type: ButtonType.button,
                onClick: () => _complete('/sign-up'),
                [.text('Create an account')],
              ),
            ]),
          ]),
        ],
      ),
    );
  }
}

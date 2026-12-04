import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

import '../../../../core/presentation/eduma_icons.dart';

const String _facet1Path =
    'M0 605 L0 160 Q0 135 25 128 L450 2 Q468 -3 468 15 L468 445 Q468 465 450 470 Z';
const String _facet2StrokePath =
    'M468 137 L625 137 Q640 137 640 152 L640 590 Q640 605 625 605 L0 605';
const String _facet2FillPath =
    'M468 137 L625 137 Q640 137 640 152 L640 590 Q640 605 625 605 L0 605 L450 470 Q468 465 468 445 Z';
const String _facet3Path =
    'M0 605 L468 605 L468 820 Q468 835 454 828 Z';

Component edumaLogoMarkSvg({
  required double size,
  String classes = '',
}) {
  final width = (size * 648 / 843).toStringAsFixed(2);
  final height = size.toStringAsFixed(2);
  return Component.element(
    tag: 'svg',
    classes: classes.isEmpty ? 'onb-logo-mark' : 'onb-logo-mark $classes',
    attributes: {
      'viewBox': '0 0 648 843',
      'width': width,
      'height': height,
      'aria-hidden': 'true',
    },
    children: [
      Component.element(
        tag: 'g',
        attributes: {'transform': 'translate(4, 4)'},
        children: [
          Component.element(
            tag: 'path',
            attributes: {
              'd': _facet1Path,
              'fill': 'currentColor',
              'fill-opacity': '0.52',
            },
          ),
          Component.element(
            tag: 'path',
            attributes: {
              'd': _facet2FillPath,
              'fill': 'currentColor',
              'fill-opacity': '1',
            },
          ),
          Component.element(
            tag: 'path',
            attributes: {
              'd': _facet3Path,
              'fill': 'currentColor',
              'fill-opacity': '0.74',
            },
          ),
        ],
      ),
    ],
  );
}

Component logoFacetsSvg({
  bool dashed = true,
  double strokeWidth = 2,
  String classes = '',
}) => Component.element(
  tag: 'svg',
  classes: classes,
  attributes: {
    'viewBox': '0 0 648 843',
    'fill': 'none',
    'aria-hidden': 'true',
  },
  children: [
    Component.element(
      tag: 'g',
      attributes: {
        'transform': 'translate(4, 4)',
        'fill': 'none',
        'stroke': 'currentColor',
        'stroke-width': strokeWidth.toString(),
        'stroke-linejoin': 'round',
        if (dashed) 'stroke-dasharray': '12 16',
      },
      children: [
        Component.element(tag: 'path', attributes: {'d': _facet1Path}),
        Component.element(tag: 'path', attributes: {'d': _facet2StrokePath}),
        Component.element(tag: 'path', attributes: {'d': _facet3Path}),
      ],
    ),
  ],
);

Component sceneDoodleSvg(
  String kind, {
  required String classes,
}) {
  final children = switch (kind) {
    'spark' => [
      Component.element(
        tag: 'path',
        attributes: {
          'd': 'M16 2 C17 10 20 13 28 16 C20 17 17 20 16 28 C15 20 12 17 4 16 C12 13 15 10 16 2 Z',
          'fill': 'currentColor',
        },
      ),
    ],
    'squiggle' => [
      Component.element(
        tag: 'path',
        attributes: {
          'd': 'M2 18 C6 8 10 8 12 18 C14 28 18 28 21 18 C24 8 27 8 30 18',
          'fill': 'none',
          'stroke': 'currentColor',
          'stroke-width': '3',
          'stroke-linecap': 'round',
          'stroke-linejoin': 'round',
        },
      ),
    ],
    'ring' => [
      Component.element(
        tag: 'circle',
        attributes: {
          'cx': '16',
          'cy': '16',
          'r': '10',
          'fill': 'none',
          'stroke': 'currentColor',
          'stroke-width': '3',
        },
      ),
    ],
    _ => [
      Component.element(
        tag: 'circle',
        attributes: {'cx': '6', 'cy': '16', 'r': '3', 'fill': 'currentColor'},
      ),
      Component.element(
        tag: 'circle',
        attributes: {'cx': '16', 'cy': '16', 'r': '3', 'fill': 'currentColor'},
      ),
      Component.element(
        tag: 'circle',
        attributes: {'cx': '26', 'cy': '16', 'r': '3', 'fill': 'currentColor'},
      ),
    ],
  };

  return Component.element(
    tag: 'svg',
    classes: 'onb-doodle $classes',
    attributes: {
      'viewBox': '0 0 32 32',
      'aria-hidden': 'true',
    },
    children: children,
  );
}

Component onboardingSceneWidget(int index) {
  final scene = switch (index) {
    0 => _spaceScene(),
    1 => _togetherScene(),
    _ => _assistantScene(),
  };
  return div(
    classes: 'onb-scene-box',
    attributes: {'aria-hidden': 'true'},
    [scene],
  );
}

Component _toonCard({
  required String tone,
  required String classes,
  required List<Component> children,
  bool small = false,
}) => div(
  classes: 'onb-toon-card onb-tone--$tone${small ? ' onb-toon-card--small' : ''} $classes',
  children,
);

Component _sceneFaces(int count, {double size = 24}) {
  const people = [
    ('K', 'k'),
    ('T', 't'),
    ('A', 'a'),
    ('M', 'm'),
  ];
  return div(
    classes: 'onb-faces ${size > 24 ? 'onb-faces--lg' : ''}',
    [
      for (var i = 0; i < count; i++)
        span(
          classes: 'onb-avatar onb-avatar--${people[i].$2}',
          [.text(people[i].$1)],
        ),
    ],
  );
}

Component _iconChip(
  Object icon, {
  required String tone,
  int size = 24,
}) => span(
  classes: 'onb-icon-chip onb-tone--$tone onb-icon-chip--$size',
  [edumaIcon(icon, size: (size * 0.54).round())],
);

Component _spaceScene() => div(classes: 'onb-scene-inner', [
  _toonCard(
    tone: 'paper',
    classes: 'onb-space-card',
    children: [
      div(classes: 'onb-space-card__header', [
        div(classes: 'onb-space-card__logo onb-tone--lilac', [
          edumaLogoMarkSvg(size: 18),
        ]),
        div(classes: 'onb-space-card__meta', [
          strong([.text('Biology 101')]),
          span([.text('Space · 24 members')]),
        ]),
        _sceneFaces(3),
      ]),
      div(classes: 'onb-space-card__rows', [
        _spaceRow(EdumaIcons.note2, 'butter', 'Lecture 4 · Photosynthesis'),
        _spaceRow(EdumaIcons.documentText, 'mint', 'Cell diagram'),
        _spaceRow(EdumaIcons.calendarCopy, 'peach', 'Lab review · Thu 4 PM'),
      ]),
    ],
  ),
  _toonCard(
    tone: 'mint',
    classes: 'onb-book-card',
    children: [
      div(classes: 'onb-book-card__cover', [
        span(classes: 'onb-book-card__spine', []),
        logoFacetsSvg(dashed: false, strokeWidth: 20, classes: 'onb-book-card__facets'),
      ]),
      div(classes: 'onb-book-card__meta', [
        strong([.text('Campbell Biology')]),
        span(classes: 'onb-book-card__chapter', [.text('Chapter 10')]),
        div(classes: 'onb-book-card__bar', [
          span(classes: 'onb-book-card__bar-fill', []),
        ]),
        span(classes: 'onb-book-card__progress', [.text('62% read')]),
      ]),
    ],
  ),
  sceneDoodleSvg('spark', classes: 'onb-doodle--space-spark'),
  sceneDoodleSvg('squiggle', classes: 'onb-doodle--space-squiggle'),
]);

Component _spaceRow(Object icon, String tone, String label) => div(
  classes: 'onb-space-row',
  [
    _iconChip(icon, tone: tone, size: 24),
    span(classes: 'onb-space-row__label', [.text(label)]),
  ],
);

Component _togetherScene() => div(classes: 'onb-scene-inner', [
  _toonCard(
    tone: 'paper',
    classes: 'onb-note-card',
    children: [
      div(classes: 'onb-note-card__header', [
        _iconChip(EdumaIcons.note2, tone: 'butter', size: 32),
        div(classes: 'onb-note-card__meta', [
          strong([.text('Lecture 4 notes')]),
          span([.text('Edited by Tolu · just now')]),
        ]),
      ]),
      div(classes: 'onb-note-card__lines', [
        div(classes: 'onb-line onb-line--full', []),
        div(classes: 'onb-line-split', [
          span(classes: 'onb-line onb-line--flex3', []),
          span(classes: 'onb-line onb-line--flex4 onb-line--highlight', []),
        ]),
        div(classes: 'onb-line onb-line--62', []),
      ]),
      div(classes: 'onb-note-card__footer', [
        _sceneFaces(4, size: 26),
        div(classes: 'onb-presence-pill onb-tone--mint', [
          span(classes: 'onb-presence-pill__dot', []),
          span([.text('3 here now')]),
        ]),
      ]),
    ],
  ),
  div(classes: 'onb-cursor-chip', [
    Component.element(
      tag: 'svg',
      classes: 'onb-cursor-chip__pointer',
      attributes: {'viewBox': '0 0 24 24', 'width': '16', 'height': '16'},
      children: [
        Component.element(
          tag: 'path',
          attributes: {
            'd': 'M4 2 L19 11 L12 13 L9 20 Z',
            'fill': '#4F74FF',
            'stroke': '#FFFFFF',
            'stroke-width': '1.8',
            'stroke-linejoin': 'round',
          },
        ),
      ],
    ),
    span(classes: 'onb-cursor-chip__label', [.text('Tolu')]),
  ]),
  _toonCard(
    tone: 'rose',
    classes: 'onb-mention-card',
    children: [
      span(classes: 'onb-avatar onb-avatar--m onb-avatar--28', [.text('M')]),
      p(classes: 'onb-mention-card__copy', [
        span(classes: 'onb-mention-card__at', [.text('@Kemi ')]),
        .text('can you add the stomata slide before Thursday?'),
      ]),
    ],
  ),
  sceneDoodleSvg('ring', classes: 'onb-doodle--together-ring'),
  sceneDoodleSvg('dots', classes: 'onb-doodle--together-dots'),
]);

Component _assistantScene() => div(classes: 'onb-scene-inner', [
  _toonCard(
    tone: 'paper',
    classes: 'onb-assistant-card',
    children: [
      div(classes: 'onb-assistant-card__header', [
        _iconChip(EdumaIcons.magicStar, tone: 'lilac', size: 28),
        strong([.text('Assistant')]),
      ]),
      div(classes: 'onb-assistant-card__user-bubble', [
        .text('Make flashcards from Lecture 4'),
      ]),
      div(classes: 'onb-assistant-card__reply onb-tone--lilac', [
        p([.text('Done. 12 cards from your notes.')]),
        div(classes: 'onb-assistant-card__sources', [
          span(classes: 'onb-source-chip', [
            edumaIcon(EdumaIcons.documentText, size: 11),
            span([.text('Lecture 4.pdf')]),
          ]),
          span(classes: 'onb-source-chip', [
            edumaIcon(EdumaIcons.note2, size: 11),
            span([.text('Lab notes')]),
          ]),
        ]),
      ]),
    ],
  ),
  _toonCard(
    tone: 'butter',
    small: true,
    classes: 'onb-flip-card',
    children: [
      span(classes: 'onb-flip-card__kicker', [.text('CARD 3 OF 12')]),
      strong(classes: 'onb-flip-card__text', [
        .text('What does chlorophyll absorb?'),
      ]),
    ],
  ),
  sceneDoodleSvg('spark', classes: 'onb-doodle--assistant-spark'),
  sceneDoodleSvg('dots', classes: 'onb-doodle--assistant-dots'),
]);

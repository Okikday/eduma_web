import 'dart:async';
import 'dart:js_interop';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_link.dart';
import '../../../../core/presentation/flutter_embedded_page.dart';
import '../../../../core/presentation/theme_controller.dart';
import '../../../auth/data/auth_api.dart';
import '../../../streak/data/streak_api.dart';
import 'main_home_helpers.dart';
import 'web_dialog_helper.dart';

/// Top-level tabs represented across desktop [MainNavRail] and mobile
/// [MainBottomNavBar].
enum MainNavTab { home, calendar, library, notifications, profile, none }

/// Desktop navigation and current-tab shortcuts shared by signed-in pages.
Component mainHomeDesktopRail(
  EdumaSession session, {
  MainNavTab activeTab = .home,
  int unreadNotifications = 0,
  int? streakDays,
  List<Component> sidebarContent = const [],
}) => MainHomeDesktopRail(
  session: session,
  activeTab: activeTab,
  unreadNotifications: unreadNotifications,
  streakDays: streakDays,
  sidebarContent: sidebarContent,
);

class MainHomeDesktopRail extends StatefulComponent {
  const MainHomeDesktopRail({
    required this.session,
    required this.activeTab,
    required this.unreadNotifications,
    this.streakDays,
    required this.sidebarContent,
    super.key,
  });

  final EdumaSession session;
  final MainNavTab activeTab;
  final int unreadNotifications;
  final int? streakDays;
  final List<Component> sidebarContent;

  @override
  State<MainHomeDesktopRail> createState() => _MainHomeDesktopRailState();
}

class _MainHomeDesktopRailState extends State<MainHomeDesktopRail> {
  static const _minWidth = 210;
  static const _maxWidth = 440;

  static const _widthKey = 'eduma.rail.width';

  bool _collapsed = AppPrefsSync.instance.desktopSidebarCollapsed;
  bool _moreMenuOpen = false;
  bool _streakDismissed = false;
  int _width = _readWidth();
  int? _activePointerId;
  double _pointerStartX = 0;
  int _widthAtPointerStart = 248;
  final _resizeHandleKey = GlobalNodeKey<web.HTMLDivElement>();
  JSFunction? _keyListener;

  @override
  void initState() {
    super.initState();
    _keyListener = ((web.KeyboardEvent event) {
      if ((event.metaKey || event.ctrlKey) && !event.altKey && event.key.toLowerCase() == 'b') {
        event.preventDefault();
        _setCollapsed(!_collapsed);
      }
    }).toJS;
    web.window.addEventListener('keydown', _keyListener);
    if (EdumaMemoryCache.instance.streakSummary == null) {
      unawaited(_ensureStreakLoaded());
    }
  }

  Future<void> _ensureStreakLoaded() async {
    try {
      final summary = await StreakApi.instance.loadMyStreak();
      EdumaMemoryCache.instance.streakSummary = summary;
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_keyListener != null) {
      web.window.removeEventListener('keydown', _keyListener);
    }
    super.dispose();
  }

  static int _readWidth() {
    try {
      final saved = int.tryParse(web.window.localStorage.getItem(_widthKey) ?? '');
      if (saved != null) return saved.clamp(_minWidth, _maxWidth);
    } catch (_) {}
    return 248;
  }

  void _saveWidth() {
    try {
      web.window.localStorage.setItem(_widthKey, '$_width');
    } catch (_) {}
  }

  void _setCollapsed(bool collapsed) {
    setState(() {
      _collapsed = collapsed;
      _moreMenuOpen = false;
    });
    AppPrefsSync.instance.setBool(AppPrefsSync.desktopSidebarCollapsedKey, collapsed);
    try {
      web.window.localStorage.setItem('eduma.rail.collapsed', '$collapsed');
    } catch (_) {}
  }

  void _startResize(web.PointerEvent event) {
    if (_collapsed || event.button != 0) return;
    event.preventDefault();
    event.stopPropagation();
    final handle = _resizeHandleKey.currentNode;
    if (handle == null) return;
    _activePointerId = event.pointerId;
    _pointerStartX = pointerClientX(event);
    _widthAtPointerStart = _width;
    handle.setPointerCapture(event.pointerId);
    setState(() {});
  }

  void _resizeFromPointer(web.PointerEvent event) {
    if (_activePointerId != event.pointerId) return;
    event.preventDefault();
    final delta = (pointerClientX(event) - _pointerStartX).round();
    final nextWidth = (_widthAtPointerStart + delta).clamp(_minWidth, _maxWidth);
    if (nextWidth != _width) {
      setState(() => _width = nextWidth);
    }
  }

  void _stopResize(web.PointerEvent event) {
    if (_activePointerId == event.pointerId) {
      _activePointerId = null;
      setState(() {});
      _saveWidth();
    }
  }

  void _resizeFromKeyboard(web.KeyboardEvent event) {
    final nextWidth = switch (event.key) {
      'ArrowLeft' => _width - 10,
      'ArrowRight' => _width + 10,
      'Home' => _minWidth,
      'End' => _maxWidth,
      _ => null,
    };
    if (nextWidth == null) return;
    event.preventDefault();
    final clampedWidth = nextWidth.clamp(_minWidth, _maxWidth);
    if (clampedWidth != _width) {
      setState(() => _width = clampedWidth);
      _saveWidth();
    }
  }

  bool _hasNearCalendarEvent() {
    final now = DateTime.now();
    final windowStart = now.subtract(const Duration(hours: 1));
    final windowEnd = now.add(const Duration(hours: 24));
    for (final list in EdumaMemoryCache.instance.calendarMonths.values) {
      for (final ev in list) {
        if (ev.startTime.isAfter(windowStart) && ev.startTime.isBefore(windowEnd)) {
          return true;
        }
      }
    }
    return false;
  }

  @override
  Component build(BuildContext context) {
    final activeTab = component.activeTab;
    final unreadNotifications = component.unreadNotifications;
    final streakSummary = EdumaMemoryCache.instance.streakSummary;
    final streak = component.streakDays ?? streakSummary?.current ?? 0;
    final streakDone =
        streakSummary?.todayDone ??
        (streakSummary != null &&
            streakSummary.goalMinutes > 0 &&
            streakSummary.todayMinutes >= streakSummary.goalMinutes);
    final nearEvent = _hasNearCalendarEvent();
    final user = component.session.user;
    final isVerified = user['isVerified'] == true;
    final avatarUrl = mainHomeSafeImageUrl(user['profilePic'] ?? user['avatarUrl']);
    final themeMode = EdumaThemeController.currentModeLabel();

    final railClasses = [
      'main-home__rail',
      if (_collapsed) 'is-collapsed',
      if (_activePointerId != null) 'is-resizing',
    ].join(' ');
    return nav(
      classes: railClasses,
      styles: _collapsed
          ? null
          : Styles(
              raw: {
                'width': '${_width}px',
                'flex-basis': '${_width}px',
              },
            ),
      attributes: {'aria-label': 'Main navigation'},
      [
        div(id: 'main-home-rail-inner', classes: 'main-home__rail-inner', [
          div(classes: 'main-home__rail-head', [
            edumaLink(
              to: '/main',
              classes: 'main-home__rail-brand',
              attributes: {'aria-label': 'Eduma home'},
              children: [
                img(src: 'assets/logo/logo.png', alt: ''),
                span(classes: 'main-home__rail-wordmark', [.text('Eduma')]),
              ],
            ),
            div(classes: 'main-home__rail-head-actions', [
              edumaLink(
                to: '/recentSpacesSeeAll',
                classes: 'main-home__rail-head-btn',
                attributes: {'aria-label': 'Search spaces', 'title': 'Search'},
                children: [edumaIcon(EdumaIcons.searchStroke, size: 16)],
              ),
              button(
                type: ButtonType.button,
                classes: 'main-home__rail-collapse-btn',
                attributes: {
                  'aria-label': _collapsed ? 'Expand sidebar (⌘B)' : 'Collapse sidebar (⌘B)',
                  'title': _collapsed ? 'Expand sidebar (⌘B)' : 'Collapse sidebar (⌘B)',
                },
                onClick: () => _setCollapsed(!_collapsed),
                [edumaIcon(_collapsed ? EdumaIcons.panelLeftOpen : EdumaIcons.panelLeftClose, size: 17)],
              ),
            ]),
          ]),
          div(classes: 'main-home__rail-items', [
            _railItem(
              label: 'Home',
              to: '/main',
              icon: activeTab == .home ? EdumaIcons.navRailHomeActive : EdumaIcons.navRailHome,
              active: activeTab == .home,
            ),
            _railItem(
              label: 'Calendar',
              to: '/calendarTab',
              icon: activeTab == .calendar ? EdumaIcons.navRailCalendarActive : EdumaIcons.navRailCalendar,
              active: activeTab == .calendar,
              showDot: nearEvent,
            ),
            _railItem(
              label: 'Library',
              to: '/libraryTab',
              icon: activeTab == .library ? EdumaIcons.navRailLibraryActive : EdumaIcons.navRailLibrary,
              active: activeTab == .library,
            ),
          ]),
          if (component.sidebarContent.isNotEmpty)
            div(
              classes: 'main-home__rail-context',
              component.sidebarContent,
            ),
          if (component.sidebarContent.isEmpty) span(classes: 'main-home__rail-spacer', []),
          div(classes: 'main-home__rail-footer-col', [
            if (!_streakDismissed)
              div(classes: 'main-home__rail-streak-wrap', [
                edumaLink(
                  to: '/streak',
                  classes: 'main-home__rail-streak',
                  attributes: {'aria-label': 'Study streak', 'title': 'Study streak'},
                  children: [
                    edumaIcon(streak > 0 ? EdumaIcons.streakSolid : EdumaIcons.streak, size: 16),
                    span(classes: 'main-home__rail-streak-label', [
                      .text(streak > 0 ? '$streak-day streak' : 'Start a streak'),
                    ]),
                    if (streakDone)
                      span(classes: 'main-home__rail-streak-done', [
                        edumaIcon(EdumaIcons.check, size: 12),
                        span([.text('Done')]),
                      ]),
                  ],
                ),
                button(
                  type: ButtonType.button,
                  classes: 'main-home__rail-streak-close',
                  attributes: {'aria-label': 'Dismiss streak pill', 'title': 'Dismiss'},
                  onClick: () => setState(() => _streakDismissed = true),
                  [edumaIcon(EdumaIcons.closePlain, size: 12)],
                ),
              ]),
            div(classes: 'main-home__rail-ai-bar', [
              edumaLink(
                to: '/assistantHistory',
                classes: 'main-home__rail-footer-row',
                attributes: {'title': 'AI chats'},
                children: [
                  edumaIcon(EdumaIcons.sparkles, size: 18),
                  span(classes: 'main-home__rail-label', [.text('AI chats')]),
                ],
              ),
              button(
                type: ButtonType.button,
                classes: 'main-home__rail-ai-new',
                attributes: {'aria-label': 'Start a new AI chat', 'title': 'New AI chat'},
                onClick: () => openAiChatOverlay(context),
                [edumaIcon(EdumaIcons.sparkles, size: 16)],
              ),
            ]),
            div(classes: 'main-home__rail-tools', [
              edumaLink(
                to: '/notifications',
                classes: activeTab == .notifications
                    ? 'main-home__rail-footer-row main-home__rail-tool-btn is-active'
                    : 'main-home__rail-footer-row main-home__rail-tool-btn',
                attributes: {
                  'aria-label': unreadNotifications > 0 ? 'Notifications ($unreadNotifications unread)' : 'Notifications',
                  'title': 'Notifications',
                },
                children: [
                  span(classes: 'main-home__rail-tool-icon eduma-nav-badge-anchor', [
                    edumaIcon(EdumaIcons.navRailNotifications, size: 18),
                    if (unreadNotifications > 0)
                      span(classes: 'eduma-nav-badge main-home__rail-tool-badge', [
                        .text(unreadNotifications > 99 ? '99+' : '$unreadNotifications'),
                      ]),
                  ]),
                  span(classes: 'main-home__rail-label main-home__rail-tool-label', [.text('Notifications')]),
                ],
              ),
              div(classes: 'main-home__rail-more-wrap', [
                button(
                  type: ButtonType.button,
                  classes: 'main-home__rail-footer-row main-home__rail-tool-btn',
                  attributes: {'aria-label': 'More destinations', 'aria-expanded': '$_moreMenuOpen'},
                  onClick: () => setState(() => _moreMenuOpen = !_moreMenuOpen),
                  [
                    span(classes: 'main-home__rail-tool-icon', [
                      edumaIcon(EdumaIcons.moreHorizontal, size: 18),
                    ]),
                    span(classes: 'main-home__rail-label main-home__rail-tool-label', [.text('More')]),
                  ],
                ),
                if (_moreMenuOpen)
                  div(classes: 'main-home__rail-more-menu', [
                    _moreMenuLink('/activity', EdumaIcons.ranking, 'Activity & stats'),
                    _moreMenuLink('/premium', EdumaIcons.crown, 'Eduma Premium'),
                    _moreMenuLink('/whatsapp', EdumaIcons.whatsapp, 'WhatsApp bot'),
                    _moreMenuLink('/labs', EdumaIcons.lampCharge, 'Labs'),
                    button(
                      type: ButtonType.button,
                      classes: 'main-home__rail-footer-row',
                      onClick: () {
                        final next = EdumaThemeController.cycleMode(themeMode);
                        EdumaThemeController.applyMode(next);
                        AppPrefsSync.instance.pushRemote();
                        setState(() => _moreMenuOpen = false);
                      },
                      [
                        edumaIcon(EdumaThemeController.isEffectiveDark() ? EdumaIcons.moon : EdumaIcons.sun, size: 17),
                        span([.text('Theme: $themeMode')]),
                      ],
                    ),
                  ]),
              ]),
            ]),
            edumaLink(
              to: '/profile',
              classes: activeTab == .profile ? 'main-home__rail-profile-row is-active' : 'main-home__rail-profile-row',
              attributes: {'aria-label': 'Open profile (${component.session.name})'},
              children: [
                span(classes: 'main-home__rail-profile-avatar', [
                  if (avatarUrl != null)
                    img(src: avatarUrl, alt: component.session.name)
                  else
                    edumaIcon(EdumaIcons.user, size: 17),
                ]),
                div(classes: 'main-home__rail-footer-copy', [
                  strong([.text(component.session.name)]),
                  span([.text('Profile & settings')]),
                ]),
                if (isVerified) edumaIcon(EdumaIcons.verify, size: 15),
              ],
            ),
          ]),
        ]),
        div(
          key: _resizeHandleKey,
          classes: 'main-home__rail-resize-handle',
          attributes: {
            'role': 'separator',
            'aria-label': 'Resize navigation sidebar',
            'aria-controls': 'main-home-rail-inner',
            'aria-orientation': 'vertical',
            'aria-valuemin': '$_minWidth',
            'aria-valuemax': '$_maxWidth',
            'aria-valuenow': '$_width',
            'title': 'Drag to resize sidebar',
            'tabindex': '0',
          },
          events: {
            'pointerdown': (event) => _startResize(event as web.PointerEvent),
            'pointermove': (event) => _resizeFromPointer(event as web.PointerEvent),
            'pointerup': (event) => _stopResize(event as web.PointerEvent),
            'pointercancel': (event) => _stopResize(event as web.PointerEvent),
            'keydown': (event) => _resizeFromKeyboard(event as web.KeyboardEvent),
          },
          [],
        ),
      ],
    );
  }

  Component _moreMenuLink(String to, Object icon, String label) => edumaLink(
    to: to,
    classes: 'main-home__rail-footer-row',
    children: [
      edumaIcon(icon, size: 17),
      span([.text(label)]),
    ],
  );
}

Component _railItem({
  required String label,
  required String to,
  required Object icon,
  required bool active,
  bool showDot = false,
}) => edumaLink(
  to: to,
  classes: active ? 'main-home__rail-item is-active' : 'main-home__rail-item',
  attributes: {
    'aria-label': label,
    'title': label,
    if (active) 'aria-current': 'page',
  },
  children: [
    span(classes: 'main-home__rail-pill', [
      edumaIcon(icon, size: 22),
      if (showDot) span(classes: 'main-home__rail-dot', []),
    ]),
    span(classes: 'main-home__rail-label', [.text(label)]),
  ],
);

Component mainHomeRailSection({
  required String title,
  required List<Component> items,
  String? seeAllHref,
  VoidCallback? onSeeAll,
  String? emptyMessage,
}) {
  final action = seeAllHref == null
      ? onSeeAll == null
            ? null
            : button(
                classes: 'main-home__rail-see-all',
                type: ButtonType.button,
                attributes: {'title': 'See all $title'},
                onClick: onSeeAll,
                [.text('See all'), edumaIcon(EdumaIcons.chevronRight, size: 13)],
              )
      : edumaLink(
          to: seeAllHref,
          classes: 'main-home__rail-see-all',
          attributes: {'title': 'See all $title'},
          children: [.text('See all'), edumaIcon(EdumaIcons.chevronRight, size: 13)],
        );

  return section(
    classes: 'main-home__rail-section',
    attributes: {'aria-label': title},
    [
      div(classes: 'main-home__rail-section-heading', [
        h2([.text(title)]),
        if (action != null) action,
      ]),
      if (items.isNotEmpty)
        div(classes: 'main-home__rail-section-items', items)
      else if (emptyMessage != null)
        p(classes: 'main-home__rail-empty', [.text(emptyMessage)]),
    ],
  );
}

Component mainHomeRailItem({
  required Object icon,
  required String title,
  String? subtitle,
  String? previewUrl,
  String? href,
  VoidCallback? onClick,
}) {
  final children = [
    span(classes: 'main-home__rail-item-icon', [
      edumaIcon(icon, size: 17),
      if (previewUrl != null)
        img(
          src: previewUrl,
          alt: '',
          attributes: {'aria-hidden': 'true', 'draggable': 'false', 'loading': 'lazy'},
          events: {
            'error': (event) {
              final target = event.currentTarget;
              if (target != null && target.isA<web.HTMLElement>()) {
                (target as web.HTMLElement).style.display = 'none';
              }
            },
          },
        ),
    ]),
    div(classes: 'main-home__rail-item-copy', [
      strong([.text(title)]),
      if (subtitle != null && subtitle.isNotEmpty) span([.text(subtitle)]),
    ]),
  ];
  final attributes = {'title': title, 'aria-label': title};

  if (href case final destination?) {
    return edumaLink(
      to: destination,
      classes: 'main-home__rail-link',
      attributes: attributes,
      children: children,
    );
  }

  return button(
    classes: 'main-home__rail-link',
    type: ButtonType.button,
    attributes: attributes,
    onClick: onClick,
    children,
  );
}

/// Top bar shared by desktop (`HomeDesktopView1`: greeting + `EEEE, d MMMM` +
/// ordered actions) and mobile (`HomeTabHeader`: avatar + `Hi, $firstName` +
/// `ROLE` + streak chip + notification pill).
Component mainHomeHeader({
  required EdumaSession session,
  required String firstName,
  required String greeting,
  required String desktopFirstName,
  required DateTime now,
  required VoidCallback onOpenJoinSpace,
  required VoidCallback onOpenCreateSpace,
  VoidCallback? onRefresh,
  int unreadNotifications = 0,
  int? streakDays,
}) {
  final greetingTitle = desktopFirstName.isEmpty ? greeting : '$greeting, $desktopFirstName';
  final mobileName = firstName.isEmpty ? 'Friend' : firstName;
  final rawRole = '${session.user['role'] ?? 'student'}'.trim();
  final roleLabel = (rawRole.isEmpty ? 'STUDENT' : rawRole).toUpperCase();
  final badgeText = unreadNotifications > 99 ? '99+' : '$unreadNotifications';

  return header(classes: 'main-home__header', [
    // Mobile HomeTabHeader: 44px avatar + "Hi, Name" / ROLE | StreakChip + notif pill
    div(classes: 'main-home__mobile-topbar', [
      div(classes: 'main-home__mobile-brand', [
        _profileAvatarLink(
          session,
          classes: 'main-home__mobile-avatar',
          sizePx: 44,
        ),
        div(classes: 'main-home__mobile-greeting', [
          span(classes: 'main-home__mobile-hello', [.text('Hi, $mobileName')]),
          span(classes: 'main-home__mobile-role', [.text(roleLabel)]),
        ]),
      ]),
      div(classes: 'main-home__mobile-topbar-actions', [
        _streakChip(streakDays),
        div(classes: 'main-home__mobile-notif-pill', [
          _topCircleRouteLink(
            to: '/notifications',
            icon: unreadNotifications > 0 ? EdumaIcons.notificationsSolid : EdumaIcons.notificationsSquare,
            label: unreadNotifications > 0 ? 'Notifications ($unreadNotifications unread)' : 'Notifications',
            badge: unreadNotifications > 0 ? badgeText : null,
          ),
        ]),
      ]),
    ]),
    // Desktop HomeDesktopView1 header: greeting + date left, ordered actions right
    div(classes: 'main-home__desktop-head', [
      div(classes: 'main-home__desktop-title-col', [
        h1(classes: 'main-home__desktop-title', [.text(greetingTitle)]),
        p(classes: 'main-home__desktop-subtitle', [
          .text(_formatWeekdayDayMonth(now)),
        ]),
      ]),
      div(classes: 'main-home__header-actions', [
        _streakChip(streakDays),
        if (onRefresh != null)
          button(
            type: ButtonType.button,
            classes: 'main-home__refresh',
            attributes: {'aria-label': 'Refresh home', 'title': 'Refresh'},
            onClick: onRefresh,
            [edumaIcon(EdumaIcons.refresh, size: 17)],
          ),
        button(
          classes: 'eduma-desktop-pill eduma-desktop-pill--tonal main-home__header-pill',
          type: ButtonType.button,
          onClick: onOpenJoinSpace,
          [
            edumaIcon(EdumaIcons.login, size: 18),
            span([.text('Join space')]),
          ],
        ),
        button(
          classes: 'eduma-desktop-pill eduma-desktop-pill--primary main-home__header-pill',
          type: ButtonType.button,
          onClick: onOpenCreateSpace,
          [
            edumaIcon(EdumaIcons.add, size: 18),
            span([.text('Create space')]),
          ],
        ),
      ]),
    ]),
  ]);
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _formatWeekdayDayMonth(DateTime date) =>
    '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]}';

Component _streakChip(int? streakDays) {
  final count = streakDays ?? 0;
  final lit = count > 0;
  return edumaLink(
    to: '/streak',
    classes: lit ? 'main-home__streak-chip is-lit is-active' : 'main-home__streak-chip',
    attributes: {'aria-label': 'Study streak'},
    children: [
      edumaIcon(lit ? EdumaIcons.streakSolid : EdumaIcons.streak, size: 19),
      if (lit) span([.text('$count')]),
    ],
  );
}

Component _topCircleRouteLink({
  required String to,
  required Object icon,
  required String label,
  String? badge,
}) => edumaLink(
  to: to,
  classes: 'main-home__mobile-notif-btn eduma-nav-badge-anchor',
  attributes: {'aria-label': label, 'title': label},
  children: [
    edumaIcon(icon, size: 22),
    if (badge != null) span(classes: 'eduma-nav-badge', [.text(badge)]),
  ],
);

/// Mobile bottom floating pill (`216x68` with `HugeIconsSolid`/`HugeIconsStroke`)
/// + `20px` gap + contextual gradient mini FAB (`44x44`), matching
/// `MainBottomNavBar` in `../eduma`.
Component mainHomeMobileNavigation({
  MainNavTab activeTab = .home,
  bool hasSpaces = false,
  bool hasRecentCanvases = false,
  bool showActionsMenu = true,
  VoidCallback? onOpenCreateSpace,
  VoidCallback? onOpenJoinSpace,
  VoidCallback? onPrimaryAction,
}) => nav(
  classes: 'main-home__mobile-nav',
  attributes: {'aria-label': 'Mobile navigation'},
  [
    div(classes: 'main-home__mobile-tab-bar', [
      _mobileTabLink(
        label: 'Home',
        to: '/main',
        icon: activeTab == .home ? EdumaIcons.navBarHomeActive : EdumaIcons.navBarHome,
        active: activeTab == .home,
      ),
      _mobileTabLink(
        label: 'Calendar',
        to: '/calendarTab',
        icon: activeTab == .calendar ? EdumaIcons.navBarCalendarActive : EdumaIcons.navBarCalendar,
        active: activeTab == .calendar,
      ),
      _mobileTabLink(
        label: 'Library',
        to: '/libraryTab',
        icon: activeTab == .library ? EdumaIcons.navBarLibraryActive : EdumaIcons.navBarLibrary,
        active: activeTab == .library,
      ),
    ]),
    _contextualMobileFab(
      activeTab: activeTab,
      showActionsMenu: showActionsMenu,
      onOpenCreateSpace: onOpenCreateSpace,
      onOpenJoinSpace: onOpenJoinSpace,
      onPrimaryAction: onPrimaryAction,
    ),
  ],
);

Component _mobileTabLink({
  required String label,
  required String to,
  required Object icon,
  required bool active,
}) => edumaLink(
  to: to,
  classes: active ? 'main-home__mobile-nav-item is-active' : 'main-home__mobile-nav-item',
  attributes: {
    'aria-label': label,
    if (active) 'aria-current': 'page',
  },
  children: [
    span(classes: 'main-home__mobile-nav-icon', [edumaIcon(icon, size: 20)]),
    span(classes: 'main-home__mobile-nav-text', [.text(label)]),
  ],
);

Component _contextualMobileFab({
  required MainNavTab activeTab,
  required bool showActionsMenu,
  VoidCallback? onOpenCreateSpace,
  VoidCallback? onOpenJoinSpace,
  VoidCallback? onPrimaryAction,
}) {
  if (activeTab == .calendar) {
    return button(
      classes: 'main-home__mobile-fab',
      type: ButtonType.button,
      attributes: {'aria-label': 'New event', 'title': 'New event'},
      onClick: onPrimaryAction ?? () {},
      [edumaIcon(EdumaIcons.fabNewEvent, size: 20)],
    );
  }
  if (activeTab == .library) {
    return button(
      classes: 'main-home__mobile-fab',
      type: ButtonType.button,
      attributes: {'aria-label': 'Add to library', 'title': 'Add to library'},
      onClick: onPrimaryAction ?? () {},
      [edumaIcon(EdumaIcons.fabAddLibrary, size: 20)],
    );
  }
  if (showActionsMenu) {
    return _MobileFabActionMenu(
      onOpenCreateSpace: onOpenCreateSpace,
      onOpenJoinSpace: onOpenJoinSpace,
    );
  }
  return button(
    classes: 'main-home__mobile-fab',
    type: ButtonType.button,
    attributes: {'aria-label': 'Create Space'},
    onClick: onOpenCreateSpace ?? onPrimaryAction ?? () {},
    [edumaIcon(EdumaIcons.fabCreateSpace, size: 20)],
  );
}

class _MobileFabActionMenu extends StatefulComponent {
  const _MobileFabActionMenu({
    this.onOpenCreateSpace,
    this.onOpenJoinSpace,
  });

  final VoidCallback? onOpenCreateSpace;
  final VoidCallback? onOpenJoinSpace;

  @override
  State<_MobileFabActionMenu> createState() => _MobileFabActionMenuState();
}

class _MobileFabActionMenuState extends State<_MobileFabActionMenu> {
  bool _open = false;

  void _close() => setState(() => _open = false);

  @override
  Component build(BuildContext context) => div(classes: 'main-home__mobile-action-menu', [
    if (_open)
      button(
        type: ButtonType.button,
        classes: 'main-home__mobile-action-backdrop',
        attributes: {'aria-label': 'Close quick actions'},
        onClick: _close,
        [],
      ),
    button(
      type: ButtonType.button,
      classes: 'main-home__mobile-fab main-home__mobile-action-trigger',
      attributes: {'aria-label': 'Space actions', 'aria-expanded': '$_open'},
      onClick: () => setState(() => _open = !_open),
      [edumaIcon(_open ? EdumaIcons.closePlain : EdumaIcons.fabCreateSpace, size: 20)],
    ),
    if (_open)
      div(classes: 'main-home__mobile-actions', [
        div(classes: 'main-home__mobile-action-grid', [
          if (component.onOpenCreateSpace case final create?)
            button(
              type: ButtonType.button,
              classes: 'main-home__mobile-action-grid-btn',
              onClick: () {
                _close();
                create();
              },
              [edumaIcon(EdumaIcons.add, size: 19), span([.text('Create')])],
            ),
          if (component.onOpenJoinSpace case final join?)
            button(
              type: ButtonType.button,
              classes: 'main-home__mobile-action-grid-btn',
              onClick: () {
                _close();
                join();
              },
              [edumaIcon(EdumaIcons.login, size: 19), span([.text('Join')])],
            ),
          button(
            type: ButtonType.button,
            classes: 'main-home__mobile-action-grid-btn',
            onClick: () {
              _close();
              openAiChatOverlay(context);
            },
            [edumaIcon(EdumaIcons.sparkles, size: 19), span([.text('New AI')])],
          ),
        ]),
        edumaLink(
          to: '/assistantHistory',
          classes: 'main-home__mobile-action-item',
          children: [
            edumaIcon(EdumaIcons.messages2, size: 18),
            span(classes: 'main-home__mobile-action-copy', [.text('AI chats & sets')]),
          ],
        ),
        edumaLink(
          to: '/recentCanvasesSeeAll',
          classes: 'main-home__mobile-action-item',
          children: [
            edumaIcon(EdumaIcons.canvas, size: 18),
            span(classes: 'main-home__mobile-action-copy', [.text('Recent pages')]),
          ],
        ),
        edumaLink(
          to: '/pinnedPagesSeeAll',
          classes: 'main-home__mobile-action-item',
          children: [
            edumaIcon(EdumaIcons.pin, size: 18),
            span(classes: 'main-home__mobile-action-copy', [.text('Pinned pages')]),
          ],
        ),
        edumaLink(
          to: '/activity',
          classes: 'main-home__mobile-action-item',
          children: [
            edumaIcon(EdumaIcons.ranking, size: 18),
            span(classes: 'main-home__mobile-action-copy', [.text('Activity & stats')]),
          ],
        ),
      ]),
  ]);
}

Component mainHomeAvatar(
  EdumaSession session, {
  int sizePx = 44,
}) {
  final avatarUrl = mainHomeSafeImageUrl(
    session.user['profilePic'] ?? session.user['avatarUrl'],
  );
  if (avatarUrl != null) {
    return img(
      classes: 'main-home__avatar',
      src: avatarUrl,
      alt: session.name,
      width: sizePx,
      height: sizePx,
    );
  }
  return span(
    classes: 'main-home__avatar main-home__avatar--icon',
    attributes: {'style': 'width: ${sizePx}px; height: ${sizePx}px;'},
    [edumaIcon(EdumaIcons.user, size: (sizePx * 0.5).round())],
  );
}

Component _profileAvatarLink(
  EdumaSession session, {
  required String classes,
  required int sizePx,
}) => edumaLink(
  to: '/profile',
  classes: classes,
  attributes: {
    'aria-label': 'Open profile (${session.name})',
    'title': session.name,
  },
  children: [mainHomeAvatar(session, sizePx: sizePx)],
);

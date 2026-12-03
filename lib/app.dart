import 'package:jaspr/jaspr.dart';
import 'package:jaspr_router/jaspr_router.dart';

import 'core/presentation/eduma_toast.dart';
import 'core/presentation/floating_route.dart';

import 'features/ai/presentation/pages/assistant_chat_page.dart';
import 'features/ai/presentation/pages/assistant_history_page.dart';
import 'features/auth/presentation/pages/forgot_password.dart';
import 'features/auth/presentation/pages/onboarding_page.dart';
import 'features/auth/presentation/pages/sign_in.dart';
import 'features/auth/presentation/pages/sign_up.dart';
import 'features/auth/presentation/pages/verify_email.dart';
import 'features/calendar/presentation/pages/calendar_page.dart';
import 'features/legal/presentation/pages/legal_document_page.dart';
import 'features/library/presentation/pages/library_browse_see_all_page.dart';
import 'features/library/presentation/pages/library_groups_see_all_page.dart';
import 'features/library/presentation/pages/library_page.dart';
import 'features/library/presentation/pages/library_recents_see_all_page.dart';
import 'features/library/presentation/pages/library_shelf_page.dart';
import 'features/main/presentation/pages/main_home.dart';
import 'features/main/presentation/pages/pinned_pages_see_all_page.dart';
import 'features/main/presentation/pages/recent_canvases_see_all_page.dart';
import 'features/main/presentation/pages/spaces_see_all_page.dart';
import 'features/notifications/presentation/pages/notifications_page.dart';
import 'features/onboarding/presentation/pages/profile_setup_page.dart';
import 'features/premium/presentation/pages/premium_page.dart';
import 'features/profile/presentation/pages/labs_page.dart';
import 'features/profile/presentation/pages/profile_page.dart';
import 'features/space/presentation/pages/space_asset_preview_page.dart';
import 'features/space/presentation/pages/space_detail_page.dart';
import 'features/space/presentation/pages/space_page_viewer_page.dart';
import 'features/stats/presentation/pages/activity_page.dart';
import 'features/streak/presentation/pages/streak_page.dart';
import 'features/whatsapp/presentation/pages/whatsapp_page.dart';

class App extends StatelessComponent {
  const App({super.key});

  @override
  Component build(BuildContext context) => Component.fragment([
    Router(
      routes: [
        Route(
          path: '/',
          title: 'Eduma Home',
          builder: (context, state) => _screen(
            state,
            MainHomePage(
              initialJoinCode: state.queryParams['join'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/home',
          title: 'Eduma Home',
          builder: (context, state) => _screen(
            state,
            MainHomePage(
              initialJoinCode: state.queryParams['join'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/onboarding',
          title: 'Welcome to Eduma',
          builder: (context, state) => const OnboardingPage(),
        ),
        Route(
          path: '/profileSetup',
          title: 'Set up your profile — Eduma',
          builder: (context, state) => const ProfileSetupPage(),
        ),
        Route(
          path: '/sign-in',
          title: 'Sign in to Eduma',
          builder: (context, state) => SignInPage(email: state.queryParams['email'] ?? ''),
        ),
        Route(
          path: '/legalDocument',
          title: 'Legal documents — Eduma',
          builder: (context, state) => LegalDocumentPage(
            documentId: state.queryParams['id'] ?? 'terms',
          ),
        ),
        Route(
          path: '/sign-up',
          title: 'Create an Eduma account',
          builder: (context, state) => SignUpPage(
            referralCode: state.queryParams['ref'] ?? state.queryParams['referral'] ?? '',
          ),
        ),
        Route(
          path: '/signup',
          title: 'Create an Eduma account',
          builder: (context, state) => SignUpPage(
            referralCode: state.queryParams['ref'] ?? state.queryParams['referral'] ?? '',
          ),
        ),
        Route(
          path: '/register',
          title: 'Create an Eduma account',
          builder: (context, state) => SignUpPage(
            referralCode: state.queryParams['ref'] ?? state.queryParams['referral'] ?? '',
          ),
        ),
        Route(
          path: '/forgot-password',
          title: 'Reset your Eduma password',
          builder: (context, state) => ForgotPasswordPage(
            email: state.queryParams['email'] ?? '',
            token: state.queryParams['token'] ?? '',
          ),
        ),
        Route(
          path: '/reset-password',
          title: 'Reset your Eduma password',
          builder: (context, state) => ForgotPasswordPage(
            email: state.queryParams['email'] ?? '',
            token: state.queryParams['token'] ?? '',
          ),
        ),
        Route(
          path: '/verify-email',
          title: 'Verify your Eduma email',
          builder: (context, state) => VerifyEmailPage(
            email: state.queryParams['email'] ?? '',
            token: state.queryParams['token'] ?? '',
            codeJustSent: state.queryParams['sent'] == 'true',
          ),
        ),
        Route(
          path: '/account',
          title: 'Profile & Settings — Eduma',
          builder: (context, state) => _screen(
            state,
            const ProfilePage(),
          ),
        ),
        Route(
          path: '/main',
          title: 'Eduma Home',
          builder: (context, state) => _screen(
            state,
            MainHomePage(
              initialJoinCode: state.queryParams['join'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/join/:code',
          title: 'Join an Eduma Space',
          builder: (context, state) => _screen(
            state,
            MainHomePage(
              initialJoinCode: state.params['code'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/invite/:code',
          title: 'Join an Eduma Space',
          builder: (context, state) => _screen(
            state,
            MainHomePage(
              initialJoinCode: state.params['code'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/spaceDetail',
          title: 'Eduma Space',
          builder: (context, state) => _screen(
            state,
            SpaceDetailPage(
              spaceId: state.queryParams['id'] ?? '',
              initialTab: state.queryParams['tab'] ?? '',
              highlightEventId: state.queryParams['eventId'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/spaces/:id',
          title: 'Eduma Space',
          builder: (context, state) => _screen(
            state,
            SpaceDetailPage(
              spaceId: state.params['id'] ?? '',
              initialTab: state.queryParams['tab'] ?? '',
              highlightEventId: state.queryParams['eventId'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/spaces/:spaceId/pages/:pageId',
          title: 'Space page — Eduma',
          builder: (context, state) => SpacePageViewerPage(
            isDynamicCanvas: state.queryParams['type'] == 'canvas',
            spaceId: state.params['spaceId'],
            pageId: state.params['pageId'],
            extraParams: state.queryParams,
          ),
        ),
        Route(
          path: '/spaces/:spaceId/assets/:assetId',
          title: 'File preview — Eduma',
          builder: (context, state) => SpaceAssetPreviewPage(
            spaceId: state.params['spaceId'] ?? '',
            assetId: state.params['assetId'] ?? '',
            directUrl: state.queryParams['url'] ?? '',
            directName: state.queryParams['name'] ?? '',
            initialPage: int.tryParse(state.queryParams['page'] ?? '') ?? 1,
          ),
        ),
        Route(
          path: '/spaces/:spaceId/events/:eventId',
          title: 'Space event — Eduma',
          builder: (context, state) => _screen(
            state,
            SpaceDetailPage(
              spaceId: state.params['spaceId'] ?? '',
              initialTab: 'events',
              highlightEventId: state.params['eventId'] ?? '',
            ),
          ),
        ),
        Route(
          path: '/calendarTab',
          title: 'Eduma Calendar',
          builder: (context, state) => _screen(
            state,
            const CalendarPage(),
          ),
        ),
        Route(
          path: '/calendar',
          title: 'Eduma Calendar',
          builder: (context, state) => _screen(
            state,
            const CalendarPage(),
          ),
        ),
        Route(
          path: '/libraryTab',
          title: 'Eduma Library',
          builder: (context, state) => _screen(
            state,
            const LibraryPage(),
          ),
        ),
        Route(
          path: '/library',
          title: 'Eduma Library',
          builder: (context, state) => _screen(
            state,
            const LibraryPage(),
          ),
        ),
        Route(
          path: '/libraryGroup',
          title: 'Library group — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            LibraryShelfPage(groupId: state.queryParams['id']),
          ),
        ),
        Route(
          path: '/libraryCollection',
          title: 'Library collection — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            LibraryShelfPage(collectionId: state.queryParams['id']),
          ),
        ),
        Route(
          path: '/library/collections/:id',
          title: 'Library collection — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            LibraryShelfPage(collectionId: state.params['id']),
          ),
        ),
        Route(
          path: '/libraryRecentsSeeAll',
          title: 'Recently opened — Eduma Library',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const LibraryRecentsSeeAllPage(),
          ),
        ),
        Route(
          path: '/libraryGroupsSeeAll',
          title: 'Your groups — Eduma Library',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const LibraryGroupsSeeAllPage(),
          ),
        ),
        Route(
          path: '/libraryBrowseSeeAll',
          title: 'Browse — Eduma Library',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const LibraryBrowseSeeAllPage(),
          ),
        ),
        Route(
          path: '/notifications',
          title: 'Notifications — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            const NotificationsPage(),
          ),
        ),
        Route(
          path: '/profile',
          title: 'Profile & Settings — Eduma',
          builder: (context, state) => _screen(
            state,
            const ProfilePage(),
          ),
        ),
        Route(
          path: '/streak',
          title: 'Study Streak — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const StreakPage(),
          ),
        ),
        Route(
          path: '/activity',
          title: 'Study Activity — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const ActivityPage(),
          ),
        ),
        Route(
          path: '/premium',
          title: 'Plan & Billing — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            PremiumPage(
              verifyReference: state.queryParams['reference'] ?? state.queryParams['trxref'],
            ),
          ),
        ),
        Route(
          path: '/whatsapp',
          title: 'WhatsApp — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            const WhatsAppPage(),
          ),
        ),
        Route(
          path: '/labs',
          title: 'Labs — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            const LabsPage(),
          ),
        ),
        Route(
          path: '/pinnedSpacesSeeAll',
          title: 'Pinned Spaces — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const SpacesSeeAllPage(pinnedOnly: true),
          ),
        ),
        Route(
          path: '/pinnedPagesSeeAll',
          title: 'Pinned Pages — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            const PinnedPagesSeeAllPage(),
          ),
        ),
        Route(
          path: '/recentSpacesSeeAll',
          title: 'All Spaces — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.page,
            const SpacesSeeAllPage(pinnedOnly: false),
          ),
        ),
        Route(
          path: '/recentCanvasesSeeAll',
          title: 'Recent Pages — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            const RecentCanvasesSeeAllPage(),
          ),
        ),
        Route(
          path: '/assistantHistory',
          title: 'AI Chats — Eduma',
          builder: (context, state) => _floating(
            FloatingWidths.narrow,
            AssistantHistoryPage(
              conversationId: state.queryParams['conversationId'],
            ),
          ),
        ),
        Route(
          path: '/assistantChat',
          title: 'New AI chat — Eduma',
          builder: (context, state) => AssistantChatPage(
            conversationId: state.queryParams['conversationId'],
          ),
        ),
        Route(
          path: '/assistantNewChat',
          title: 'New AI chat — Eduma',
          builder: (context, state) => AssistantChatPage(
            conversationId: state.queryParams['conversationId'],
          ),
        ),
        Route(
          path: '/spacePageStatic',
          title: 'Notes — Eduma',
          builder: (context, state) => SpacePageViewerPage(
            isDynamicCanvas: false,
            spaceId: state.queryParams['spaceId'],
            pageId: state.queryParams['id'],
            extraParams: state.queryParams,
          ),
        ),
        Route(
          path: '/filePreview',
          title: 'File preview — Eduma',
          builder: (context, state) => SpaceAssetPreviewPage(
            spaceId: state.queryParams['spaceId'] ?? '',
            assetId: state.queryParams['assetId'] ?? '',
            directUrl: state.queryParams['url'] ?? '',
            directName: state.queryParams['name'] ?? '',
            initialPage: int.tryParse(state.queryParams['page'] ?? '') ?? 1,
          ),
        ),
        Route(
          path: '/spacePageCanvas',
          title: 'Canvas — Eduma',
          builder: (context, state) => SpacePageViewerPage(
            isDynamicCanvas: true,
            spaceId: state.queryParams['spaceId'],
            pageId: state.queryParams['id'],
            extraParams: state.queryParams,
          ),
        ),
      ],
    ),
    const EdumaToastHost(),
  ]);
}

/// A full screen: remembered so floating pages can draw it underneath.
Component _screen(RouteState state, Component child) {
  FloatingRouteMemory.lastScreen = state.location;
  return child;
}

/// A desktop popup page (`desktopPopupWidth` in the source's routes) floating
/// over the last full screen.
Component _floating(int maxWidth, Component child) => FloatingRoutePage(
  maxWidth: maxWidth,
  background: _lastScreen(),
  child: child,
);

Component _lastScreen() {
  final uri = Uri.tryParse(FloatingRouteMemory.lastScreen) ?? Uri(path: '/main');
  final segments = uri.pathSegments;
  return switch (uri.path) {
    '/calendarTab' || '/calendar' => const CalendarPage(),
    '/libraryTab' || '/library' => const LibraryPage(),
    '/profile' || '/account' => const ProfilePage(),
    '/spaceDetail' => SpaceDetailPage(
      spaceId: uri.queryParameters['id'] ?? '',
      initialTab: uri.queryParameters['tab'] ?? '',
      highlightEventId: uri.queryParameters['eventId'] ?? '',
    ),
    _ when segments.length == 2 && segments.first == 'spaces' => SpaceDetailPage(
      spaceId: segments[1],
      initialTab: uri.queryParameters['tab'] ?? '',
      highlightEventId: uri.queryParameters['eventId'] ?? '',
    ),
    _ => const MainHomePage(),
  };
}

import 'dart:async';
import 'dart:js_interop';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../../../../core/data/app_prefs_sync.dart';
import '../../../../core/data/eduma_memory_cache.dart';
import '../../../../core/presentation/desktop_scaffolds.dart';
import '../../../../core/presentation/eduma_confirm_dialog.dart';
import '../../../../core/presentation/eduma_icons.dart';
import '../../../../core/presentation/eduma_toast.dart';
import '../../../../core/presentation/theme_controller.dart';
import '../../../auth/logic/auth_actions.dart';
import '../../../main/data/main_preferences.dart';
import '../../../main/data/main_space.dart';
import '../../../main/logic/main_actions.dart';
import '../../../main/presentation/widgets/app_tab_shell.dart';
import '../../../onboarding/presentation/widgets/about_you_dialog.dart';
import '../../logic/profile_actions.dart';
import '../widgets/profile_account_dialogs.dart';
import '../widgets/profile_appearance_dialogs.dart';
import '../widgets/profile_backup_dialog.dart';
import '../widgets/profile_edit_dialog.dart';
import '../widgets/profile_hero_widgets.dart';
import '../widgets/profile_memory_dialog.dart';
import '../widgets/profile_password_dialog.dart';
import '../widgets/profile_settings_groups.dart';

/// User Profile & Settings screen (`/profile`), matching `ProfileDesktopView`
/// on wide screens (`>= 1024px`) and `ProfileView` on narrower viewports.
class ProfilePage extends StatefulComponent {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const _avatarInputId = 'eduma-profile-avatar-file';

  EdumaSession? _session = AuthActions.currentSession;
  bool _loadingSession = AuthActions.currentSession == null;
  String? _sessionError;

  ProfileStats _stats = const ProfileStats();
  MainUserPreferences _prefs = const MainUserPreferences();
  ProfileTabSection _activeTab = .profile;
  bool _searching = false;
  String _searchQuery = '';
  bool _verifyDismissed = false;

  bool _allowSpaceAdds = true;
  bool _showPresence = true;
  bool _personalization = true;
  String _aiAccess = 'ask';

  bool _autoZoom = AppPrefsSync.instance.autoZoom;
  bool _elementSheet = AppPrefsSync.instance.elementSheet;
  bool _checklistProgress = AppPrefsSync.instance.checklistProgress;
  bool _showPinnedPages = AppPrefsSync.instance.showPinnedPages;
  bool _autoApproveAi = AppPrefsSync.instance.aiAutoApprove;
  bool _aiAutoTranscribe = AppPrefsSync.instance.aiAutoTranscribe;

  String _themeMode = EdumaThemeController.currentModeLabel();
  EdumaThemePalette _palette = EdumaThemeController.currentPalette();
  EdumaAppFont _font = EdumaThemeController.currentFont();
  String _pageStyleSummary = AppPrefsSync.instance.pageStyleSummary;

  bool _editOpen = false;
  bool _aboutYouOpen = false;
  bool _passwordOpen = false;
  bool _themeDialogOpen = false;
  bool _paletteDialogOpen = false;
  bool _fontDialogOpen = false;
  bool _pageStyleDialogOpen = false;
  bool _memoryDialogOpen = false;
  bool _backupDialogOpen = false;
  bool _feedbackDialogOpen = false;
  bool _aboutDialogOpen = false;
  bool _deleteAccountOpen = false;
  bool _confirmSignOutOpen = false;
  bool _confirmSignOutAllOpen = false;
  bool _signingOut = false;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    final session = _session;
    if (session != null) {
      EdumaMemoryCache.instance.ensureUser(session.userId);
      _syncPrivacyFromUser(session.user);
      _stats = EdumaMemoryCache.instance.profileStats ?? const ProfileStats();
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loadingSession = _session == null;
      _sessionError = null;
    });

    try {
      final session = await AuthActions.restoreSession();
      if (!mounted) return;
      if (session == null) {
        setState(() => _session = null);
        return;
      }
      EdumaMemoryCache.instance.ensureUser(session.userId);
      _syncPrivacyFromUser(session.user);
      setState(() => _session = session);
      final results = await Future.wait<Object?>([
        ProfileActions.loadStats(),
        MainActions.loadPreferences(),
        ProfileActions.refreshMe().catchError((_) => null),
        AppPrefsSync.instance.pullRemote().then((_) => null).catchError((_) => null),
      ]);
      if (!mounted) return;
      final freshUser = results[2] as Map<String, dynamic>?;
      final stats = results[0] as ProfileStats;
      EdumaMemoryCache.instance.profileStats = stats;
      setState(() {
        _stats = stats;
        _prefs = results[1] as MainUserPreferences;
        _syncAppPrefs();
        if (freshUser != null) {
          _session = EdumaSession(
            user: freshUser,
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
          );
          _syncPrivacyFromUser(freshUser);
        }
      });
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _sessionError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sessionError = 'Could not load your profile right now.');
    } finally {
      if (mounted) {
        setState(() => _loadingSession = false);
      }
    }
  }

  void _syncAppPrefs() {
    _autoZoom = AppPrefsSync.instance.autoZoom;
    _elementSheet = AppPrefsSync.instance.elementSheet;
    _checklistProgress = AppPrefsSync.instance.checklistProgress;
    _showPinnedPages = AppPrefsSync.instance.showPinnedPages;
    _autoApproveAi = AppPrefsSync.instance.aiAutoApprove;
    _aiAutoTranscribe = AppPrefsSync.instance.aiAutoTranscribe;
    _themeMode = EdumaThemeController.currentModeLabel();
    _palette = EdumaThemeController.currentPalette();
    _font = EdumaThemeController.currentFont();
    _pageStyleSummary = AppPrefsSync.instance.pageStyleSummary;
  }

  void _syncPrivacyFromUser(Map<String, dynamic> user) {
    final prefsMap = user['preferences'] is Map ? user['preferences'] as Map : const {};
    _allowSpaceAdds = (user['allowSpaceAdds'] ?? prefsMap['allowSpaceAdds']) as bool? ?? true;
    _showPresence = (user['showPresence'] ?? user['isPresenceShown'] ?? prefsMap['showPresence']) as bool? ?? true;
    _personalization = (user['personalizationEnabled'] ?? user['isPersonalizationEnabled']) as bool? ?? true;
    final rawAccess = '${user['aiPersonalityAccess'] ?? 'ask'}'.trim().toLowerCase();
    _aiAccess = (rawAccess == 'auto' || rawAccess == 'denied') ? rawAccess : 'ask';
  }

  void _pickAvatar() {
    if (_uploadingAvatar) return;
    final el = web.document.getElementById(_avatarInputId);
    if (el != null && el.isA<web.HTMLInputElement>()) {
      (el as web.HTMLInputElement).click();
    }
  }

  void _onAvatarFileSelected(web.Event event) {
    final target = event.target;
    if (target == null || !target.isA<web.HTMLInputElement>()) return;
    final inputEl = target as web.HTMLInputElement;
    final files = inputEl.files;
    if (files == null || files.length == 0) return;
    final file = files.item(0);
    if (file == null) return;
    final filename = file.name;
    final contentType = file.type.isNotEmpty ? file.type : 'image/png';
    setState(() => _uploadingAvatar = true);
    file.arrayBuffer().toDart.then((buffer) async {
      try {
        final updated = await ProfileActions.uploadAvatar(
          bytes: buffer.toDart.asUint8List(),
          filename: filename,
          contentType: contentType,
        );
        if (!mounted) return;
        final current = _session;
        if (current != null) {
          setState(() {
            _session = EdumaSession(
              user: updated,
              accessToken: current.accessToken,
              refreshToken: current.refreshToken,
            );
          });
        }
        EdumaToast.success('Profile photo updated.');
      } catch (_) {
        if (mounted) EdumaToast.error('Could not upload photo right now.');
      } finally {
        if (mounted) setState(() => _uploadingAvatar = false);
      }
    });
  }

  Future<void> _setGridView(bool grid) async {
    setState(() => _prefs = MainUserPreferences(spaceGridView: grid, spaceSort: _prefs.spaceSort));
    await MainActions.saveSpaceGridView(grid);
  }

  Future<void> _cycleSort() async {
    const order = [MainSpaceSort.recent, MainSpaceSort.accessed, MainSpaceSort.name, MainSpaceSort.date];
    final next = order[(order.indexOf(_prefs.spaceSort) + 1) % order.length];
    setState(() => _prefs = MainUserPreferences(spaceGridView: _prefs.spaceGridView, spaceSort: next));
    await MainActions.saveSpaceSort(next);
  }

  Future<void> _updatePrivacy({
    bool? allowSpaceAdds,
    bool? showPresence,
    bool? personalization,
    String? aiAccess,
  }) async {
    final prevAllow = _allowSpaceAdds;
    final prevPresence = _showPresence;
    final prevPers = _personalization;
    final prevAi = _aiAccess;
    setState(() {
      if (allowSpaceAdds != null) _allowSpaceAdds = allowSpaceAdds;
      if (showPresence != null) _showPresence = showPresence;
      if (personalization != null) _personalization = personalization;
      if (aiAccess != null) _aiAccess = aiAccess;
    });
    try {
      await ProfileActions.updatePrivacyPreferences(
        allowSpaceAdds: allowSpaceAdds,
        showPresence: showPresence,
        personalizationEnabled: personalization,
        aiPersonalityAccess: aiAccess,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _allowSpaceAdds = prevAllow;
        _showPresence = prevPresence;
        _personalization = prevPers;
        _aiAccess = prevAi;
      });
      EdumaToast.error('Could not update privacy preference.');
    }
  }

  Future<void> _toggleBoolPref(String key, bool value, VoidCallback applyLocal) async {
    applyLocal();
    await AppPrefsSync.instance.setBool(key, value);
  }

  void _signOut() {
    if (_signingOut) return;
    setState(() => _confirmSignOutOpen = true);
  }

  void _signOutAllDevices() {
    if (_signingOut) return;
    setState(() => _confirmSignOutAllOpen = true);
  }

  void _signedOut() {
    if (!mounted) return;
    setState(() {
      _session = null;
      _signingOut = false;
    });
  }

  List<ProfileSettingsGroupData> _buildGroups(String email) {
    final user = _session?.user ?? const {};
    final rawLevel = '${user['level'] ?? ''}'.trim();
    final levelMatch = RegExp(r'^[lL](\d+)$').firstMatch(rawLevel);
    final levelText = levelMatch != null ? '${levelMatch.group(1)} level' : rawLevel;
    final fieldText = '${user['fieldOfStudy'] ?? user['department'] ?? ''}'.trim();
    final inst = user['institution'];
    final instText = inst is Map
        ? '${inst['name'] ?? inst['shortName'] ?? ''}'.trim()
        : '${inst ?? user['school'] ?? ''}'.trim();
    final aboutParts = [
      if (levelText.isNotEmpty) levelText,
      if (fieldText.isNotEmpty) fieldText,
      if (instText.isNotEmpty) instText,
    ];
    final planName = '${user['plan'] ?? user['subscriptionPlan'] ?? 'Free'}'.trim();
    final model = ProfileSettingsViewModel(
      email: email,
      aboutYou: aboutParts.join(' · '),
      planBadge: planName.isEmpty ? 'Free' : planName,
      spaceGridView: _prefs.spaceGridView,
      spaceSort: _prefs.spaceSort,
      allowSpaceAdds: _allowSpaceAdds,
      showPresence: _showPresence,
      personalization: _personalization,
      aiAccess: _aiAccess,
      autoZoom: _autoZoom,
      elementSheet: _elementSheet,
      checklistProgress: _checklistProgress,
      showPinnedPages: _showPinnedPages,
      autoApproveAi: _autoApproveAi,
      aiAutoTranscribe: _aiAutoTranscribe,
      themeMode: _themeMode,
      paletteLabel: _palette.label.replaceFirst('Default · ', ''),
      fontLabel: _font.label,
      pageStyleLabel: _pageStyleSummary,
      signingOut: _signingOut,
    );
    final actions = ProfileSettingsActions(
      onEditProfile: () => setState(() => _editOpen = true),
      onEditAboutYou: () => setState(() => _aboutYouOpen = true),
      onChangePassword: () => setState(() => _passwordOpen = true),
      onSignOut: _signOut,
      onSignOutAll: _signOutAllDevices,
      onDeleteAccount: () => setState(() => _deleteAccountOpen = true),
      onToggleGridView: (val) => unawaited(_setGridView(val)),
      onCycleSort: () => unawaited(_cycleSort()),
      onToggleAllowSpaceAdds: (val) => unawaited(_updatePrivacy(allowSpaceAdds: val)),
      onToggleShowPresence: (val) => unawaited(_updatePrivacy(showPresence: val)),
      onTogglePersonalization: (val) => unawaited(_updatePrivacy(personalization: val)),
      onCycleAiAccess: () {
        const order = ['ask', 'auto', 'denied'];
        final next = order[(order.indexOf(_aiAccess) + 1) % order.length];
        unawaited(_updatePrivacy(aiAccess: next));
      },
      onOpenTheme: () => setState(() => _themeDialogOpen = true),
      onOpenPalette: () => setState(() => _paletteDialogOpen = true),
      onOpenFont: () => setState(() => _fontDialogOpen = true),
      onOpenPageStyle: () => setState(() => _pageStyleDialogOpen = true),
      onToggleAutoZoom: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.autoZoomKey, val, () => setState(() => _autoZoom = val)),
      ),
      onToggleElementSheet: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.elementSheetKey, val, () => setState(() => _elementSheet = val)),
      ),
      onToggleChecklistProgress: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.checklistProgressKey, val, () => setState(() => _checklistProgress = val)),
      ),
      onToggleShowPinnedPages: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.showPinnedPagesKey, val, () => setState(() => _showPinnedPages = val)),
      ),
      onOpenMemory: () => setState(() => _memoryDialogOpen = true),
      onToggleAutoApproveAi: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.aiAutoApproveKey, val, () => setState(() => _autoApproveAi = val)),
      ),
      onToggleAiAutoTranscribe: (val) => unawaited(
        _toggleBoolPref(AppPrefsSync.aiAutoTranscribeKey, val, () => setState(() => _aiAutoTranscribe = val)),
      ),
      onOpenBackup: () => setState(() => _backupDialogOpen = true),
      onOpenFeedback: () => setState(() => _feedbackDialogOpen = true),
      onOpenAbout: () => setState(() => _aboutDialogOpen = true),
    );
    return buildProfileSettingsGroups(model: model, actions: actions);
  }

  List<Component> _panelGroupsContent({
    required String email,
    required bool isVerified,
    required List<ProfileSettingsGroupData> allGroups,
  }) {
    final showSearchResults = _searching && _searchQuery.trim().isNotEmpty;
    if (showSearchResults) {
      final matched = filterProfileSettingsGroups(allGroups, _searchQuery);
      if (matched.isEmpty) {
        return [
          div(classes: 'eduma-profile__empty-search', [
            edumaIcon(EdumaIcons.search, size: 28),
            strong([.text('No matching settings')]),
            p([.text('Try searching for theme, privacy, WhatsApp, or AI.')]),
          ]),
        ];
      }
      return [for (final group in matched) profileSettingsGroupSection(group)];
    }
    final tabGroups = allGroups.where((group) => group.tab == _activeTab);
    return [
      if (_activeTab == .profile && !isVerified && !_verifyDismissed)
        profileVerificationBanner(
          email: email,
          onDismiss: () => setState(() => _verifyDismissed = true),
        ),
      for (final group in tabGroups) profileSettingsGroupSection(group),
    ];
  }

  @override
  Component build(BuildContext context) {
    final session = _session;
    if (session == null) {
      return adaptivePageScaffold(
        title: 'Profile & Settings',
        fallbackHref: '/home',
        body: [
          appSessionGateBody(
            session: null,
            loadingSession: _loadingSession,
            sessionError: _sessionError,
            onRetrySession: () => unawaited(_load()),
            builder: (_) => const [],
          ),
        ],
      );
    }

    final user = session.user;
    final email = '${user['email'] ?? ''}'.trim();
    final username = '${user['username'] ?? ''}'.trim();
    final isVerified = user['isEmailVerified'] == true;
    final allGroups = _buildGroups(email);
    final groupsContent = _panelGroupsContent(
      email: email,
      isVerified: isVerified,
      allGroups: allGroups,
    );
    final tabBar = profileTabBar(
      activeTab: _activeTab,
      searching: _searching,
      searchQuery: _searchQuery,
      onSelectTab: (tab) => setState(() => _activeTab = tab),
      onStartSearch: () => setState(() => _searching = true),
      onSearchInput: (val) => setState(() => _searchQuery = val),
      onStopSearch: () => setState(() {
        _searching = false;
        _searchQuery = '';
      }),
    );

    return div(classes: 'eduma-profile-root', [
      input(
        id: _avatarInputId,
        type: InputType.file,
        attributes: {'accept': 'image/*', 'style': 'display:none'},
        events: {'change': _onAvatarFileSelected},
      ),
      div(classes: 'eduma-profile__desktop-only', [
        desktopSplitScaffold(
          classes: 'eduma-profile-split',
          hero: profileDesktopHero(
            onRefresh: () => unawaited(_load()),
            session: session,
            stats: _stats,
            onEditProfile: () => setState(() => _editOpen = true),
            onPhotoAction: _pickAvatar,
            onSignOut: _signOut,
          ),
          body: div(classes: 'eduma-profile-panel', [
            div(classes: 'eduma-profile-panel__sticky', [
              div(classes: 'eduma-profile-panel__inner', [
                h1(classes: 'eduma-profile-panel__title', [.text('Profile & Settings')]),
                tabBar,
              ]),
            ]),
            div(classes: 'eduma-profile-panel__scroll', [
              ...groupsContent,
            ]),
          ]),
        ),
      ]),
      div(classes: 'eduma-profile__mobile-only', [
        pureAppBar(
          title: 'Profile & Settings',
          fallbackHref: '/home',
          trailing: button(
            classes: 'eduma-profile__refresh-btn',
            type: ButtonType.button,
            attributes: {'aria-label': 'Refresh profile', 'title': 'Refresh'},
            onClick: () => unawaited(_load()),
            [edumaIcon(EdumaIcons.refresh, size: 17)],
          ),
        ),
        div(classes: 'eduma-profile-mobile__sticky-tabs', [tabBar]),
        div(classes: 'eduma-profile-mobile__body', [
          if (!(_searching && _searchQuery.trim().isNotEmpty) && _activeTab == .profile)
            profileMobileHeaderCard(
              session: session,
              stats: _stats,
              onEditProfile: () => setState(() => _editOpen = true),
              onPhotoAction: _pickAvatar,
            ),
          ...groupsContent,
        ]),
      ]),
      ProfileEditDialog(
        open: _editOpen,
        currentName: session.name,
        currentUsername: username,
        email: email,
        onPhotoAction: _pickAvatar,
        onClose: () => setState(() => _editOpen = false),
        onSaved: (updated) {
          setState(() {
            _session = EdumaSession(
              user: updated,
              accessToken: session.accessToken,
              refreshToken: session.refreshToken,
            );
            _syncPrivacyFromUser(updated);
          });
          EdumaToast.success('Profile updated.');
        },
      ),
      ProfilePasswordDialog(
        open: _passwordOpen,
        email: email,
        onClose: () => setState(() => _passwordOpen = false),
        onChanged: (freshSession) {
          setState(() => _session = freshSession);
          EdumaToast.success('Password updated and session refreshed.');
        },
      ),
      if (_aboutYouOpen)
        AboutYouDialog(
          onClose: () => setState(() => _aboutYouOpen = false),
          onSaved: (_) {
            final fresh = AuthActions.currentSession;
            if (fresh != null && mounted) {
              setState(() => _session = fresh);
            }
          },
        ),
      ProfileThemeDialog(
        open: _themeDialogOpen,
        currentModeLabel: _themeMode,
        onSelectMode: (mode) => setState(() => _themeMode = mode),
        onClose: () => setState(() => _themeDialogOpen = false),
      ),
      ProfilePaletteDialog(
        open: _paletteDialogOpen,
        currentPalette: _palette,
        onSelectPalette: (pal) => setState(() => _palette = pal),
        onClose: () => setState(() => _paletteDialogOpen = false),
      ),
      ProfileFontDialog(
        open: _fontDialogOpen,
        currentFont: _font,
        onSelectFont: (selectedFont) => setState(() => _font = selectedFont),
        onClose: () => setState(() => _fontDialogOpen = false),
      ),
      ProfilePageStyleDialog(
        open: _pageStyleDialogOpen,
        onSaved: () => setState(() => _pageStyleSummary = AppPrefsSync.instance.pageStyleSummary),
        onClose: () => setState(() => _pageStyleDialogOpen = false),
      ),
      ProfileMemoryDialog(
        open: _memoryDialogOpen,
        onClose: () => setState(() => _memoryDialogOpen = false),
      ),
      ProfileBackupDialog(
        open: _backupDialogOpen,
        session: session,
        stats: _stats,
        onClose: () => setState(() => _backupDialogOpen = false),
      ),
      ProfileFeedbackDialog(
        open: _feedbackDialogOpen,
        onClose: () => setState(() => _feedbackDialogOpen = false),
      ),
      ProfileAboutDialog(
        open: _aboutDialogOpen,
        onClose: () => setState(() => _aboutDialogOpen = false),
      ),
      EdumaConfirmDialog(
        id: 'eduma-sign-out-dialog',
        open: _confirmSignOutOpen,
        title: 'Log Out',
        message: 'Are you sure you want to log out of Eduma?',
        confirmLabel: 'Log Out',
        destructive: true,
        onConfirm: AuthActions.signOut,
        onConfirmed: _signedOut,
        onClose: () => setState(() => _confirmSignOutOpen = false),
      ),
      EdumaConfirmDialog(
        id: 'eduma-sign-out-all-dialog',
        open: _confirmSignOutAllOpen,
        title: 'Sign out of all devices?',
        message:
            'This ends every Eduma session: your phones, computers, the web and the WhatsApp bot, this device included. '
            'You can sign back in right after.',
        confirmLabel: 'End all session',
        destructive: true,
        onConfirm: ProfileActions.signOutAllDevices,
        onConfirmed: _signedOut,
        onClose: () => setState(() => _confirmSignOutAllOpen = false),
      ),
      ProfileDeleteAccountDialog(
        open: _deleteAccountOpen,
        onClose: () => setState(() => _deleteAccountOpen = false),
        onDeleted: () => setState(() => _session = null),
      ),
    ]);
  }
}

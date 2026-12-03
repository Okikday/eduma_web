import 'dart:async';
import 'dart:convert';

import 'package:web/web.dart' as web;

import '../../features/auth/data/auth_api.dart';
import '../presentation/theme_controller.dart';

/// Persists & syncs user/device preferences matching `AppPrefs` & `PrefsSyncPod`
/// in `../eduma`: reads synchronously from `localStorage` and syncs both with
/// the shared `kickin_box` Hive store and `GET/PATCH /users/me/preferences` (`app` blob).
class AppPrefsSync {
  AppPrefsSync._();

  static final AppPrefsSync instance = AppPrefsSync._();

  static const _localBlobKey = 'eduma_app_prefs_v1';
  static const _mutedStorageKey = 'eduma.commentNotificationMuted.v1';

  // Hive keys matching `../eduma/lib/app/pods/app_prefs/app_prefs.dart`
  static const autoZoomKey = 'eduma_pref_auto_zoom';
  static const elementSheetKey = 'eduma_pref_element_sheet';
  static const checklistProgressKey = 'eduma_pref_checklist_progress';
  static const aiAutoApproveKey = 'eduma_pref_ai_auto_approve';
  static const aiAutoTranscribeKey = 'eduma_pref_ai_auto_transcribe';
  static const showPinnedPagesKey = 'eduma_pref_show_pinned_pages';
  static const quickNotePageKey = 'eduma_pref_desktop_quick_note_page';
  static const desktopSidebarCollapsedKey = 'eduma_pref_desktop_sidebar_collapsed';
  static const libraryCardStyleKey = 'eduma_pref_library_card_style';
  static const pagePaperKey = 'eduma_pref_page_paper';
  static const pageToneKey = 'eduma_pref_page_tone';
  static const pageFontKey = 'eduma_pref_page_font';
  static const blurEffectsKey = 'eduma_pref_blur_effects';
  static const pressScaleKey = 'eduma_pref_press_scale';
  static const bouncingScrollKey = 'eduma_pref_bouncing_scroll';
  static const pageTransitionsKey = 'eduma_pref_page_transitions';
  static const markdownHtmlScriptsKey = 'eduma_pref_markdown_html_scripts';

  // Synced wire keys matching `PrefsSyncCodec` in `../eduma`
  static const _wireThemeMode = 'theme.mode';
  static const _wireThemePalette = 'theme.palette';
  static const _wireUiFont = 'theme.uiFont';
  static const _wireFont = 'theme.font';
  static const _wireAutoZoom = 'editing.autoZoom';
  static const _wireElementSheet = 'editing.elementSheet';
  static const _wirePageStyle = 'editing.pageStyle';
  static const _wireChecklistProgress = 'viewing.checklistProgress';
  static const _wireLibraryCardStyle = 'viewing.libraryCardStyle';
  static const _wireAiAutoApprove = 'ai.autoApprove';
  static const _wireAiAutoTranscribe = 'ai.autoTranscribe';
  static const _wireMutedCommentTargets = 'notifications.mutedCommentTargets';

  Map<String, dynamic> _readLocal() {
    try {
      final raw = web.window.localStorage.getItem(_localBlobKey);
      if (raw != null && raw.trim().startsWith('{')) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  void _writeLocal(Map<String, dynamic> data) {
    try {
      web.window.localStorage.setItem(_localBlobKey, jsonEncode(data));
    } catch (_) {}
  }

  bool getBool(String key, {bool fallback = false}) {
    final map = _readLocal();
    final v = map[key];
    if (v is bool) return v;
    if (v is String) {
      if (v == 'true') return true;
      if (v == 'false') return false;
    }
    return fallback;
  }

  String getString(String key, {String fallback = ''}) {
    final map = _readLocal();
    final v = map[key];
    return v is String ? v : fallback;
  }

  bool get autoZoom => getBool(autoZoomKey, fallback: false);
  bool get elementSheet => getBool(elementSheetKey, fallback: false);
  bool get checklistProgress => getBool(checklistProgressKey, fallback: true);
  bool get aiAutoApprove => getBool(aiAutoApproveKey, fallback: false);
  bool get aiAutoTranscribe => getBool(aiAutoTranscribeKey, fallback: false);
  bool get showPinnedPages => getBool(showPinnedPagesKey, fallback: false);
  String get quickNotePageId => getString(quickNotePageKey);
  bool get desktopSidebarCollapsed {
    final local = _readLocal()[desktopSidebarCollapsedKey];
    if (local is bool) return local;
    try {
      return web.window.localStorage.getItem('eduma.rail.collapsed') == '1';
    } catch (_) {
      return false;
    }
  }

  String get libraryCardStyle => getString(libraryCardStyleKey, fallback: 'normal');
  String get pagePaper => getString(pagePaperKey);
  String get pageTone => getString(pageToneKey);
  String get pageFont => getString(pageFontKey);
  bool get blurEffects => getBool(blurEffectsKey, fallback: false);
  bool get pressScale => getBool(pressScaleKey, fallback: false);
  bool get bouncingScroll => getBool(bouncingScrollKey, fallback: false);
  bool get pageTransitions => getBool(pageTransitionsKey, fallback: true);
  bool get markdownHtmlScripts => getBool(markdownHtmlScriptsKey, fallback: false);

  String get pageStyleSummary {
    final parts = <String>[];
    final paperLabel = switch (pagePaper) {
      'dots' => 'Dots',
      'grid' => 'Grid',
      'graph' => 'Graph',
      'lined' => 'Lined',
      'grain' => 'Grain',
      'blank' => 'Plain',
      _ => null,
    };
    final toneLabel = switch (pageTone) {
      'app' => 'Theme',
      'light' => 'Light',
      'dark' => 'Dark',
      'paper' => 'Paper',
      'slate' => 'Slate',
      _ => null,
    };
    final fontLabel = switch (pageFont) {
      'default' => 'App default',
      'times' => 'Times New Roman',
      'georgia' => 'Georgia',
      'garamond' => 'Garamond',
      'arial' => 'Arial',
      'inter' => 'Inter',
      _ => null,
    };
    if (paperLabel != null) parts.add(paperLabel);
    if (toneLabel != null) parts.add(toneLabel);
    if (fontLabel != null) parts.add(fontLabel);
    return parts.isEmpty ? 'Automatic' : parts.join(' · ');
  }

  Set<String> readMutedCommentTargets() {
    final out = <String>{};
    try {
      final raw = web.window.localStorage.getItem(_mutedStorageKey);
      if (raw != null && raw.trim().startsWith('[')) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            final s = '$item'.trim();
            if (s.isNotEmpty) out.add(s);
          }
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> setSpaceCommentMuted(String spaceId, bool muted) async {
    final target = 'space:$spaceId';
    final next = readMutedCommentTargets();
    if (muted) {
      next.add(target);
    } else {
      next.remove(target);
    }
    try {
      web.window.localStorage.setItem(_mutedStorageKey, jsonEncode(next.toList()..sort()));
    } catch (_) {}
    await pushRemote();
  }

  bool isSpaceCommentMuted(String spaceId) => readMutedCommentTargets().contains('space:$spaceId');

  Future<void> setBool(String key, bool value, {bool syncRemote = true}) async {
    final map = _readLocal();
    map[key] = value;
    _writeLocal(map);
    if (key == desktopSidebarCollapsedKey) {
      try {
        web.window.localStorage.setItem('eduma.rail.collapsed', value ? '1' : '0');
      } catch (_) {}
    }
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(key, '$value');
    } catch (_) {}
    if (syncRemote && key != desktopSidebarCollapsedKey) {
      await pushRemote();
    }
  }

  Future<void> setString(String key, String value, {bool syncRemote = true}) async {
    final map = _readLocal();
    map[key] = value;
    _writeLocal(map);
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(key, value);
    } catch (_) {}
    if (syncRemote && key != quickNotePageKey) {
      await pushRemote();
    }
  }

  Future<void> setPageStyle({String? paper, String? tone, String? font}) async {
    final map = _readLocal();
    map[pagePaperKey] = paper ?? '';
    map[pageToneKey] = tone ?? '';
    map[pageFontKey] = font ?? '';
    _writeLocal(map);
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.putAll({
        pagePaperKey: paper ?? '',
        pageToneKey: tone ?? '',
        pageFontKey: font ?? '',
      });
    } catch (_) {}
    await pushRemote();
  }

  Future<void> pullRemote() async {
    try {
      final payload = await EdumaAuthApi.instance.getAuthenticated('/users/me/preferences');
      final app = payload['app'] ?? (payload['preferences'] is Map ? (payload['preferences'] as Map)['app'] : null);
      if (app is! Map) return;
      final values = app['values'];
      if (values is! Map) return;
      final map = _readLocal();
      if (values[_wireThemeMode] is String) {
        EdumaThemeController.applyMode('${values[_wireThemeMode]}');
      }
      if (values[_wireThemePalette] is String) {
        EdumaThemeController.applyPalette(EdumaThemePalette.fromKey('${values[_wireThemePalette]}'));
      }
      final fontKey = values[_wireUiFont] ?? values[_wireFont];
      if (fontKey is String && fontKey.isNotEmpty) {
        EdumaThemeController.applyFont(EdumaAppFont.fromKey(fontKey));
      }
      if (values[_wireAutoZoom] is bool) map[autoZoomKey] = values[_wireAutoZoom];
      if (values[_wireElementSheet] is bool) map[elementSheetKey] = values[_wireElementSheet];
      if (values[_wireChecklistProgress] is bool) map[checklistProgressKey] = values[_wireChecklistProgress];
      if (values[_wireLibraryCardStyle] is String) map[libraryCardStyleKey] = values[_wireLibraryCardStyle];
      if (values[_wireAiAutoApprove] is bool) map[aiAutoApproveKey] = values[_wireAiAutoApprove];
      if (values[_wireAiAutoTranscribe] is bool) map[aiAutoTranscribeKey] = values[_wireAiAutoTranscribe];
      if (values[_wirePageStyle] is Map) {
        final ps = values[_wirePageStyle] as Map;
        if (ps['paper'] is String) map[pagePaperKey] = ps['paper'];
        if (ps['tone'] is String) map[pageToneKey] = ps['tone'];
        if (ps['font'] is String) map[pageFontKey] = ps['font'];
      }
      if (values[_wireMutedCommentTargets] is List) {
        final list = [for (final e in values[_wireMutedCommentTargets] as List) '$e'];
        try {
          web.window.localStorage.setItem(_mutedStorageKey, jsonEncode(list));
        } catch (_) {}
      }
      _writeLocal(map);
    } catch (_) {
      // Best-effort sync; local prefs remain authoritative when offline.
    }
  }

  Future<void> pushRemote() async {
    try {
      final pageStyleMap = <String, Object?>{
        if (pagePaper.isNotEmpty) 'paper': pagePaper,
        if (pageTone.isNotEmpty) 'tone': pageTone,
        if (pageFont.isNotEmpty) 'font': pageFont,
      };
      final values = <String, Object?>{
        _wireThemeMode: EdumaThemeController.currentModeKey(),
        _wireThemePalette: EdumaThemeController.currentPalette().key,
        _wireUiFont: EdumaThemeController.currentFont().key,
        _wireFont: EdumaThemeController.currentFont().key,
        _wireAutoZoom: autoZoom,
        _wireElementSheet: elementSheet,
        if (pageStyleMap.isNotEmpty) _wirePageStyle: pageStyleMap,
        _wireChecklistProgress: checklistProgress,
        _wireLibraryCardStyle: libraryCardStyle,
        _wireAiAutoApprove: aiAutoApprove,
        _wireAiAutoTranscribe: aiAutoTranscribe,
        _wireMutedCommentTargets: readMutedCommentTargets().toList()..sort(),
      };
      await EdumaAuthApi.instance.patchAuthenticated(
        '/users/me/preferences',
        body: {
          'app': {
            'values': values,
            'updatedAt': DateTime.now().toUtc().toIso8601String(),
          },
        },
      );
    } catch (_) {
      // Best-effort sync.
    }
  }
}

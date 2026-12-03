import 'dart:async';

import 'package:web/web.dart' as web;

import '../../features/auth/data/auth_api.dart';

/// Color palettes matching `AppThemePalette` in `../eduma`.
enum EdumaThemePalette {
  eduma('eduma', 'Default · Eduma', 'The original Eduma colors', '#4b24d2', '#4968f2'),
  pink('pink', 'Pink', 'Warm rose accents and soft blush surfaces', '#ad1457', '#db2b6e'),
  monochrome('monochrome', 'Monochrome', 'A restrained palette of black, white and gray', '#343434', '#737373'),
  ocean('ocean', 'Ocean', 'Clear teal accents with cool surfaces', '#00636e', '#00818f'),
  forest('forest', 'Forest', 'Natural green accents with calm surfaces', '#0f6b35', '#158543');

  const EdumaThemePalette(this.key, this.label, this.description, this.lightHex, this.darkHex);

  final String key;
  final String label;
  final String description;
  final String lightHex;
  final String darkHex;

  static EdumaThemePalette fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final p in values) {
      if (p.key == normalized) return p;
    }
    return eduma;
  }
}

/// UI fonts matching `AppFont` in `../eduma`.
enum EdumaAppFont {
  aBeeZee('abeezee', 'ABeeZee', 'ABeeZee', 'Default font, friendly and easy to read', null),
  raleway('raleway', 'Raleway', 'Raleway', 'Elegant and airy, with every weight', null),
  agbalumo('agbalumo', 'Agbalumo', 'Agbalumo', 'Bold, bouncy and full of character', 'Agbalumo'),
  bellota('bellota', 'Bellota', 'Bellota', 'Soft and rounded with a light touch', 'Bellota:ital,wght@0,400;0,700;1,400;1,700'),
  calSans('calsans', 'Cal Sans', 'Cal Sans', 'Geometric and confident', 'Cal+Sans'),
  cause('cause', 'Cause', 'Cause', 'Clean and modern, easy on the eyes', 'Cause:wght@400..800');

  const EdumaAppFont(this.key, this.label, this.family, this.description, this.googleSpec);

  final String key;
  final String label;
  final String family;
  final String description;
  final String? googleSpec;

  static EdumaAppFont fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final f in values) {
      if (f.key == normalized) return f;
    }
    return aBeeZee;
  }
}

/// Manages the active Eduma web color theme (`Light`, `Dark`, or `System`),
/// palette (`eduma`, `pink`, `monochrome`, `ocean`, `forest`), and UI font
/// via `localStorage`, shared `kickin_box` Hive storage, and `<html>` attributes.
abstract final class EdumaThemeController {
  static const _modeStorageKey = 'eduma_theme_mode';
  static const _paletteStorageKey = 'eduma_theme_palette';
  static const _fontStorageKey = 'eduma_ui_font';
  static const _legacyFontStorageKey = 'eduma_app_font';

  static String currentModeKey() {
    try {
      final raw = web.window.localStorage.getItem(_modeStorageKey)?.trim().toLowerCase();
      return switch (raw) {
        'dark' => 'dark',
        'system' => 'system',
        _ => 'light',
      };
    } catch (_) {
      return 'light';
    }
  }

  static String currentModeLabel() => switch (currentModeKey()) {
    'dark' => 'Dark',
    'system' => 'System',
    _ => 'Light',
  };

  static EdumaThemePalette currentPalette() {
    try {
      return EdumaThemePalette.fromKey(web.window.localStorage.getItem(_paletteStorageKey));
    } catch (_) {
      return EdumaThemePalette.eduma;
    }
  }

  static EdumaAppFont currentFont() {
    try {
      return EdumaAppFont.fromKey(
        web.window.localStorage.getItem(_fontStorageKey) ??
            web.window.localStorage.getItem(_legacyFontStorageKey),
      );
    } catch (_) {
      return EdumaAppFont.aBeeZee;
    }
  }

  static bool isEffectiveDark() {
    final mode = currentModeKey();
    if (mode == 'dark') return true;
    if (mode == 'light') return false;
    try {
      return web.window.matchMedia('(prefers-color-scheme: dark)').matches;
    } catch (_) {
      return false;
    }
  }

  static void applySavedTheme() {
    applyMode(currentModeLabel(), syncHive: false);
    applyPalette(currentPalette(), syncHive: false);
    applyFont(currentFont(), syncHive: false);
  }

  static String cycleMode(String current) => switch (current) {
    'Light' => 'Dark',
    'Dark' => 'System',
    _ => 'Light',
  };

  static void applyMode(String mode, {bool syncHive = true}) {
    final normalized = switch (mode.trim().toLowerCase()) {
      'dark' => 'dark',
      'system' => 'system',
      _ => 'light',
    };
    try {
      web.window.localStorage.setItem(_modeStorageKey, normalized);
    } catch (_) {}
    final root = web.document.documentElement;
    if (root != null) {
      root.setAttribute('data-theme', normalized);
    }
    if (syncHive) unawaited(_writeHiveKey(_modeStorageKey, normalized));
  }

  static void applyPalette(EdumaThemePalette palette, {bool syncHive = true}) {
    try {
      web.window.localStorage.setItem(_paletteStorageKey, palette.key);
    } catch (_) {}
    final root = web.document.documentElement;
    if (root != null) {
      root.setAttribute('data-palette', palette.key);
    }
    if (syncHive) unawaited(_writeHiveKey(_paletteStorageKey, palette.key));
  }

  static void applyFont(EdumaAppFont font, {bool syncHive = true}) {
    try {
      web.window.localStorage.setItem(_fontStorageKey, font.key);
      web.window.localStorage.setItem(_legacyFontStorageKey, font.key);
    } catch (_) {}
    _ensureGoogleFontLoaded(font);
    final root = web.document.documentElement as web.HTMLElement?;
    if (root != null) {
      final familyValue = switch (font) {
        EdumaAppFont.aBeeZee => '"ABeeZee", "Raleway", sans-serif',
        EdumaAppFont.raleway => '"Raleway", sans-serif',
        _ => '"${font.family}", "Raleway", sans-serif',
      };
      root.style.setProperty('--eduma-font', familyValue);
      root.style.fontFamily = familyValue;
    }
    if (syncHive) {
      unawaited(_writeHiveKey(_fontStorageKey, font.key));
    }
  }

  static void _ensureGoogleFontLoaded(EdumaAppFont font) {
    final spec = font.googleSpec;
    if (spec == null || spec.isEmpty) return;
    final id = 'eduma-google-font-${font.key}';
    if (web.document.getElementById(id) != null) return;
    final link = web.document.createElement('link') as web.HTMLLinkElement;
    link.id = id;
    link.rel = 'stylesheet';
    link.href = 'https://fonts.googleapis.com/css2?family=$spec&display=swap';
    web.document.head?.append(link);
  }

  static Future<void> _writeHiveKey(String key, String value) async {
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(key, value);
    } catch (_) {}
  }
}

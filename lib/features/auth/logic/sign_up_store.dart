import 'dart:async';
import 'dart:convert';

import 'package:web/web.dart' as web;

import '../data/auth_api.dart';

typedef PendingReferral = ({String code, bool fromLink});
typedef PendingPhoto = ({String email, String dataUrl});

class SignUpDraft {
  const SignUpDraft({
    this.name = '',
    this.username = '',
    this.email = '',
    this.referralCode = '',
    this.photoDataUrl,
  });

  final String name;
  final String username;
  final String email;
  final String referralCode;
  final String? photoDataUrl;

  bool get isEmpty =>
      name.trim().isEmpty &&
      username.trim().isEmpty &&
      email.trim().isEmpty &&
      referralCode.trim().isEmpty &&
      (photoDataUrl == null || photoDataUrl!.isEmpty);

  Map<String, dynamic> toMap() => <String, dynamic>{
    if (name.isNotEmpty) 'name': name,
    if (username.isNotEmpty) 'username': username,
    if (email.isNotEmpty) 'email': email,
    if (referralCode.isNotEmpty) 'referralCode': referralCode,
    if (photoDataUrl != null && photoDataUrl!.isNotEmpty) 'photoDataUrl': photoDataUrl,
  };

  factory SignUpDraft.fromMap(Map<String, dynamic> map) {
    final photo = (map['photoDataUrl'] ?? '').toString();
    return SignUpDraft(
      name: (map['name'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      referralCode: (map['referralCode'] ?? '').toString(),
      photoDataUrl: photo.isNotEmpty ? photo : null,
    );
  }
}

/// Client-side persistence for onboarding state, legal consent, sign-up drafts,
/// referral invite codes, and staged profile photos pending first email verification.
abstract final class SignUpStore {
  static const legalTermsVersion = '2026-11-21';

  static const seenOnboardingKey = 'seenOnboardingScreens';
  static const signedInHereKey = 'auth_signed_in_here_v1';
  static const legalTermsKey = 'eduma_legal_terms_accepted';
  static const draftKey = 'sign_up_draft_v1';
  static const referralKey = 'sign_up_referral_v1';
  static const photoKey = 'sign_up_photo_v1';
  static const aboutYouDismissedKey = 'eduma_onboarding_dismissed_v1';

  static const draftLifetime = Duration(days: 14);
  static const referralLifetime = Duration(days: 30);
  static const photoLifetime = Duration(days: 14);
  static const photoRetryAfter = Duration(minutes: 1);

  static Future<bool>? _flushingPhoto;
  static DateTime? _photoFailedAt;

  // =========================================================================
  // Device flags: Onboarding, Signed-in-here, Legal Terms
  // =========================================================================

  static bool hasSeenOnboarding() => _readBool(seenOnboardingKey);

  static Future<void> markOnboardingSeen() => _writeBool(seenOnboardingKey, true);

  static bool hasSignedInHere() => _readBool(signedInHereKey);

  static Future<void> markSignedInHere() => _writeBool(signedInHereKey, true);

  static String? acceptedTermsVersion() => _readRaw(legalTermsKey);

  static bool hasAcceptedCurrentTerms() => acceptedTermsVersion() == legalTermsVersion;

  static Future<void> acceptCurrentTerms() => _writeRaw(legalTermsKey, legalTermsVersion);

  static bool hasDismissedAboutYou() => _readBool(aboutYouDismissedKey);

  static Future<void> markAboutYouDismissed() => _writeBool(aboutYouDismissedKey, true);

  static Future<void> clearAboutYouDismissed() => _remove(aboutYouDismissedKey);

  // =========================================================================
  // Sign-up draft (never persists password)
  // =========================================================================

  static SignUpDraft? readDraft() {
    final map = _readExpiringMap(draftKey, draftLifetime);
    return map == null ? null : SignUpDraft.fromMap(map);
  }

  static Future<void> saveDraft(SignUpDraft draft) =>
      draft.isEmpty ? _remove(draftKey) : _writeExpiringMap(draftKey, draft.toMap());

  static Future<void> clearDraft() => _remove(draftKey);

  // =========================================================================
  // Invite / referral code
  // =========================================================================

  static PendingReferral? readReferral() {
    final map = _readExpiringMap(referralKey, referralLifetime);
    final code = map?['code'];
    if (code is String && code.isNotEmpty) {
      return (code: code, fromLink: map?['fromLink'] == true);
    }
    return null;
  }

  static Future<void> saveReferral(String code, {required bool fromLink}) {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return _remove(referralKey);
    return _writeExpiringMap(referralKey, <String, dynamic>{
      'code': trimmed,
      'fromLink': fromLink,
    });
  }

  static Future<void> clearReferral() => _remove(referralKey);

  // =========================================================================
  // Staged profile photo & upload on first verified session
  // =========================================================================

  static PendingPhoto? readPendingPhoto() {
    final map = _readExpiringMap(photoKey, photoLifetime);
    final email = map?['email']?.toString().trim().toLowerCase() ?? '';
    final dataUrl = map?['dataUrl']?.toString() ?? map?['path']?.toString() ?? '';
    if (email.isEmpty || dataUrl.isEmpty) return null;
    return (email: email, dataUrl: dataUrl);
  }

  static Future<void> stagePendingPhoto({
    required String email,
    required String dataUrl,
  }) {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || dataUrl.isEmpty) return _remove(photoKey);
    return _writeExpiringMap(photoKey, <String, dynamic>{
      'email': normalizedEmail,
      'dataUrl': dataUrl,
    });
  }

  static Future<void> clearPendingPhoto() => _remove(photoKey);

  /// Uploads a previously staged sign-up photo once [email] is signed in.
  /// Single-flight with a 1-minute cooldown after network/server failures.
  static Future<bool> flushPendingPhoto({required String email}) {
    final running = _flushingPhoto;
    if (running != null) return running;
    final future = _flushPendingPhoto(email);
    _flushingPhoto = future;
    return future.whenComplete(() => _flushingPhoto = null);
  }

  static Future<bool> _flushPendingPhoto(String email) async {
    try {
      final pending = readPendingPhoto();
      if (pending == null) return false;
      final normalizedEmail = email.trim().toLowerCase();
      if (normalizedEmail.isEmpty || pending.email != normalizedEmail) return false;

      final failedAt = _photoFailedAt;
      if (failedAt != null && DateTime.now().difference(failedAt) < photoRetryAfter) {
        return false;
      }

      if (!pending.dataUrl.startsWith('data:')) {
        await clearPendingPhoto();
        return false;
      }
      final parsed = UriData.parse(pending.dataUrl);
      final bytes = parsed.contentAsBytes();
      if (bytes.isEmpty) {
        await clearPendingPhoto();
        return false;
      }
      final mime = parsed.mimeType.isEmpty ? 'image/jpeg' : parsed.mimeType;
      final ext = switch (mime) {
        'image/png' => 'png',
        'image/webp' => 'webp',
        'image/gif' => 'gif',
        _ => 'jpg',
      };

      await EdumaAuthApi.instance.postMultipartAuthenticated(
        '/users/me/avatar',
        fieldName: 'avatar',
        bytes: bytes,
        filename: 'avatar.$ext',
        contentType: mime,
      );
      _photoFailedAt = null;
      await clearPendingPhoto();

      try {
        final profile = await EdumaAuthApi.instance.getAuthenticated('/users/me');
        final data = profile['data'] is Map ? Map<String, dynamic>.from(profile['data'] as Map) : profile;
        final userMap = data['user'] is Map ? Map<String, dynamic>.from(data['user'] as Map) : data;
        if (userMap.isNotEmpty) {
          await EdumaAuthApi.instance.saveUpdatedUserProfile(userMap);
        }
      } catch (_) {}

      return true;
    } catch (_) {
      _photoFailedAt = DateTime.now();
      return false;
    }
  }

  // =========================================================================
  // Sync localStorage + Hive box backing helpers
  // =========================================================================

  static String? _readRaw(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static bool _readBool(String key) {
    final raw = _readRaw(key);
    return raw == 'true' || raw == '1';
  }

  static Future<void> _writeRaw(String key, String value) async {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {}
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(key, value);
    } catch (_) {}
  }

  static Future<void> _writeBool(String key, bool value) async {
    try {
      web.window.localStorage.setItem(key, value ? 'true' : 'false');
    } catch (_) {}
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(key, value);
    } catch (_) {}
  }

  static Future<void> _remove(String key) async {
    try {
      web.window.localStorage.removeItem(key);
    } catch (_) {}
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.delete(key);
    } catch (_) {}
  }

  static Map<String, dynamic>? _readExpiringMap(String key, Duration lifetime) {
    try {
      final raw = web.window.localStorage.getItem(key);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final savedAt = int.tryParse('${map['savedAt'] ?? ''}');
      if (savedAt == null) return map;
      final age = DateTime.now().millisecondsSinceEpoch - savedAt;
      if (age > lifetime.inMilliseconds) {
        unawaited(_remove(key));
        return null;
      }
      return map;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeExpiringMap(String key, Map<String, dynamic> map) async {
    final payload = jsonEncode(<String, dynamic>{
      ...map,
      'savedAt': DateTime.now().millisecondsSinceEpoch,
    });
    await _writeRaw(key, payload);
  }
}

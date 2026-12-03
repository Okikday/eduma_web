import 'dart:convert';

import 'package:web/web.dart' as web;

import '../../auth/data/auth_api.dart';
import '../../auth/logic/sign_up_store.dart';
import 'onboarding_catalog.dart';

enum LearnerSyncOutcome {
  synced,
  savedOnDevice,
  deviceOnly,
}

class LearnerCacheEntry {
  const LearnerCacheEntry({
    required this.userId,
    this.profile,
    this.pending = false,
    this.deviceOnly = false,
  });

  final String userId;
  final LearnerProfileData? profile;
  final bool pending;
  final bool deviceOnly;

  Map<String, dynamic> toMap() => {
    'userId': userId,
    if (profile != null) 'profile': profile!.toMap(),
    'pending': pending,
    'deviceOnly': deviceOnly,
  };

  factory LearnerCacheEntry.fromMap(Map<String, dynamic> map) => LearnerCacheEntry(
    userId: (map['userId'] ?? '').toString(),
    profile: map['profile'] is Map
        ? LearnerProfileData.fromMap(Map<String, dynamic>.from(map['profile'] as Map))
        : null,
    pending: map['pending'] == true,
    deviceOnly: map['deviceOnly'] == true,
  );
}

abstract final class OnboardingApi {
  static const cacheKey = 'onboarding_learner_v1';

  static LearnerCacheEntry? readCached(String userId) {
    if (userId.isEmpty) return null;
    try {
      final raw = web.window.localStorage.getItem(cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final entry = LearnerCacheEntry.fromMap(Map<String, dynamic>.from(decoded));
      return entry.userId == userId ? entry : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeCached(LearnerCacheEntry entry) async {
    try {
      web.window.localStorage.setItem(cacheKey, jsonEncode(entry.toMap()));
    } catch (_) {}
    try {
      final box = await EdumaAuthApi.instance.openSharedBox();
      await box.put(cacheKey, entry.toMap());
    } catch (_) {}
  }

  /// Resolves the learner profile from server user record or cached entry.
  static LearnerProfileData currentProfile() {
    final user = EdumaAuthApi.instance.currentSession?.user ?? const <String, dynamic>{};
    final userId = '${user['id'] ?? user['_id'] ?? EdumaAuthApi.instance.currentSession?.userId ?? ''}'.trim();
    final cached = readCached(userId)?.profile;
    final fromUser = LearnerProfileData.fromUserMap(user);
    if (fromUser != null && !fromUser.isEmpty) return fromUser;
    return cached ?? fromUser ?? LearnerProfileData.empty;
  }

  static Future<List<InstitutionData>> searchInstitutions(
    String query, {
    LearnerType? type,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return InstitutionCatalog.popular(type);
    final kinds = InstitutionCatalog.kindsFor(type);
    try {
      final response = await EdumaAuthApi.instance.getAuthenticated(
        '/institutions',
        queryParameters: {
          'q': q,
          if (kinds.isNotEmpty) 'kind': kinds.join(','),
          'limit': '20',
        },
      );
      final data = response['data'] ?? response;
      final serverList = InstitutionData.listFromRaw(data);
      if (serverList.isNotEmpty) return serverList;
    } on AuthApiException {
      // Fall back smoothly to the built-in catalog when `/institutions` isn't available yet.
    } catch (_) {}
    return InstitutionCatalog.search(q, type: type);
  }

  static Future<({LearnerSyncOutcome outcome, LearnerProfileData profile})> saveProfile(
    LearnerProfileData profile,
  ) async {
    final userId = EdumaAuthApi.instance.currentSession?.userId ?? '';
    final normalized = profile.copyWith(
      completedAt: () => profile.completedAt ?? DateTime.now().toUtc(),
    );

    try {
      final res = await EdumaAuthApi.instance.patchAuthenticated(
        '/users/me',
        body: OnboardingLogic.patchBody(normalized),
      );
      await _persistServerUser(res, fallbackProfile: normalized);
      if (userId.isNotEmpty) {
        await writeCached(LearnerCacheEntry(userId: userId, profile: normalized));
      }
      return (outcome: LearnerSyncOutcome.synced, profile: normalized);
    } on AuthApiException catch (error) {
      if (error.statusCode == 400 || error.statusCode == 422) {
        final legacy = OnboardingLogic.legacyBody(normalized);
        if (legacy.isNotEmpty) {
          try {
            final res = await EdumaAuthApi.instance.patchAuthenticated('/users/me', body: legacy);
            await _persistServerUser(res, fallbackProfile: normalized);
          } catch (_) {}
        }
        if (userId.isNotEmpty) {
          await writeCached(LearnerCacheEntry(userId: userId, profile: normalized, deviceOnly: true));
        }
        return (outcome: LearnerSyncOutcome.deviceOnly, profile: normalized);
      }
    } catch (_) {}

    if (userId.isNotEmpty) {
      await writeCached(LearnerCacheEntry(userId: userId, profile: normalized, pending: true));
    }
    return (outcome: LearnerSyncOutcome.savedOnDevice, profile: normalized);
  }

  static Future<void> dismissAboutYou() async {
    await SignUpStore.markAboutYouDismissed();
    final userId = EdumaAuthApi.instance.currentSession?.userId ?? '';
    final existing = currentProfile();
    final updated = existing.copyWith(dismissedAt: () => DateTime.now().toUtc());
    if (userId.isNotEmpty) {
      await writeCached(LearnerCacheEntry(userId: userId, profile: updated, pending: true));
    }
    try {
      final res = await EdumaAuthApi.instance.patchAuthenticated(
        '/users/me',
        body: {'onboardingDismissedAt': DateTime.now().toUtc().toIso8601String()},
      );
      await _persistServerUser(res, fallbackProfile: updated);
    } catch (_) {}
  }

  static Future<void> _persistServerUser(
    Map<String, dynamic> response, {
    required LearnerProfileData fallbackProfile,
  }) async {
    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'] as Map)
        : response;
    final user = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : (EdumaAuthApi.instance.currentSession?.user ?? <String, dynamic>{});
    final merged = <String, dynamic>{
      ...user,
      ...fallbackProfile.toPatch(),
    };
    await EdumaAuthApi.instance.saveUpdatedUserProfile(merged);
  }
}

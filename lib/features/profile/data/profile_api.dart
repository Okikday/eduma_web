import 'dart:typed_data';

import '../../auth/data/auth_api.dart';
import 'profile_models.dart';

/// Client for `/users/me`, `/users/me/stats`, and password change flow.
class ProfileApi {
  ProfileApi._();

  static final ProfileApi instance = ProfileApi._();

  final _auth = EdumaAuthApi.instance;

  Future<ProfileStats> loadStats() async {
    try {
      final payload = await _auth.getAuthenticated('/users/me/stats');
      return ProfileStats.fromMap(payload);
    } catch (_) {
      return const ProfileStats();
    }
  }

  Future<Map<String, dynamic>?> refreshMe() async {
    final payload = await _auth.getAuthenticated('/users/me');
    final rawUser = payload['user'] is Map ? Map<String, dynamic>.from(payload['user'] as Map) : payload;
    if (rawUser.isEmpty) return null;
    return _auth.saveUpdatedUserProfile(rawUser);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? username,
  }) async {
    final payload = await _auth.patchAuthenticated(
      '/users/me',
      body: {
        'name': name.trim(),
        if (username != null && username.trim().isNotEmpty) 'username': EditProfileLogic.normalizeUsername(username),
      },
    );
    final rawUser = payload['user'] is Map ? Map<String, dynamic>.from(payload['user'] as Map) : payload;
    return _auth.saveUpdatedUserProfile(rawUser);
  }

  Future<bool?> checkUsername(String username) => _auth.checkUsername(EditProfileLogic.normalizeUsername(username));

  Future<void> updatePrivacyPreferences({
    bool? allowSpaceAdds,
    bool? showPresence,
    bool? personalizationEnabled,
    String? aiPersonalityAccess,
  }) async {
    await _auth.patchAuthenticated(
      '/users/me/preferences',
      body: {
        'allowSpaceAdds': ?allowSpaceAdds,
        'showPresence': ?showPresence,
        'personalizationEnabled': ?personalizationEnabled,
        'aiPersonalityAccess': ?aiPersonalityAccess,
      },
    );
  }

  Future<void> sendPasswordResetCode(String email) => _auth.requestPasswordReset(email);

  Future<EdumaSession> resetPasswordAndSignIn({
    required String email,
    required String rawCodeOrLink,
    required String newPassword,
  }) async {
    final token = ChangePasswordLogic.tokenFrom(rawCodeOrLink) ?? rawCodeOrLink.trim();
    await _auth.resetPassword(token: token, newPassword: newPassword);
    return _auth.signIn(email: email, password: newPassword);
  }

  Future<Map<String, dynamic>> uploadAvatar({
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final payload = await _auth.postMultipartAuthenticated(
      '/users/me/avatar',
      fieldName: 'avatar',
      bytes: bytes,
      filename: filename,
      contentType: contentType.trim().isNotEmpty ? contentType.trim() : 'image/png',
    );
    final rawUser = payload['user'] is Map
        ? Map<String, dynamic>.from(payload['user'] as Map)
        : (payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : payload);
    return _auth.saveUpdatedUserProfile(rawUser);
  }

  Future<Map<String, dynamic>> updateLearnerProfile({
    String? level,
    String? fieldOfStudy,
    String? school,
  }) async {
    final payload = await _auth.patchAuthenticated(
      '/users/me',
      body: {
        if (level != null && level.trim().isNotEmpty) 'level': level.trim(),
        if (fieldOfStudy != null && fieldOfStudy.trim().isNotEmpty) 'fieldOfStudy': fieldOfStudy.trim(),
        if (school != null && school.trim().isNotEmpty) 'institution': school.trim(),
      },
    );
    final rawUser = payload['user'] is Map ? Map<String, dynamic>.from(payload['user'] as Map) : payload;
    return _auth.saveUpdatedUserProfile(rawUser);
  }

  Future<List<ProfileMemoryItem>> loadMemory() async {
    final payload = await _auth.getAuthenticated('/users/me/memory');
    final root = payload['data'] is Map ? payload['data'] as Map : payload;
    final list = root['items'] ?? root['memories'] ?? payload['items'];
    if (list is! List) return const [];
    return [
      for (final raw in list)
        if (ProfileMemoryItem.tryParse(raw) case final item?) item,
    ];
  }

  Future<ProfileMemoryItem?> createMemory({
    required ProfileMemoryCategory category,
    required String title,
    required String content,
  }) async {
    final payload = await _auth.postAuthenticated(
      '/users/me/memory',
      body: {
        'category': category.wireName,
        'title': title.trim(),
        'content': content.trim(),
      },
    );
    final root = payload['data'] is Map ? payload['data'] as Map : payload;
    return ProfileMemoryItem.tryParse(root['item'] ?? root);
  }

  Future<ProfileMemoryItem?> updateMemory(
    String id, {
    String? title,
    String? content,
    bool? pinned,
  }) async {
    final payload = await _auth.patchAuthenticated(
      '/users/me/memory/${Uri.encodeComponent(id)}',
      body: {
        if (title != null) 'title': title.trim(),
        if (content != null) 'content': content.trim(),
        'pinned': ?pinned,
      },
    );
    final root = payload['data'] is Map ? payload['data'] as Map : payload;
    return ProfileMemoryItem.tryParse(root['item'] ?? root);
  }

  Future<void> deleteMemory(String id) =>
      _auth.deleteAuthenticated('/users/me/memory/${Uri.encodeComponent(id)}');

  Future<List<ProfileMemoryItem>> updateMemoryFromPrompt(String prompt) async {
    await _auth.postAuthenticated(
      '/users/me/memory/prompt-update',
      body: {'prompt': prompt.trim()},
    );
    return loadMemory();
  }

  Future<String> exportMemoryMarkdown() async {
    final payload = await _auth.getAuthenticated('/users/me/memory/export');
    final root = payload['data'] is Map ? payload['data'] as Map : payload;
    return '${root['markdown'] ?? root['export'] ?? payload['markdown'] ?? ''}'.trim();
  }

  Future<void> importMemoryMarkdown(String markdown) => _auth.postAuthenticated(
    '/users/me/memory/import',
    body: {'markdown': markdown},
  );

  Future<void> sendFeedback({
    required String category,
    required String message,
  }) => _auth.postAuthenticated(
    '/feedback',
    body: {
      'category': category,
      'message': message.trim(),
      'platform': 'web',
    },
  );

  Future<void> signOutAllDevices() async {
    try {
      await _auth.postAuthenticated('/auth/logout-all');
    } finally {
      await _auth.signOut();
    }
  }

  Future<void> deleteAccount() async {
    await _auth.deleteAuthenticated('/users/me');
    await _auth.signOut();
  }
}

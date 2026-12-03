import 'dart:typed_data';

import '../../auth/data/auth_api.dart';
import 'library_models.dart';

/// Client for `/library/documents`, `/library/recents`, `/library/groups`,
/// `/library/collections`, `/library/progress`, `/library/reading/days`,
/// `/library/*/reviews`, and `/library/submissions`.
class LibraryApi {
  LibraryApi._();

  static final LibraryApi instance = LibraryApi._();

  final _auth = EdumaAuthApi.instance;

  Future<LibraryDocumentsPageResult> loadDocuments({
    String query = '',
    String category = '',
    String shelf = '',
    LibrarySort sort = .popular,
    int page = 1,
    int limit = 24,
  }) async {
    final cleanQuery = query.trim();
    final cleanCategory = category.trim();
    final cleanShelf = shelf.trim();
    final payload = await _auth.getAuthenticated(
      '/library/documents',
      queryParameters: {
        if (cleanQuery.isNotEmpty) ...{
          'query': cleanQuery,
          'search': cleanQuery,
          'q': cleanQuery,
        },
        if (cleanCategory.isNotEmpty) 'category': cleanCategory,
        if (cleanShelf.isNotEmpty) 'shelf': cleanShelf,
        'sort': sort.name,
        'page': '$page',
        'limit': '$limit',
      },
    );
    return LibraryCatalogLogic.parseDocumentsPage(payload, limit: limit);
  }

  Future<List<LibraryDocument>> loadRecents({int limit = 30}) async {
    try {
      final payload = await _auth.getAuthenticated(
        '/library/recents',
        queryParameters: {'limit': '$limit'},
      );
      return LibraryCatalogLogic.parseDocumentsPage(payload, limit: limit).documents;
    } catch (_) {
      return const [];
    }
  }

  Future<void> recordRecent(String documentId) async {
    if (documentId.trim().isEmpty) return;
    try {
      await _auth.putAuthenticated(
        '/library/recents/${Uri.encodeComponent(documentId)}',
      );
    } catch (_) {
      // Quietly best-effort when recents sync is unavailable.
    }
  }

  Future<void> removeRecent(String documentId) async {
    if (documentId.trim().isEmpty) return;
    await _auth.deleteAuthenticated(
      '/library/recents/${Uri.encodeComponent(documentId)}',
    );
  }

  Future<void> clearRecents() async {
    await _auth.deleteAuthenticated('/library/recents');
  }

  Future<List<LibraryGroup>> loadGroups() async {
    try {
      final payload = await _auth.getAuthenticated('/library/groups');
      return LibraryCatalogLogic.parseGroups(payload);
    } catch (_) {
      return const [];
    }
  }

  Future<LibraryGroup?> saveGroup({
    required String id,
    required String name,
    LibraryGroupTint tint = .brand,
    List<String> documentIds = const [],
  }) async {
    final payload = await _auth.putAuthenticated(
      '/library/groups/${Uri.encodeComponent(id)}',
      body: {
        'id': id,
        'name': name.trim(),
        if (tint != .brand) 'tint': tint.name,
        'documentIds': documentIds,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      },
    );
    final raw = payload['group'] ?? payload['data'] ?? payload;
    if (raw is Map<String, dynamic>) {
      return LibraryGroup.fromMap(raw);
    }
    if (raw is Map) {
      return LibraryGroup.fromMap(Map<String, dynamic>.from(raw));
    }
    return LibraryGroup(id: id, name: name.trim(), tint: tint, documentIds: documentIds);
  }

  Future<void> deleteGroup(String groupId) async {
    await _auth.deleteAuthenticated('/library/groups/${Uri.encodeComponent(groupId)}');
  }

  Future<List<LibraryCollection>> loadCollections() async {
    try {
      final payload = await _auth.getAuthenticated('/library/collections');
      return LibraryCatalogLogic.parseCollections(payload);
    } catch (_) {
      return const [];
    }
  }

  Future<List<LibraryCollection>> loadSavedCollections() async {
    try {
      final payload = await _auth.getAuthenticated('/library/collections/saved');
      return [
        for (final c in LibraryCatalogLogic.parseCollections(payload)) c.copyWith(isSaved: true),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<LibraryCollectionDetail?> loadCollectionDetail(String collectionId) async {
    final payload = await _auth.getAuthenticated(
      '/library/collections/${Uri.encodeComponent(collectionId)}',
    );
    return LibraryCollectionDetail.fromPayload(payload);
  }

  Future<void> saveCollection(String collectionId) async {
    await _auth.putAuthenticated(
      '/library/collections/${Uri.encodeComponent(collectionId)}/save',
    );
  }

  Future<void> unsaveCollection(String collectionId) async {
    await _auth.deleteAuthenticated(
      '/library/collections/${Uri.encodeComponent(collectionId)}/save',
    );
  }

  Future<Map<String, LibraryProgress>> loadProgress() async {
    try {
      final payload = await _auth.getAuthenticated('/library/progress');
      return LibraryProgress.mapFromPayload(payload);
    } catch (_) {
      return const {};
    }
  }

  Future<LibraryProgress?> saveProgress(
    String documentId, {
    int? page,
    int? totalPages,
    double? percent,
    int readingSecondsDelta = 0,
  }) async {
    if (documentId.trim().isEmpty) return null;
    try {
      final payload = await _auth.putAuthenticated(
        '/library/progress/${Uri.encodeComponent(documentId)}',
        body: {
          if (page != null && page > 0) 'page': page,
          if (totalPages != null && totalPages > 0) 'totalPages': totalPages,
          if (percent != null) 'percent': percent,
          if (readingSecondsDelta > 0) 'readingSecondsDelta': readingSecondsDelta,
        },
      );
      final raw = payload['progress'] ?? payload['data'] ?? payload;
      if (raw is Map) {
        return LibraryProgress.fromMap(Map<String, dynamic>.from(raw), fallbackId: documentId);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<LibraryReadingDay>> loadReadingDays({String? since}) async {
    try {
      final payload = await _auth.getAuthenticated(
        '/library/reading/days',
        queryParameters: {
          if (since != null && since.trim().isNotEmpty) 'since': since.trim(),
        },
      );
      return LibraryReadingDay.listFromPayload(payload);
    } catch (_) {
      return const [];
    }
  }

  Future<LibraryReviewSummary> loadDocumentReviews(String documentId) async {
    try {
      final payload = await _auth.getAuthenticated(
        '/library/documents/${Uri.encodeComponent(documentId)}/reviews/summary',
      );
      return LibraryReviewSummary.fromPayload(payload);
    } catch (_) {
      return const LibraryReviewSummary();
    }
  }

  Future<LibraryReviewSummary> rateDocument(String documentId, int rating) async {
    final payload = await _auth.postAuthenticated(
      '/library/documents/${Uri.encodeComponent(documentId)}/reviews',
      body: {'rating': rating},
    );
    return LibraryReviewSummary.fromPayload(payload, fallbackMyRating: rating);
  }

  Future<LibraryReviewSummary> loadCollectionReviews(String collectionId) async {
    try {
      final payload = await _auth.getAuthenticated(
        '/library/collections/${Uri.encodeComponent(collectionId)}/reviews/summary',
      );
      return LibraryReviewSummary.fromPayload(payload);
    } catch (_) {
      return const LibraryReviewSummary();
    }
  }

  Future<LibraryReviewSummary> rateCollection(String collectionId, int rating) async {
    final payload = await _auth.postAuthenticated(
      '/library/collections/${Uri.encodeComponent(collectionId)}/reviews',
      body: {'rating': rating},
    );
    return LibraryReviewSummary.fromPayload(payload, fallbackMyRating: rating);
  }

  Future<List<LibrarySubmission>> loadMySubmissions() async {
    final payload = await _auth.getAuthenticated(
      '/library/submissions',
      queryParameters: const {'mine': '1'},
    );
    return LibrarySubmission.listFromPayload(payload);
  }

  Future<LibrarySubmission> submitBook({
    required String title,
    String? description,
    String? category,
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final mimeStr = contentType.trim().isNotEmpty ? contentType.trim() : 'application/pdf';
    final uploadRes = await _auth.postMultipartAuthenticated(
      '/uploads',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      contentType: mimeStr,
    );
    final uploadedFile = uploadRes['file'] is Map
        ? Map<String, dynamic>.from(uploadRes['file'] as Map)
        : (uploadRes['data'] is Map ? Map<String, dynamic>.from(uploadRes['data'] as Map) : uploadRes);

    final clientRef = 'web_${DateTime.now().millisecondsSinceEpoch}';
    final payload = await _auth.postAuthenticated(
      '/library/submissions',
      body: {
        'clientRef': clientRef,
        'title': title.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        if (category != null && category.trim().isNotEmpty) 'category': category.trim(),
        'file': uploadedFile,
      },
    );
    final raw = payload['submission'] ?? payload['data'] ?? payload;
    if (raw is Map) {
      return LibrarySubmission.fromMap(Map<String, dynamic>.from(raw));
    }
    return LibrarySubmission(
      id: clientRef,
      status: 'pending',
      title: title.trim(),
      createdAt: DateTime.now(),
    );
  }

  Future<void> withdrawSubmission(String submissionId) async {
    await _auth.deleteAuthenticated(
      '/library/submissions/${Uri.encodeComponent(submissionId)}',
    );
  }
}

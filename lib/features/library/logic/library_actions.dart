import 'dart:typed_data';

import '../data/library_api.dart';
import '../data/library_models.dart';

export '../data/library_models.dart';

abstract final class LibraryActions {
  static final _api = LibraryApi.instance;

  static Future<LibraryDocumentsPageResult> loadDocuments({
    String query = '',
    String category = '',
    String shelf = '',
    LibrarySort sort = .popular,
    int page = 1,
    int limit = 24,
  }) => _api.loadDocuments(
    query: query,
    category: category,
    shelf: shelf,
    sort: sort,
    page: page,
    limit: limit,
  );

  static Future<List<LibraryDocument>> loadRecents({int limit = 30}) => _api.loadRecents(limit: limit);

  static Future<void> recordRecent(String documentId) => _api.recordRecent(documentId);

  static Future<void> removeRecent(String documentId) => _api.removeRecent(documentId);

  static Future<void> clearRecents() => _api.clearRecents();

  static Future<List<LibraryGroup>> loadGroups() => _api.loadGroups();

  static Future<LibraryGroup?> saveGroup({
    required String id,
    required String name,
    LibraryGroupTint tint = .brand,
    List<String> documentIds = const [],
  }) => _api.saveGroup(id: id, name: name, tint: tint, documentIds: documentIds);

  static Future<void> deleteGroup(String groupId) => _api.deleteGroup(groupId);

  static Future<List<LibraryCollection>> loadCollections() => _api.loadCollections();

  static Future<List<LibraryCollection>> loadSavedCollections() => _api.loadSavedCollections();

  static Future<LibraryCollectionDetail?> loadCollectionDetail(String collectionId) =>
      _api.loadCollectionDetail(collectionId);

  static Future<void> saveCollection(String collectionId) => _api.saveCollection(collectionId);

  static Future<void> unsaveCollection(String collectionId) => _api.unsaveCollection(collectionId);

  static Future<Map<String, LibraryProgress>> loadProgress() => _api.loadProgress();

  static Future<LibraryProgress?> saveProgress(
    String documentId, {
    int? page,
    int? totalPages,
    double? percent,
    int readingSecondsDelta = 0,
  }) => _api.saveProgress(
    documentId,
    page: page,
    totalPages: totalPages,
    percent: percent,
    readingSecondsDelta: readingSecondsDelta,
  );

  static Future<List<LibraryReadingDay>> loadReadingDays({String? since}) =>
      _api.loadReadingDays(since: since);

  static Future<LibraryReviewSummary> loadDocumentReviews(String documentId) =>
      _api.loadDocumentReviews(documentId);

  static Future<LibraryReviewSummary> rateDocument(String documentId, int rating) =>
      _api.rateDocument(documentId, rating);

  static Future<LibraryReviewSummary> loadCollectionReviews(String collectionId) =>
      _api.loadCollectionReviews(collectionId);

  static Future<LibraryReviewSummary> rateCollection(String collectionId, int rating) =>
      _api.rateCollection(collectionId, rating);

  static Future<List<LibrarySubmission>> loadMySubmissions() => _api.loadMySubmissions();

  static Future<LibrarySubmission> submitBook({
    required String title,
    String? description,
    String? category,
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) => _api.submitBook(
    title: title,
    description: description,
    category: category,
    bytes: bytes,
    filename: filename,
    contentType: contentType,
  );

  static Future<void> withdrawSubmission(String submissionId) =>
      _api.withdrawSubmission(submissionId);
}

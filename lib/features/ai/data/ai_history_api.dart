import '../../auth/data/auth_api.dart';
import 'ai_history_models.dart';

class AiHistoryApi {
  AiHistoryApi._();

  static final instance = AiHistoryApi._();
  final EdumaAuthApi _authApi = EdumaAuthApi.instance;

  Future<AiHistoryPageResult> listHistory({
    int limit = 50,
    int page = 1,
    String? cursor,
    bool includeConversation = false,
  }) async {
    final payload = await _authApi.getAuthenticated(
      '/ai/history',
      queryParameters: {
        'limit': '$limit',
        'page': '$page',
        'includeConversation': includeConversation ? 'true' : 'false',
        if (cursor != null && cursor.trim().isNotEmpty) 'cursor': cursor.trim(),
      },
    );
    Object? rawList =
        payload['items'] ??
        payload['history'] ??
        payload['conversations'] ??
        payload['data'];
    Object? metaContainer = payload;
    if (rawList is Map) {
      metaContainer = rawList;
      rawList =
          rawList['items'] ??
          rawList['history'] ??
          rawList['conversations'] ??
          rawList['data'];
    }
    final items = rawList is List
        ? [
            for (final item in rawList)
              if (AiHistoryEntry.tryParse(item) case final parsed?) parsed,
          ]
        : <AiHistoryEntry>[];
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    final pagination = payload['pagination'] is Map
        ? payload['pagination'] as Map
        : (metaContainer is Map && metaContainer['pagination'] is Map
              ? metaContainer['pagination'] as Map
              : null);
    String? nextCursor;
    final rawCursor = payload['nextCursor'] ?? pagination?['nextCursor'] ?? (metaContainer is Map ? metaContainer['nextCursor'] : null);
    if (rawCursor != null && '$rawCursor'.trim().isNotEmpty && '$rawCursor'.trim() != 'null') {
      nextCursor = '$rawCursor'.trim();
    }
    var hasMore = nextCursor != null || items.length >= limit;
    if (pagination != null) {
      if (pagination['hasMore'] is bool) {
        hasMore = pagination['hasMore'] as bool;
      } else if (pagination['totalPages'] is num && pagination['page'] is num) {
        hasMore = (pagination['page'] as num) < (pagination['totalPages'] as num);
      }
    }

    return AiHistoryPageResult(
      items: items,
      hasMore: hasMore,
      nextCursor: nextCursor,
    );
  }

  Future<AiHistoryEntry?> getConversation(String id) async {
    final payload = await _authApi.getAuthenticated(
      '/ai/history/${Uri.encodeComponent(id)}',
    );
    return AiHistoryEntry.tryParse(payload['item'] ?? payload['data'] ?? payload);
  }

  Future<AiHistoryEntry?> putHistoryItem(
    String id,
    Map<String, dynamic> body,
  ) async {
    final payload = await _authApi.putAuthenticated(
      '/ai/history/${Uri.encodeComponent(id)}',
      body: body,
    );
    return AiHistoryEntry.tryParse(payload['item'] ?? payload['data'] ?? payload);
  }

  Future<void> deleteConversation(String id) => _authApi.deleteAuthenticated(
    '/ai/history/${Uri.encodeComponent(id)}',
  );

  /// Calls `POST /ai/study/grade` and falls back to deterministic local scoring
  /// if the server returns 404/405/501 or is unavailable.
  Future<AiStudyGradeResult> gradeWrittenAnswer({
    required String question,
    required String expected,
    required String answer,
    List<String> keyPoints = const [],
    String? setId,
    String? questionId,
    String? spaceId,
    String? pageId,
  }) async {
    try {
      final payload = await _authApi.postAuthenticated(
        '/ai/study/grade',
        body: {
          'kind': 'written',
          'question': question,
          'expected': expected,
          if (keyPoints.isNotEmpty) 'keyPoints': keyPoints,
          'answer': answer,
          if (setId != null && setId.isNotEmpty) 'setId': setId,
          if (questionId != null && questionId.isNotEmpty) 'questionId': questionId,
          if (spaceId != null && spaceId.isNotEmpty) 'spaceId': spaceId,
          if (pageId != null && pageId.isNotEmpty) 'pageId': pageId,
        },
      );
      return AiStudyGradeResult.fromPayload(payload, fallbackModelAnswer: expected);
    } on AuthApiException catch (err) {
      if (err.statusCode == 404 || err.statusCode == 405 || err.statusCode == 501 || err.statusCode == 0) {
        return AiStudyGradeLogic.gradeLocally(
          answer: answer,
          expected: expected,
          keyPoints: keyPoints,
        );
      }
      rethrow;
    } catch (_) {
      return AiStudyGradeLogic.gradeLocally(
        answer: answer,
        expected: expected,
        keyPoints: keyPoints,
      );
    }
  }
}

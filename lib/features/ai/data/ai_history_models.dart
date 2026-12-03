import 'dart:math';

enum AiHistoryKind {
  chat,
  quiz,
  flashcards,
  written;

  bool get isStudy => this != chat;

  String? get badgeLabel => switch (this) {
    chat => null,
    quiz => 'Quiz',
    flashcards => 'Flashcards',
    written => 'Short answer',
  };

  static AiHistoryKind fromApi(Object? raw) {
    final s = '${raw ?? ''}'.trim().toLowerCase();
    return switch (s) {
      'quiz' => quiz,
      'flashcards' => flashcards,
      'written' => written,
      _ => chat,
    };
  }
}

class AiHistorySource {
  const AiHistorySource({
    required this.type,
    this.spaceId,
    this.spaceTitle,
    this.pageId,
    this.pageTitle,
    this.pageType,
    this.thumbnailUrl,
    this.documentId,
    this.documentTitle,
  });

  final String type;
  final String? spaceId;
  final String? spaceTitle;
  final String? pageId;
  final String? pageTitle;
  final String? pageType;
  final String? thumbnailUrl;
  final String? documentId;
  final String? documentTitle;

  bool get isCanvas {
    final t = (pageType ?? type).toLowerCase();
    return t.contains('canvas') || t.contains('dynamic');
  }

  String get groupKey {
    if (spaceId != null && spaceId!.isNotEmpty) return 'space:$spaceId';
    if (documentId != null && documentId!.isNotEmpty) return 'doc:$documentId';
    return 'general';
  }

  String get groupTitle {
    if (spaceTitle != null && spaceTitle!.isNotEmpty) return spaceTitle!;
    if (documentTitle != null && documentTitle!.isNotEmpty) return documentTitle!;
    return 'General & other';
  }

  factory AiHistorySource.fromMap(Object? raw) {
    if (raw is! Map) return const AiHistorySource(type: 'general');
    return AiHistorySource(
      type: _opt(raw['type']) ?? 'general',
      spaceId: _opt(raw['spaceId']),
      spaceTitle: _opt(raw['spaceTitle'] ?? raw['spaceName']),
      pageId: _opt(raw['pageId']),
      pageTitle: _opt(raw['pageTitle']),
      pageType: _opt(raw['pageType']),
      thumbnailUrl: _opt(raw['thumbnailUrl'] ?? raw['coverUrl']),
      documentId: _opt(raw['documentId']),
      documentTitle: _opt(raw['documentTitle']),
    );
  }
}

class AiHistoryMessage {
  const AiHistoryMessage({
    required this.isUser,
    required this.content,
    this.createdAt,
  });

  final bool isUser;
  final String content;
  final DateTime? createdAt;

  static AiHistoryMessage? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final content = '${raw['content'] ?? raw['text'] ?? ''}'.trim();
    if (content.isEmpty) return null;
    final role = '${raw['role'] ?? (raw['isUser'] == true ? 'user' : 'assistant')}'
        .toLowerCase();
    return AiHistoryMessage(
      isUser: role == 'user' || raw['isUser'] == true,
      content: content,
      createdAt: _parseTime(raw['createdAt'] ?? raw['timestamp']),
    );
  }
}

class AiStudyQuestion {
  const AiStudyQuestion({
    required this.prompt,
    this.id,
    this.options = const [],
    this.answer,
    this.explanation,
    this.keyPoints = const [],
  });

  final String prompt;
  final String? id;
  final List<String> options;
  final String? answer;
  final String? explanation;
  final List<String> keyPoints;

  static AiStudyQuestion? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final prompt = '${raw['question'] ?? raw['prompt'] ?? raw['front'] ?? ''}'.trim();
    if (prompt.isEmpty) return null;
    final rawOpts = raw['options'] ?? raw['choices'];
    final opts = [
      if (rawOpts is List)
        for (final opt in rawOpts)
          if ('$opt'.trim().isNotEmpty) '$opt'.trim(),
    ];
    final correctIdx = raw['correctIndex'];
    String? answer = _opt(raw['answer'] ?? raw['back'] ?? raw['correctAnswer'] ?? raw['expected']);
    if (answer == null &&
        correctIdx is num &&
        correctIdx.toInt() >= 0 &&
        correctIdx.toInt() < opts.length) {
      answer = opts[correctIdx.toInt()];
    }
    final rawKeyPoints = raw['keyPoints'] ?? raw['rubric'];
    final keyPoints = [
      if (rawKeyPoints is List)
        for (final kp in rawKeyPoints)
          if ('$kp'.trim().isNotEmpty) '$kp'.trim(),
    ];
    return AiStudyQuestion(
      id: _opt(raw['id'] ?? raw['_id'] ?? raw['questionId']),
      prompt: prompt,
      options: opts,
      answer: answer,
      explanation: _opt(raw['explanation']),
      keyPoints: keyPoints,
    );
  }
}

class AiHistoryPageResult {
  const AiHistoryPageResult({
    required this.items,
    required this.hasMore,
    this.nextCursor,
  });

  final List<AiHistoryEntry> items;
  final bool hasMore;
  final String? nextCursor;
}

class AiStudyGradeResult {
  const AiStudyGradeResult({
    required this.verdict,
    required this.score,
    required this.feedback,
    required this.modelAnswer,
    this.covered = const [],
    this.missing = const [],
  });

  final String verdict;
  final int score;
  final String feedback;
  final String modelAnswer;
  final List<String> covered;
  final List<String> missing;

  bool get isCorrect => verdict == 'correct' || score >= 75;

  factory AiStudyGradeResult.fromPayload(
    Map<String, dynamic> payload, {
    required String fallbackModelAnswer,
  }) {
    final root = payload['data'] is Map ? Map<String, dynamic>.from(payload['data'] as Map) : payload;
    final rawScore = root['score'];
    final parsedScore = rawScore is num ? rawScore.round().clamp(0, 100) : (int.tryParse('$rawScore') ?? 50);
    return AiStudyGradeResult(
      verdict: '${root['verdict'] ?? (parsedScore >= 75 ? 'correct' : 'partial')}'.trim().toLowerCase(),
      score: parsedScore,
      feedback: _opt(root['feedback']) ?? 'Answer checked.',
      modelAnswer: _opt(root['modelAnswer']) ?? fallbackModelAnswer,
      covered: [
        if (root['covered'] is List)
          for (final item in root['covered'] as List)
            if ('$item'.trim().isNotEmpty) '$item'.trim(),
      ],
      missing: [
        if (root['missing'] is List)
          for (final item in root['missing'] as List)
            if ('$item'.trim().isNotEmpty) '$item'.trim(),
      ],
    );
  }
}

class AiHistoryEntry {
  const AiHistoryEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.source,
    required this.updatedAt,
    this.createdAt,
    this.preview = '',
    this.isPreviewFromUser = false,
    this.messages = const [],
    this.questions = const [],
    this.statsLabel,
    this.deleted = false,
  });

  final String id;
  final AiHistoryKind kind;
  final String title;
  final AiHistorySource source;
  final DateTime updatedAt;
  final DateTime? createdAt;
  final String preview;
  final bool isPreviewFromUser;
  final List<AiHistoryMessage> messages;
  final List<AiStudyQuestion> questions;
  final String? statsLabel;
  final bool deleted;

  AiHistoryEntry copyWith({
    String? title,
    List<AiHistoryMessage>? messages,
    List<AiStudyQuestion>? questions,
  }) => AiHistoryEntry(
    id: id,
    kind: kind,
    title: title ?? this.title,
    source: source,
    updatedAt: updatedAt,
    createdAt: createdAt,
    preview: preview,
    isPreviewFromUser: isPreviewFromUser,
    messages: messages ?? this.messages,
    questions: questions ?? this.questions,
    statsLabel: statsLabel,
    deleted: deleted,
  );

  String get displayTitle {
    final t = title.trim();
    if (t.isNotEmpty) return t;
    if (messages.isNotEmpty) {
      final first = messages.first.content.replaceAll('\n', ' ').trim();
      return first.length <= 54 ? first : '${first.substring(0, 52)}…';
    }
    return switch (kind) {
      .chat => 'Assistant chat',
      .quiz => 'Practice quiz',
      .flashcards => 'Flashcard deck',
      .written => 'Short answers',
    };
  }

  String get breadcrumbLabel {
    final parts = <String>[
      if (kind.badgeLabel case final label?) label,
      if (source.pageTitle case final p?) p,
      if (source.spaceTitle case final s?) s
      else if (source.documentTitle case final d?) d,
    ];
    return parts.join(' › ');
  }

  static AiHistoryEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id =
        '${raw['clientId'] ?? raw['localId'] ?? raw['id'] ?? raw['_id'] ?? ''}'
            .trim();
    if (id.isEmpty) return null;

    final deleted = raw['deleted'] == true || raw['deletedAt'] != null;
    if (deleted) return null;

    final nested = raw['conversation'] ?? raw['data'] ?? raw['payload'];
    final conv = nested is Map
        ? Map<String, dynamic>.from(nested)
        : Map<String, dynamic>.from(raw);

    final updatedAt =
        _parseTime(raw['updatedAt'] ?? conv['updatedAt'] ?? raw['createdAt']) ??
        DateTime.now();

    final rawMessages = conv['messages'] ?? raw['messages'];
    final messages = [
      if (rawMessages is List)
        for (final m in rawMessages)
          if (AiHistoryMessage.tryParse(m) case final parsed?) parsed,
    ];

    final studySet = conv['set'] ?? raw['set'];
    final questions = _parseQuestions(studySet);
    final kind = AiHistoryKind.fromApi(raw['kind'] ?? conv['kind']);

    String preview = _opt(raw['preview'] ?? conv['preview']) ?? '';
    var isPreviewFromUser = raw['isPreviewFromUser'] == true;
    if (preview.isEmpty && messages.isNotEmpty) {
      preview = messages.last.content.replaceAll(RegExp(r'\s+'), ' ').trim();
      isPreviewFromUser = messages.last.isUser;
    }

    String? statsLabel = _opt(raw['stats'] ?? conv['stats']);
    if (statsLabel == null && questions.isNotEmpty) {
      statsLabel =
          '${questions.length} ${kind == .flashcards ? 'cards' : 'questions'}';
    }

    return AiHistoryEntry(
      id: id,
      kind: kind,
      title: '${raw['title'] ?? conv['title'] ?? ''}'.trim(),
      source: AiHistorySource.fromMap(conv['source'] ?? raw['source']),
      updatedAt: updatedAt,
      createdAt: _parseTime(raw['createdAt'] ?? conv['createdAt']),
      preview: preview,
      isPreviewFromUser: isPreviewFromUser,
      messages: messages,
      questions: questions,
      statsLabel: statsLabel,
      deleted: deleted,
    );
  }
}

class AiHistoryGroup {
  const AiHistoryGroup({
    required this.key,
    required this.title,
    required this.entries,
  });

  final String key;
  final String title;
  final List<AiHistoryEntry> entries;

  DateTime get updatedAt => entries.first.updatedAt;

  String get countsLabel {
    final chats = entries.where((e) => e.kind == .chat).length;
    final quizzes = entries.where((e) => e.kind == .quiz).length;
    final decks = entries.where((e) => e.kind == .flashcards).length;
    final written = entries.where((e) => e.kind == .written).length;
    final parts = [
      if (chats > 0) '$chats ${chats == 1 ? 'chat' : 'chats'}',
      if (quizzes > 0) '$quizzes ${quizzes == 1 ? 'quiz' : 'quizzes'}',
      if (decks > 0) '$decks ${decks == 1 ? 'deck' : 'decks'}',
      if (written > 0) '$written written',
    ];
    return parts.isEmpty ? '${entries.length} items' : parts.join(' · ');
  }
}

String aiRelativeTimeLabel(DateTime time) {
  final diff = DateTime.now().difference(time.toLocal());
  if (diff.inMinutes < 2) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final local = time.toLocal();
  return '${months[local.month - 1]} ${local.day}';
}

List<AiStudyQuestion> _parseQuestions(Object? rawSet) {
  if (rawSet is! Map) return const [];
  final list = rawSet['questions'] ?? rawSet['cards'] ?? rawSet['items'];
  if (list is! List) return const [];
  return [
    for (final q in list)
      if (AiStudyQuestion.tryParse(q) case final parsed?) parsed,
  ];
}

String? _opt(Object? raw) {
  final s = raw?.toString().trim() ?? '';
  return s.isEmpty || s == 'null' ? null : s;
}

DateTime? _parseTime(Object? raw) => switch (raw) {
  num ms => DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true),
  String s => DateTime.tryParse(s),
  _ => null,
};

abstract final class AiStudyGradeLogic {
  static AiStudyGradeResult gradeLocally({
    required String answer,
    required String expected,
    List<String> keyPoints = const [],
  }) {
    final normalizedAnswer = _normalize(answer);
    if (normalizedAnswer.isEmpty) {
      return AiStudyGradeResult(
        verdict: 'needs_work',
        score: 0,
        feedback: 'Write an answer first, then check it against the model answer.',
        modelAnswer: expected,
        missing: keyPoints,
      );
    }

    final covered = <String>[];
    final missing = <String>[];

    if (keyPoints.isNotEmpty) {
      for (final point in keyPoints) {
        final tokens = _significantTokens(point);
        if (tokens.isEmpty) continue;
        final hits = tokens.where(normalizedAnswer.contains).length;
        if (hits >= max(1, (tokens.length * 0.5).ceil())) {
          covered.add(point);
        } else {
          missing.add(point);
        }
      }
    } else {
      final expectedTokens = _significantTokens(expected);
      final answerTokens = _significantTokens(answer).toSet();
      final matched = expectedTokens.where(answerTokens.contains).length;
      final pct = expectedTokens.isEmpty ? 50 : ((matched / expectedTokens.length) * 100).round();
      final score = pct.clamp(0, 100);
      final verdict = score >= 75 ? 'correct' : (score >= 40 ? 'partial' : 'needs_work');
      return AiStudyGradeResult(
        verdict: verdict,
        score: score,
        feedback: switch (verdict) {
          'correct' => 'Solid answer! You captured the core concepts.',
          'partial' => 'Good start, though a few key details from the model answer are missing.',
          _ => 'Compare your response with the model answer below and try again.',
        },
        modelAnswer: expected,
      );
    }

    final total = covered.length + missing.length;
    final score = total == 0 ? 50 : ((covered.length / total) * 100).round().clamp(0, 100);
    final verdict = score >= 75 ? 'correct' : (score >= 40 ? 'partial' : 'needs_work');
    return AiStudyGradeResult(
      verdict: verdict,
      score: score,
      feedback: switch (verdict) {
        'correct' => 'Strong answer covering all key points.',
        'partial' => 'You covered ${covered.length} of $total key points.',
        _ => 'Review the missing points below and compare with the model answer.',
      },
      modelAnswer: expected,
      covered: covered,
      missing: missing,
    );
  }

  static String _normalize(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').trim();

  static const _stopWords = {'the', 'and', 'for', 'are', 'but', 'not', 'you', 'all', 'can', 'her', 'was', 'one', 'our', 'out', 'has', 'had', 'its', 'with', 'that', 'this', 'from'};

  static List<String> _significantTokens(String s) => [
    for (final word in _normalize(s).split(RegExp(r'\s+')))
      if (word.length >= 3 && !_stopWords.contains(word)) word,
  ];
}

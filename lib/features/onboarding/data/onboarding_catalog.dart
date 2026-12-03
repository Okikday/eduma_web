enum LearnerType {
  secondary('secondary_school', 'Secondary school student', 'JSS or SS'),
  undergraduate('undergraduate', 'Undergraduate', 'University, polytechnic or college'),
  postgraduate('postgraduate', "Postgraduate (Master's)", "PGD or Master's"),
  phd('phd', 'PhD / researcher', 'Doctoral study or research'),
  teacher('teacher', 'Teacher / lecturer', 'I teach a class or tutor'),
  selfLearner('self_learner', 'Self-learner', 'Learning on my own'),
  other('other', 'Something else', 'None of these fit');

  const LearnerType(this.value, this.label, this.blurb);

  final String value;
  final String label;
  final String blurb;

  bool get isStudent => switch (this) {
    secondary || undergraduate || postgraduate || phd => true,
    _ => false,
  };

  static LearnerType? from(Object? raw) {
    final s = raw?.toString().trim().toLowerCase() ?? '';
    if (s.isEmpty) return null;
    for (final t in values) {
      if (t.value == s || t.name.toLowerCase() == s) return t;
    }
    return null;
  }
}

enum OnboardingStep {
  role('You'),
  school('School'),
  level('Level'),
  field('Field of study'),
  goals('Goals'),
  done('Done');

  const OnboardingStep(this.label);

  final String label;
}

class OnboardingOption {
  const OnboardingOption(this.code, this.label, {this.blurb});

  final String code;
  final String label;
  final String? blurb;
}

class OnboardingOptionGroup {
  const OnboardingOptionGroup(this.options, {this.title});

  final String? title;
  final List<OnboardingOption> options;
}

class InstitutionData {
  const InstitutionData({
    this.id,
    required this.name,
    this.shortName,
    this.location,
    this.kind,
    this.country,
  });

  final String? id;
  final String name;
  final String? shortName;
  final String? location;
  final String? kind;
  final String? country;

  bool get isCustom => id == null || id!.isEmpty;

  static InstitutionData? fromRaw(Object? raw) {
    if (raw is String) {
      return raw.trim().isEmpty ? null : InstitutionData(name: raw.trim());
    }
    if (raw is! Map) return null;
    final name = (raw['name'] ?? raw['title'] ?? '').toString().trim();
    if (name.isEmpty) return null;
    final id = _text(raw['_id'] ?? raw['id']);
    final place = [?_text(raw['city']), ?_text(raw['state'])];
    return InstitutionData(
      id: id,
      name: name,
      shortName: _text(raw['shortName'] ?? raw['abbreviation'] ?? raw['acronym']),
      location: _text(raw['location']) ?? (place.isEmpty ? null : place.join(', ')),
      kind: _text(raw['kind'] ?? raw['type']),
      country: _text(raw['country']),
    );
  }

  static List<InstitutionData> listFromRaw(Object? raw) {
    final list = raw is Map
        ? (raw['institutions'] ?? raw['items'] ?? raw['results'] ?? raw['data'])
        : raw;
    if (list is! List) return const [];
    return [for (final e in list) ?InstitutionData.fromRaw(e)];
  }

  Map<String, dynamic> toMap() => {
    if (id != null && id!.isNotEmpty) 'id': id,
    'name': name,
    if (shortName != null && shortName!.isNotEmpty) 'shortName': shortName,
    if (location != null && location!.isNotEmpty) 'location': location,
    if (kind != null && kind!.isNotEmpty) 'kind': kind,
    if (country != null && country!.isNotEmpty) 'country': country,
  };

  @override
  bool operator ==(Object other) =>
      other is InstitutionData &&
      other.id == id &&
      other.name.toLowerCase() == name.toLowerCase();

  @override
  int get hashCode => Object.hash(id, name.toLowerCase());

  static String? _text(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }
}

class LearnerProfileData {
  const LearnerProfileData({
    this.learnerType,
    this.institution,
    this.level,
    this.fieldOfStudy,
    this.goals = const [],
    this.completedAt,
    this.dismissedAt,
  });

  final LearnerType? learnerType;
  final InstitutionData? institution;
  final String? level;
  final String? fieldOfStudy;
  final List<String> goals;
  final DateTime? completedAt;
  final DateTime? dismissedAt;

  static const empty = LearnerProfileData();

  bool get isEmpty =>
      learnerType == null &&
      institution == null &&
      level == null &&
      fieldOfStudy == null &&
      goals.isEmpty;

  bool get isSettled => learnerType != null || completedAt != null || dismissedAt != null;

  static LearnerProfileData? fromUserMap(Map<String, dynamic> user) {
    final nested = user['learnerProfile'] ?? user['onboarding'];
    final src = nested is Map
        ? <String, dynamic>{...user, ...Map<String, dynamic>.from(nested)}
        : user;
    final p = LearnerProfileData.fromMap(src);
    return p.isEmpty && p.completedAt == null && p.dismissedAt == null ? null : p;
  }

  factory LearnerProfileData.fromMap(Map<String, dynamic> map) {
    final goals = map['goals'];
    return LearnerProfileData(
      learnerType: LearnerType.from(map['learnerType'] ?? map['learner_type']),
      institution: InstitutionData.fromRaw(map['institution'] ?? map['school']),
      level: _text(map['level'] ?? map['studyLevel']),
      fieldOfStudy: _text(map['fieldOfStudy'] ?? map['course']),
      goals: goals is List ? [for (final g in goals) ?_text(g)] : const [],
      completedAt: DateTime.tryParse(map['onboardingCompletedAt']?.toString() ?? ''),
      dismissedAt: DateTime.tryParse(map['onboardingDismissedAt']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toMap() => {
    if (learnerType != null) 'learnerType': learnerType!.value,
    if (institution != null) 'institution': institution!.toMap(),
    if (level != null) 'level': level,
    if (fieldOfStudy != null) 'fieldOfStudy': fieldOfStudy,
    if (goals.isNotEmpty) 'goals': goals,
    if (completedAt != null) 'onboardingCompletedAt': completedAt!.toUtc().toIso8601String(),
    if (dismissedAt != null) 'onboardingDismissedAt': dismissedAt!.toUtc().toIso8601String(),
  };

  Map<String, dynamic> toPatch() => {
    'learnerType': learnerType?.value,
    'institution': institution == null
        ? null
        : {
            if (institution!.id != null && institution!.id!.isNotEmpty) 'id': institution!.id,
            'name': institution!.name,
          },
    'level': level,
    'fieldOfStudy': fieldOfStudy,
    'goals': goals,
    if (completedAt != null) 'onboardingCompletedAt': completedAt!.toUtc().toIso8601String(),
    if (dismissedAt != null) 'onboardingDismissedAt': dismissedAt!.toUtc().toIso8601String(),
  };

  LearnerProfileData copyWith({
    LearnerType? Function()? learnerType,
    InstitutionData? Function()? institution,
    String? Function()? level,
    String? Function()? fieldOfStudy,
    List<String>? goals,
    DateTime? Function()? completedAt,
    DateTime? Function()? dismissedAt,
  }) => LearnerProfileData(
    learnerType: learnerType != null ? learnerType() : this.learnerType,
    institution: institution != null ? institution() : this.institution,
    level: level != null ? level() : this.level,
    fieldOfStudy: fieldOfStudy != null ? fieldOfStudy() : this.fieldOfStudy,
    goals: goals ?? this.goals,
    completedAt: completedAt != null ? completedAt() : this.completedAt,
    dismissedAt: dismissedAt != null ? dismissedAt() : this.dismissedAt,
  );

  static String? _text(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }
}

abstract final class OnboardingCatalog {
  static const _secondary = [
    OnboardingOptionGroup(title: 'Junior secondary', [
      OnboardingOption('jss1', 'JSS 1'),
      OnboardingOption('jss2', 'JSS 2'),
      OnboardingOption('jss3', 'JSS 3'),
    ]),
    OnboardingOptionGroup(title: 'Senior secondary', [
      OnboardingOption('ss1', 'SS 1'),
      OnboardingOption('ss2', 'SS 2'),
      OnboardingOption('ss3', 'SS 3'),
      OnboardingOption('pre_tertiary', 'Getting ready for university'),
    ]),
  ];

  static const _undergraduate = [
    OnboardingOptionGroup(title: 'University', [
      OnboardingOption('l100', '100 level'),
      OnboardingOption('l200', '200 level'),
      OnboardingOption('l300', '300 level'),
      OnboardingOption('l400', '400 level'),
      OnboardingOption('l500', '500 level'),
      OnboardingOption('l600', '600 level'),
    ]),
    OnboardingOptionGroup(title: 'Polytechnic', [
      OnboardingOption('nd1', 'ND 1'),
      OnboardingOption('nd2', 'ND 2'),
      OnboardingOption('hnd1', 'HND 1'),
      OnboardingOption('hnd2', 'HND 2'),
    ]),
    OnboardingOptionGroup(title: 'College of education', [
      OnboardingOption('nce1', 'NCE 1'),
      OnboardingOption('nce2', 'NCE 2'),
      OnboardingOption('nce3', 'NCE 3'),
    ]),
  ];

  static const _postgraduate = [
    OnboardingOptionGroup([
      OnboardingOption('pgd', 'PGD'),
      OnboardingOption('msc1', "Master's · year 1"),
      OnboardingOption('msc2', "Master's · year 2"),
      OnboardingOption('msc_thesis', 'Writing my thesis'),
    ]),
  ];

  static const _phd = [
    OnboardingOptionGroup([
      OnboardingOption('phd1', 'Year 1'),
      OnboardingOption('phd2', 'Year 2'),
      OnboardingOption('phd3', 'Year 3'),
      OnboardingOption('phd4', 'Year 4'),
      OnboardingOption('phd5', 'Year 5 or later'),
      OnboardingOption('postdoc', 'Postdoc / researcher'),
    ]),
  ];

  static const _teacher = [
    OnboardingOptionGroup([
      OnboardingOption('teach_primary', 'Primary school'),
      OnboardingOption('teach_secondary', 'Secondary school'),
      OnboardingOption('teach_tertiary', 'University or polytechnic'),
      OnboardingOption('teach_tutor', 'Private lessons'),
    ]),
  ];

  static const _selfLearner = [
    OnboardingOptionGroup([
      OnboardingOption('beginner', 'Just starting', blurb: 'New to the topic'),
      OnboardingOption('intermediate', 'Getting comfortable', blurb: 'I know the basics'),
      OnboardingOption('advanced', 'Going deeper', blurb: 'I want depth and detail'),
    ]),
  ];

  static List<OnboardingOptionGroup> levelsFor(LearnerType? type) => switch (type) {
    LearnerType.secondary => _secondary,
    LearnerType.undergraduate => _undergraduate,
    LearnerType.postgraduate => _postgraduate,
    LearnerType.phd => _phd,
    LearnerType.teacher => _teacher,
    LearnerType.selfLearner => _selfLearner,
    LearnerType.other || null => const [],
  };

  static final Map<String, String> levelLabels = {
    for (final type in LearnerType.values)
      for (final group in levelsFor(type))
        for (final option in group.options) option.code: option.label,
  };

  static const examPrep = OnboardingOption(
    'exam_prep',
    'Prepare for exams',
    blurb: 'Revision plans and practice',
  );
  static const understand = OnboardingOption(
    'understand',
    'Understand tough topics',
    blurb: 'Clear explanations',
  );
  static const organise = OnboardingOption(
    'organise_notes',
    'Organise my notes',
    blurb: 'Notes, PDFs and links together',
  );
  static const practice = OnboardingOption(
    'practice',
    'Practise with quizzes',
    blurb: 'Quizzes and flashcards',
  );
  static const groupStudy = OnboardingOption(
    'group_study',
    'Study with classmates',
    blurb: 'Shared spaces and pages',
  );
  static const deadlines = OnboardingOption(
    'deadlines',
    'Keep up with deadlines',
    blurb: 'Reminders and a calendar',
  );
  static const research = OnboardingOption(
    'research',
    'Read and summarise papers',
    blurb: 'Notes on what you read',
  );
  static const writing = OnboardingOption(
    'writing',
    'Write my thesis or papers',
    blurb: 'Drafts and references',
  );
  static const lessonPrep = OnboardingOption(
    'lesson_prep',
    'Prepare lessons',
    blurb: 'Notes and slides in one place',
  );
  static const share = OnboardingOption(
    'share_materials',
    'Share materials with my class',
    blurb: 'One link for everyone',
  );
  static const makeQuizzes = OnboardingOption(
    'make_quizzes',
    'Make quizzes and flashcards',
    blurb: 'From your own notes',
  );
  static const routine = OnboardingOption(
    'routine',
    'Build a study routine',
    blurb: 'A little every day',
  );

  static List<OnboardingOption> goalsFor(LearnerType? type) => switch (type) {
    LearnerType.secondary => const [examPrep, understand, practice, organise, groupStudy, deadlines],
    LearnerType.undergraduate => const [examPrep, understand, organise, practice, groupStudy, deadlines],
    LearnerType.postgraduate || LearnerType.phd => const [
      research,
      writing,
      organise,
      understand,
      groupStudy,
      deadlines,
    ],
    LearnerType.teacher => const [lessonPrep, share, makeQuizzes, organise, deadlines],
    LearnerType.selfLearner => const [understand, practice, organise, routine],
    LearnerType.other || null => const [examPrep, understand, organise, practice, groupStudy, deadlines],
  };

  static final Map<String, String> goalLabels = {
    for (final type in [...LearnerType.values, null])
      for (final g in goalsFor(type)) g.code: g.label,
  };

  static const _streams = ['Science', 'Arts', 'Commercial', 'Technical'];

  static const _subjects = [
    'Mathematics',
    'English Language',
    'Biology',
    'Chemistry',
    'Physics',
    'Economics',
    'Government',
    'Literature in English',
    'Computer Studies',
    'Further Mathematics',
    'Accounting',
    'Agricultural Science',
    'Geography',
    'Civic Education',
    'Basic Science',
    'History',
  ];

  static const _courses = [
    'Computer Science',
    'Medicine and Surgery',
    'Law',
    'Accounting',
    'Economics',
    'Nursing',
    'Pharmacy',
    'Electrical and Electronic Engineering',
    'Mechanical Engineering',
    'Civil Engineering',
    'Chemical Engineering',
    'Software Engineering',
    'Business Administration',
    'Banking and Finance',
    'Mass Communication',
    'Microbiology',
    'Biochemistry',
    'Biology',
    'Chemistry',
    'Physics',
    'Mathematics',
    'Statistics',
    'Political Science',
    'International Relations',
    'Psychology',
    'Sociology',
    'English and Literary Studies',
    'History',
    'Architecture',
    'Estate Management',
    'Agriculture',
    'Anatomy',
    'Physiology',
    'Medical Laboratory Science',
    'Public Health',
    'Education',
    'Linguistics',
    'Philosophy',
    'Geography',
    'Food Science and Technology',
  ];

  static const _topics = [
    'Programming',
    'Data science',
    'Design',
    'Languages',
    'Business',
    'Writing',
    'Mathematics',
    'Personal finance',
    'Music',
    'History',
  ];

  static List<String> fieldsFor(LearnerType? type) => switch (type) {
    LearnerType.secondary => _streams,
    LearnerType.teacher => _subjects,
    LearnerType.selfLearner => _topics,
    _ => _courses,
  };
}

abstract final class InstitutionCatalog {
  static const university = 'university';
  static const polytechnic = 'polytechnic';
  static const secondary = 'secondary';

  static List<String> kindsFor(LearnerType? type) => switch (type) {
    LearnerType.secondary => const [secondary],
    LearnerType.undergraduate => const [university, polytechnic, 'college'],
    LearnerType.postgraduate || LearnerType.phd => const [university],
    _ => const [],
  };

  static const all = <InstitutionData>[
    InstitutionData(name: 'University of Lagos', shortName: 'UNILAG', location: 'Lagos', kind: university),
    InstitutionData(name: 'University of Ibadan', shortName: 'UI', location: 'Ibadan, Oyo', kind: university),
    InstitutionData(name: 'Obafemi Awolowo University', shortName: 'OAU', location: 'Ile-Ife, Osun', kind: university),
    InstitutionData(
      name: 'University of Nigeria, Nsukka',
      shortName: 'UNN',
      location: 'Nsukka, Enugu',
      kind: university,
    ),
    InstitutionData(name: 'Ahmadu Bello University', shortName: 'ABU', location: 'Zaria, Kaduna', kind: university),
    InstitutionData(name: 'University of Benin', shortName: 'UNIBEN', location: 'Benin City, Edo', kind: university),
    InstitutionData(name: 'Lagos State University', shortName: 'LASU', location: 'Lagos', kind: university),
    InstitutionData(name: 'Covenant University', shortName: 'CU', location: 'Ota, Ogun', kind: university),
    InstitutionData(name: 'University of Ilorin', shortName: 'UNILORIN', location: 'Ilorin, Kwara', kind: university),
    InstitutionData(
      name: 'University of Port Harcourt',
      shortName: 'UNIPORT',
      location: 'Port Harcourt, Rivers',
      kind: university,
    ),
    InstitutionData(
      name: 'Nnamdi Azikiwe University',
      shortName: 'UNIZIK',
      location: 'Awka, Anambra',
      kind: university,
    ),
    InstitutionData(name: 'University of Abuja', shortName: 'UNIABUJA', location: 'Abuja', kind: university),
    InstitutionData(name: 'Bayero University Kano', shortName: 'BUK', location: 'Kano', kind: university),
    InstitutionData(
      name: 'Federal University of Technology, Akure',
      shortName: 'FUTA',
      location: 'Akure, Ondo',
      kind: university,
    ),
    InstitutionData(
      name: 'Federal University of Technology, Owerri',
      shortName: 'FUTO',
      location: 'Owerri, Imo',
      kind: university,
    ),
    InstitutionData(
      name: 'Federal University of Technology, Minna',
      shortName: 'FUTMINNA',
      location: 'Minna, Niger',
      kind: university,
    ),
    InstitutionData(
      name: 'Federal University of Agriculture, Abeokuta',
      shortName: 'FUNAAB',
      location: 'Abeokuta, Ogun',
      kind: university,
    ),
    InstitutionData(
      name: 'University of Calabar',
      shortName: 'UNICAL',
      location: 'Calabar, Cross River',
      kind: university,
    ),
    InstitutionData(name: 'University of Jos', shortName: 'UNIJOS', location: 'Jos, Plateau', kind: university),
    InstitutionData(name: 'University of Uyo', shortName: 'UNIUYO', location: 'Uyo, Akwa Ibom', kind: university),
    InstitutionData(name: 'University of Maiduguri', shortName: 'UNIMAID', location: 'Maiduguri, Borno', kind: university),
    InstitutionData(name: 'Usmanu Danfodiyo University', shortName: 'UDUS', location: 'Sokoto', kind: university),
    InstitutionData(
      name: 'Ladoke Akintola University of Technology',
      shortName: 'LAUTECH',
      location: 'Ogbomoso, Oyo',
      kind: university,
    ),
    InstitutionData(
      name: 'Olabisi Onabanjo University',
      shortName: 'OOU',
      location: 'Ago-Iwoye, Ogun',
      kind: university,
    ),
    InstitutionData(name: 'Ekiti State University', shortName: 'EKSU', location: 'Ado-Ekiti, Ekiti', kind: university),
    InstitutionData(
      name: 'Rivers State University',
      shortName: 'RSU',
      location: 'Port Harcourt, Rivers',
      kind: university,
    ),
    InstitutionData(name: 'Delta State University', shortName: 'DELSU', location: 'Abraka, Delta', kind: university),
    InstitutionData(
      name: 'Michael Okpara University of Agriculture',
      shortName: 'MOUAU',
      location: 'Umudike, Abia',
      kind: university,
    ),
    InstitutionData(name: 'Imo State University', shortName: 'IMSU', location: 'Owerri, Imo', kind: university),
    InstitutionData(name: 'Abia State University', shortName: 'ABSU', location: 'Uturu, Abia', kind: university),
    InstitutionData(name: 'Kwara State University', shortName: 'KWASU', location: 'Malete, Kwara', kind: university),
    InstitutionData(name: 'Babcock University', location: 'Ilishan-Remo, Ogun', kind: university),
    InstitutionData(name: 'Afe Babalola University', shortName: 'ABUAD', location: 'Ado-Ekiti, Ekiti', kind: university),
    InstitutionData(name: "Redeemer's University", shortName: 'RUN', location: 'Ede, Osun', kind: university),
    InstitutionData(name: 'Landmark University', location: 'Omu-Aran, Kwara', kind: university),
    InstitutionData(name: 'Pan-Atlantic University', shortName: 'PAU', location: 'Lagos', kind: university),
    InstitutionData(name: 'American University of Nigeria', shortName: 'AUN', location: 'Yola, Adamawa', kind: university),
    InstitutionData(name: 'Nile University of Nigeria', location: 'Abuja', kind: university),
    InstitutionData(name: 'Yaba College of Technology', shortName: 'YABATECH', location: 'Lagos', kind: polytechnic),
    InstitutionData(name: 'The Polytechnic, Ibadan', location: 'Ibadan, Oyo', kind: polytechnic),
    InstitutionData(name: 'Auchi Polytechnic', location: 'Auchi, Edo', kind: polytechnic),
    InstitutionData(name: 'Kaduna Polytechnic', shortName: 'KADPOLY', location: 'Kaduna', kind: polytechnic),
    InstitutionData(name: 'Federal Polytechnic, Nekede', location: 'Owerri, Imo', kind: polytechnic),
    InstitutionData(name: 'Federal Polytechnic, Ilaro', location: 'Ilaro, Ogun', kind: polytechnic),
    InstitutionData(name: 'Federal Polytechnic, Bida', location: 'Bida, Niger', kind: polytechnic),
    InstitutionData(name: 'Institute of Management and Technology', shortName: 'IMT', location: 'Enugu', kind: polytechnic),
  ];

  static List<InstitutionData> popular(LearnerType? type, {int count = 6}) =>
      _forKinds(kindsFor(type)).take(count).toList();

  static List<InstitutionData> search(String query, {LearnerType? type, int limit = 20}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final words = q.split(RegExp(r'\s+'));
    final scored = <(int, InstitutionData)>[];
    for (final item in _forKinds(kindsFor(type))) {
      final score = _score(item, q, words);
      if (score > 0) scored.add((score, item));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final s in scored.take(limit)) s.$2];
  }

  static int _score(InstitutionData item, String q, List<String> words) {
    final name = item.name.toLowerCase();
    final short = item.shortName?.toLowerCase() ?? '';
    if (short == q) return 100;
    if (short.isNotEmpty && short.startsWith(q)) return 80;
    if (name.startsWith(q)) return 70;
    final nameWords = name.split(RegExp(r'[\s,.\-]+'));
    final all = words.every(
      (w) => nameWords.any((n) => n.startsWith(w)) || short.startsWith(w),
    );
    if (all) return 50;
    if (name.contains(q) || (item.location?.toLowerCase().contains(q) ?? false)) {
      return 20;
    }
    return 0;
  }

  static Iterable<InstitutionData> _forKinds(List<String> kinds) =>
      kinds.isEmpty ? all : all.where((i) => kinds.contains(i.kind));
}

abstract final class OnboardingLogic {
  static const maxInstitution = 120;
  static const maxField = 80;
  static const maxGoals = 6;

  static List<OnboardingStep> stepsFor(LearnerType? type) => [
    OnboardingStep.role,
    if (type != LearnerType.selfLearner) OnboardingStep.school,
    if (type != LearnerType.other) OnboardingStep.level,
    OnboardingStep.field,
    OnboardingStep.goals,
    OnboardingStep.done,
  ];

  static List<OnboardingStep> questionsFor(LearnerType? type) => [
    for (final s in stepsFor(type))
      if (s != OnboardingStep.done) s,
  ];

  static OnboardingStep? next(OnboardingStep step, LearnerType? type) {
    final steps = stepsFor(type);
    final i = steps.indexOf(step);
    return i < 0 || i + 1 >= steps.length ? null : steps[i + 1];
  }

  static OnboardingStep? previous(OnboardingStep step, LearnerType? type) {
    final steps = stepsFor(type);
    final i = steps.indexOf(step);
    return i <= 0 ? null : steps[i - 1];
  }

  static bool isAnswered(OnboardingStep step, LearnerProfileData p) => switch (step) {
    OnboardingStep.role => p.learnerType != null,
    OnboardingStep.school => p.institution != null,
    OnboardingStep.level => p.level != null,
    OnboardingStep.field => p.fieldOfStudy != null,
    OnboardingStep.goals => p.goals.isNotEmpty,
    OnboardingStep.done => true,
  };

  static ({String title, String helper}) copyFor(
    OnboardingStep step,
    LearnerType? type, {
    String? firstName,
  }) => switch (step) {
    OnboardingStep.role => (
      title: 'What best describes you?',
      helper: "We'll shape Eduma around how you learn.",
    ),
    OnboardingStep.school => switch (type) {
      LearnerType.teacher => (
        title: 'Where do you teach?',
        helper: "Find your school, or add it if it isn't listed.",
      ),
      LearnerType.other => (
        title: 'Your school or organisation',
        helper: 'Optional. Add it if you have one.',
      ),
      _ => (
        title: 'Where do you study?',
        helper: "Find your school, or add it if it isn't listed.",
      ),
    },
    OnboardingStep.level => switch (type) {
      LearnerType.secondary => (
        title: 'Which class are you in?',
        helper: 'Pick your current class.',
      ),
      LearnerType.postgraduate => (
        title: 'Where are you in your programme?',
        helper: 'Pick the closest one.',
      ),
      LearnerType.phd => (
        title: 'Which year of your PhD?',
        helper: 'Pick the closest one.',
      ),
      LearnerType.teacher => (
        title: 'Who do you teach?',
        helper: 'Pick where you teach most.',
      ),
      LearnerType.selfLearner => (
        title: 'Where are you starting from?',
        helper: 'Eduma explains things at this level.',
      ),
      _ => (
        title: 'What level are you in?',
        helper: 'Your level or year right now.',
      ),
    },
    OnboardingStep.field => switch (type) {
      LearnerType.secondary => (
        title: 'Which class track are you in?',
        helper: 'Science, Arts, Commercial, or type your own.',
      ),
      LearnerType.phd => (
        title: "What's your research area?",
        helper: 'Your department or field.',
      ),
      LearnerType.teacher => (
        title: 'What do you teach?',
        helper: 'Your main subject.',
      ),
      LearnerType.selfLearner => (
        title: 'What are you learning?',
        helper: 'Pick a topic or type your own.',
      ),
      _ => (
        title: 'What are you studying?',
        helper: 'Your course or department.',
      ),
    },
    OnboardingStep.goals => (
      title: 'What should Eduma help with?',
      helper: 'Pick as many as you like.',
    ),
    OnboardingStep.done => (
      title: firstName == null ? "You're all set" : "You're all set, $firstName",
      helper: 'You can change these any time in Profile, under About you.',
    ),
  };

  static LearnerProfileData applyType(LearnerProfileData p, LearnerType type) {
    if (p.learnerType == type) return p;
    final trackChanged = (p.learnerType == LearnerType.secondary) != (type == LearnerType.secondary);
    return p.copyWith(
      learnerType: () => type,
      level: () => sanitizeLevel(type, p.level),
      institution: () => stepsFor(type).contains(OnboardingStep.school) ? p.institution : null,
      fieldOfStudy: () => trackChanged ? null : p.fieldOfStudy,
      goals: sanitizeGoals(type, p.goals),
    );
  }

  static String? sanitizeLevel(LearnerType? type, String? level) {
    if (level == null) return null;
    for (final g in OnboardingCatalog.levelsFor(type)) {
      if (g.options.any((o) => o.code == level)) return level;
    }
    return null;
  }

  static List<String> sanitizeGoals(LearnerType? type, List<String> goals) {
    final offered = {for (final g in OnboardingCatalog.goalsFor(type)) g.code};
    return goals.where(offered.contains).toSet().take(maxGoals).toList();
  }

  static List<String> toggleGoal(List<String> goals, String code) =>
      goals.contains(code)
          ? [for (final g in goals) if (g != code) g]
          : [...goals, code].take(maxGoals).toList();

  static String? cleanName(String? raw, {int max = maxInstitution}) {
    final s = (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (s.isEmpty) return null;
    return s.length <= max ? s : s.substring(0, max).trimRight();
  }

  static String? levelLabel(String? code) =>
      code == null ? null : OnboardingCatalog.levelLabels[code] ?? code;

  static List<String> goalLabels(List<String> codes) => [
    for (final c in codes) ?OnboardingCatalog.goalLabels[c],
  ];

  static List<String> fieldMatches(LearnerType? type, String query) {
    final q = query.trim().toLowerCase();
    final all = OnboardingCatalog.fieldsFor(type);
    if (q.isEmpty) return all;
    final starts = all.where((f) => f.toLowerCase().startsWith(q));
    final contains = all.where((f) => !f.toLowerCase().startsWith(q) && f.toLowerCase().contains(q));
    return [...starts, ...contains];
  }

  static bool hasExact(Iterable<String> options, String typed) {
    final t = typed.trim().toLowerCase();
    return t.isEmpty || options.any((o) => o.toLowerCase() == t);
  }

  static String summary(LearnerProfileData p) {
    final parts = [
      ?levelLabel(p.level),
      ?p.fieldOfStudy,
      ?(p.institution?.shortName ?? p.institution?.name),
    ];
    return parts.isEmpty ? (p.learnerType?.label ?? '') : parts.join(' · ');
  }

  static List<(OnboardingStep, String)> answers(LearnerProfileData p) {
    final goals = goalLabels(p.goals);
    return [
      if (p.learnerType != null) (OnboardingStep.role, p.learnerType!.label),
      if (p.institution != null) (OnboardingStep.school, p.institution!.name),
      if (p.level != null) (OnboardingStep.level, levelLabel(p.level)!),
      if (p.fieldOfStudy != null) (OnboardingStep.field, p.fieldOfStudy!),
      if (goals.isNotEmpty) (OnboardingStep.goals, goals.join(', ')),
    ];
  }

  static String? firstName(String? name) {
    final s = (name ?? '').trim();
    if (s.isEmpty) return null;
    return s.split(RegExp(r'\s+')).first;
  }

  static Map<String, dynamic> patchBody(LearnerProfileData p) => {
    ...p.toPatch(),
    ...legacyBody(p),
  };

  static Map<String, dynamic> legacyBody(LearnerProfileData p) {
    final goals = goalLabels(p.goals);
    final level = p.learnerType == LearnerType.selfLearner ? p.level : null;
    return {
      if (goals.isNotEmpty) 'learningGoals': goals.join(', '),
      if (level != null) 'learningLevel': level,
    };
  }
}

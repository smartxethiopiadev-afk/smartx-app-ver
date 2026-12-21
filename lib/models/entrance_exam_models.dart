import 'package:material_ui/material_ui.dart';

enum EntranceStream {
  natural,
  social,
}

extension EntranceStreamExt on EntranceStream {
  String get key => this == EntranceStream.natural ? 'Natural' : 'Social';

  String get displayName =>
      this == EntranceStream.natural ? 'Natural Science' : 'Social Science';

  String get amharicName =>
      this == EntranceStream.natural ? 'የተፈጥሮ ሳይንስ (Natural)' : 'የማህበራዊ ሳይንስ (Social)';

  String get subtitle => this == EntranceStream.natural
      ? 'English · Mathematics · SAT-Aptitude · Physics · Chemistry · Biology'
      : 'English · Mathematics · SAT-Aptitude · History · Geography · Economics';

  Color get accentColor => this == EntranceStream.natural
      ? const Color(0xFF0284C7)
      : const Color(0xFFD97706);

  Color get secondaryColor => this == EntranceStream.natural
      ? const Color(0xFF0369A1)
      : const Color(0xFFB45309);

  IconData get icon => this == EntranceStream.natural
      ? Icons.biotech_rounded
      : Icons.public_rounded;
}

class EntranceSubjectMeta {
  final String name;
  final String amharicName;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<String> queryStems;
  final EntranceStream? stream;

  const EntranceSubjectMeta({
    required this.name,
    required this.amharicName,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.queryStems,
    this.stream,
  });

  static const EntranceSubjectMeta english = EntranceSubjectMeta(
    name: 'English',
    amharicName: 'እንግሊዝኛ',
    subtitle: 'Comprehension, Grammar & Vocabulary',
    icon: Icons.menu_book_rounded,
    accentColor: Color(0xFF2563EB),
    queryStems: ['english', 'eng'],
  );

  static const EntranceSubjectMeta mathematics = EntranceSubjectMeta(
    name: 'Mathematics',
    amharicName: 'ሂሳብ',
    subtitle: 'Calculus, Vectors, Matrices & Probability',
    icon: Icons.functions_rounded,
    accentColor: Color(0xFF7C3AED),
    queryStems: ['math', 'mathematics'],
  );

  static const EntranceSubjectMeta mathematicsNatural = EntranceSubjectMeta(
    name: 'Mathematics',
    amharicName: 'ሂሳብ (Natural)',
    subtitle: 'Natural Stream · Calculus, Vectors & 3D Geometry',
    icon: Icons.functions_rounded,
    accentColor: Color(0xFF7C3AED),
    queryStems: ['math', 'mathematics'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta mathematicsSocial = EntranceSubjectMeta(
    name: 'Mathematics',
    amharicName: 'ሂሳብ (Social)',
    subtitle: 'Social Stream · Matrices, Linear Prog. & Stats',
    icon: Icons.functions_rounded,
    accentColor: Color(0xFFD97706),
    queryStems: ['math', 'mathematics'],
    stream: EntranceStream.social,
  );

  static const EntranceSubjectMeta satAptitude = EntranceSubjectMeta(
    name: 'SAT-Aptitude',
    amharicName: 'የአእምሮ ብቃት (SAT)',
    subtitle: 'Verbal & Quantitative Reasoning',
    icon: Icons.psychology_alt_rounded,
    accentColor: Color(0xFF0891B2),
    queryStems: ['sat', 'aptitude', 'sat-aptitude'],
  );

  static const EntranceSubjectMeta satAptitudeNatural = EntranceSubjectMeta(
    name: 'SAT-Aptitude',
    amharicName: 'የአእምሮ ብቃት (Natural SAT)',
    subtitle: 'Natural Stream · Verbal & Quantitative Reasoning',
    icon: Icons.psychology_alt_rounded,
    accentColor: Color(0xFF0891B2),
    queryStems: ['sat', 'aptitude', 'sat-aptitude'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta satAptitudeSocial = EntranceSubjectMeta(
    name: 'SAT-Aptitude',
    amharicName: 'የአእምሮ ብቃት (Social SAT)',
    subtitle: 'Social Stream · Verbal & Quantitative Reasoning',
    icon: Icons.psychology_alt_rounded,
    accentColor: Color(0xFF0E7490),
    queryStems: ['sat', 'aptitude', 'sat-aptitude'],
    stream: EntranceStream.social,
  );

  static const EntranceSubjectMeta physics = EntranceSubjectMeta(
    name: 'Physics',
    amharicName: 'ፊዚክስ',
    subtitle: 'Mechanics, Electromagnetism & Modern Physics',
    icon: Icons.bolt_rounded,
    accentColor: Color(0xFF0284C7),
    queryStems: ['physics', 'phys'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta chemistry = EntranceSubjectMeta(
    name: 'Chemistry',
    amharicName: 'ኬሚስትሪ',
    subtitle: 'Equilibrium, Electrochemistry & Organic',
    icon: Icons.science_rounded,
    accentColor: Color(0xFF059669),
    queryStems: ['chemistry', 'chem'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta biology = EntranceSubjectMeta(
    name: 'Biology',
    amharicName: 'ባዮሎጂ',
    subtitle: 'Genetics, Ecology & Cellular Physiology',
    icon: Icons.eco_rounded,
    accentColor: Color(0xFF16A34A),
    queryStems: ['biology', 'bio'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta history = EntranceSubjectMeta(
    name: 'History',
    amharicName: 'ታሪክ',
    subtitle: 'Ethiopian, African & Modern World History',
    icon: Icons.account_balance_rounded,
    accentColor: Color(0xFFB45309),
    queryStems: ['history', 'hist'],
    stream: EntranceStream.social,
  );

  static const EntranceSubjectMeta geography = EntranceSubjectMeta(
    name: 'Geography',
    amharicName: 'ጂኦግራፊ',
    subtitle: 'Cartography, Climate & Human Geography',
    icon: Icons.terrain_rounded,
    accentColor: Color(0xFFD97706),
    queryStems: ['geography', 'geog', 'geo'],
    stream: EntranceStream.social,
  );

  static const EntranceSubjectMeta economics = EntranceSubjectMeta(
    name: 'Economics',
    amharicName: 'ኢኮኖሚክስ',
    subtitle: 'Macroeconomics, Trade & Monetary Policy',
    icon: Icons.trending_up_rounded,
    accentColor: Color(0xFFDC2626),
    queryStems: ['economics', 'econ'],
    stream: EntranceStream.social,
  );

  static const EntranceSubjectMeta englishNatural = EntranceSubjectMeta(
    name: 'English',
    amharicName: 'እንግሊዝኛ (Natural)',
    subtitle: 'Natural Stream · Comprehension, Grammar & Vocabulary',
    icon: Icons.menu_book_rounded,
    accentColor: Color(0xFF2563EB),
    queryStems: ['english', 'eng'],
    stream: EntranceStream.natural,
  );

  static const EntranceSubjectMeta englishSocial = EntranceSubjectMeta(
    name: 'English',
    amharicName: 'እንግሊዝኛ (Social)',
    subtitle: 'Social Stream · Comprehension, Grammar & Vocabulary',
    icon: Icons.menu_book_rounded,
    accentColor: Color(0xFFD97706),
    queryStems: ['english', 'eng'],
    stream: EntranceStream.social,
  );

  static List<EntranceSubjectMeta> subjectsForStream(EntranceStream stream) {
    if (stream == EntranceStream.natural) {
      return const [
        english,
        mathematicsNatural,
        satAptitudeNatural,
        physics,
        chemistry,
        biology,
      ];
    }
    return const [
      english,
      mathematicsSocial,
      satAptitudeSocial,
      history,
      geography,
      economics,
    ];
  }
}

class OfflineExamSubjectStatus {
  final String subject;
  final String stream;
  final int questionCount;
  final DateTime? downloadedAt;
  final int? bestLocalScore;
  final bool hasPendingSync;

  const OfflineExamSubjectStatus({
    required this.subject,
    required this.stream,
    this.questionCount = 0,
    this.downloadedAt,
    this.bestLocalScore,
    this.hasPendingSync = false,
  });

  bool get isDownloaded => questionCount > 0;
}

class EntranceExamSubmission {
  final String subject;
  final String stream;
  final int scorePercent;
  final int correctCount;
  final int totalQuestions;
  final int timeSpentSeconds;
  final DateTime submittedAt;
  final bool isSynced;

  const EntranceExamSubmission({
    required this.subject,
    required this.stream,
    required this.scorePercent,
    required this.correctCount,
    required this.totalQuestions,
    required this.timeSpentSeconds,
    required this.submittedAt,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() => {
        'subject': subject,
        'stream': stream,
        'score_percent': scorePercent,
        'correct_count': correctCount,
        'total_questions': totalQuestions,
        'time_spent_seconds': timeSpentSeconds,
        'submitted_at': submittedAt.toIso8601String(),
        'is_synced': isSynced ? 1 : 0,
      };

  factory EntranceExamSubmission.fromMap(Map<String, dynamic> map) {
    return EntranceExamSubmission(
      subject: map['subject']?.toString() ?? '',
      stream: map['stream']?.toString() ?? 'Natural',
      scorePercent: (map['score_percent'] as num?)?.toInt() ?? 0,
      correctCount: (map['correct_count'] as num?)?.toInt() ?? 0,
      totalQuestions: (map['total_questions'] as num?)?.toInt() ?? 0,
      timeSpentSeconds: (map['time_spent_seconds'] as num?)?.toInt() ?? 0,
      submittedAt: DateTime.tryParse(map['submitted_at']?.toString() ?? '') ??
          DateTime.now(),
      isSynced: (map['is_synced'] == 1 || map['is_synced'] == true),
    );
  }
}

class EntranceLeaderboardEntry {
  final int rank;
  final String studentPhone;
  final String studentName;
  final String stream;
  final String subject;
  final int scorePercent;
  final int timeSpentSeconds;
  final int correctCount;
  final int totalQuestions;
  final DateTime? updatedAt;
  final bool isCurrentUser;
  final bool isPendingLocal;

  /// Number of subjects combined in this row (only > 1 for the "All" board).
  final int subjectsCount;

  const EntranceLeaderboardEntry({
    required this.rank,
    required this.studentPhone,
    required this.studentName,
    required this.stream,
    required this.subject,
    required this.scorePercent,
    required this.timeSpentSeconds,
    required this.correctCount,
    required this.totalQuestions,
    this.updatedAt,
    this.isCurrentUser = false,
    this.isPendingLocal = false,
    this.subjectsCount = 1,
  });

  /// Builds an entry from one JSON object returned by `get_competition_leaderboard`.
  factory EntranceLeaderboardEntry.fromRpc(Map<String, dynamic> m) {
    int i(dynamic v) => (v as num?)?.toInt() ?? 0;
    return EntranceLeaderboardEntry(
      rank: i(m['rank']),
      studentPhone: '',
      studentName: (m['name'] ?? 'Student').toString(),
      stream: (m['stream'] ?? '').toString(),
      subject: (m['subject'] ?? '').toString(),
      scorePercent: i(m['score_percent']),
      timeSpentSeconds: i(m['time_seconds']),
      correctCount: i(m['correct_count']),
      totalQuestions: i(m['total_questions']),
      updatedAt: DateTime.tryParse((m['updated_at'] ?? '').toString()),
      isCurrentUser: m['is_me'] == true,
      subjectsCount: i(m['subjects_count']) <= 0 ? 1 : i(m['subjects_count']),
    );
  }

  Map<String, dynamic> toRpcJson() => {
        'rank': rank,
        'name': studentName,
        'stream': stream,
        'subject': subject,
        'score_percent': scorePercent,
        'time_seconds': timeSpentSeconds,
        'correct_count': correctCount,
        'total_questions': totalQuestions,
        'subjects_count': subjectsCount,
        'updated_at': updatedAt?.toIso8601String(),
        'is_me': isCurrentUser,
      };

  String get formattedTime {
    if (timeSpentSeconds <= 0) return '--:--';
    final hours = timeSpentSeconds ~/ 3600;
    final mins = (timeSpentSeconds % 3600) ~/ 60;
    final secs = timeSpentSeconds % 60;
    final mm = mins.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }
}

class EntranceLeaderboardResult {
  final List<EntranceLeaderboardEntry> entries;
  final EntranceLeaderboardEntry? currentUserEntry;
  final int totalParticipants;
  final bool isOffline;

  /// True when the data shown is the last saved copy (no internet / server error).
  final bool isCached;
  final DateTime? cachedAt;

  /// True when the server could not be reached or answered with an error.
  final bool hasError;

  const EntranceLeaderboardResult({
    this.entries = const [],
    this.currentUserEntry,
    this.totalParticipants = 0,
    this.isOffline = false,
    this.isCached = false,
    this.cachedAt,
    this.hasError = false,
  });
}

class QuestionReportPayload {
  final String questionId;
  final String subject;
  final String stream;
  final int questionNumber;
  final String questionExcerpt;
  final String reportReason;
  final String details;

  const QuestionReportPayload({
    required this.questionId,
    required this.subject,
    required this.stream,
    required this.questionNumber,
    required this.questionExcerpt,
    required this.reportReason,
    required this.details,
  });
}


/// Grade 12 Entrance subject catalogue (Ethiopian New Curriculum).
///
/// Aptitude, English and Mathematics can be published in one of two ways:
///  * GENERAL  -> one shared entry that is common to BOTH Natural and Social.
///  * SEPARATE -> each stream owns its own entry, shown only under that stream.
/// Flip the three flags below to switch how the list is organised; the UI
/// (home subject list) rebuilds itself from them automatically.
class EntranceCatalog {
  EntranceCatalog._();

  static const bool aptitudeIsGeneral = true;
  static const bool englishIsGeneral = true;
  static const bool mathIsGeneral = true;

  /// Subjects shared by Natural AND Social students.
  static List<EntranceSubjectMeta> get common => [
        if (aptitudeIsGeneral) EntranceSubjectMeta.satAptitude,
        if (englishIsGeneral) EntranceSubjectMeta.english,
        if (mathIsGeneral) EntranceSubjectMeta.mathematics,
      ];

  /// Subjects that belong to ONE stream only (includes any "separate"
  /// Aptitude / English / Mathematics entries).
  static List<EntranceSubjectMeta> streamOnly(EntranceStream stream) {
    final bool nat = stream == EntranceStream.natural;
    return [
      if (!aptitudeIsGeneral)
        nat
            ? EntranceSubjectMeta.satAptitudeNatural
            : EntranceSubjectMeta.satAptitudeSocial,
      if (!englishIsGeneral)
        nat ? EntranceSubjectMeta.englishNatural : EntranceSubjectMeta.englishSocial,
      if (!mathIsGeneral)
        nat
            ? EntranceSubjectMeta.mathematicsNatural
            : EntranceSubjectMeta.mathematicsSocial,
      if (nat) ...[
        EntranceSubjectMeta.physics,
        EntranceSubjectMeta.chemistry,
        EntranceSubjectMeta.biology,
      ] else ...[
        EntranceSubjectMeta.history,
        EntranceSubjectMeta.geography,
        EntranceSubjectMeta.economics,
      ],
    ];
  }
}

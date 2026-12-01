import 'package:material_ui/material_ui.dart';

const List<String> kSubjects = ['Physics', 'Chemistry', 'Math', 'Biology'];

String normalizeSubject(String raw) {
  final lower = raw.trim().toLowerCase();
  return switch (lower) {
    'physics' || 'phy' || 'phys' => 'Physics',
    'chemistry' || 'chem' => 'Chemistry',
    'math' || 'maths' || 'mathematics' => 'Math',
    'biology' || 'bio' => 'Biology',
    _ => raw.trim(),
  };
}

IconData subjectIcon(String subject) => switch (normalizeSubject(subject)) {
      'Physics' => Icons.bolt_outlined,
      'Chemistry' => Icons.science_outlined,
      'Math' => Icons.functions,
      'Biology' => Icons.biotech_outlined,
      _ => Icons.menu_book_outlined,
    };

Color subjectAccentColor(String subject) => switch (normalizeSubject(subject)) {
      'Physics' => Colors.indigo,
      'Chemistry' => Colors.deepOrange,
      'Math' => Colors.teal,
      'Biology' => Colors.green,
      _ => Colors.blueGrey,
    };

String subjectShortCode(String subject) => switch (normalizeSubject(subject)) {
      'Physics' => 'P',
      'Chemistry' => 'C',
      'Math' => 'M',
      'Biology' => 'B',
      _ => subject.isNotEmpty ? subject[0].toUpperCase() : '?',
    };

class Chapter {
  final int? id;
  final String subject;
  final String name;
  final int valuationMarks;
  final double estHours;
  final double completedHours;
  final double masteryPct;
  final String content;

  const Chapter({
    this.id,
    required this.subject,
    required this.name,
    required this.valuationMarks,
    required this.estHours,
    this.completedHours = 0.0,
    this.masteryPct = 0.0,
    this.content = '',
  });

  double get valuationRatio => estHours > 0 ? valuationMarks / estHours : 0.0;

  Chapter copyWith({
    int? id,
    String? subject,
    String? name,
    int? valuationMarks,
    double? estHours,
    double? completedHours,
    double? masteryPct,
    String? content,
  }) {
    return Chapter(
      id: id ?? this.id,
      subject: subject ?? this.subject,
      name: name ?? this.name,
      valuationMarks: valuationMarks ?? this.valuationMarks,
      estHours: estHours ?? this.estHours,
      completedHours: completedHours ?? this.completedHours,
      masteryPct: masteryPct ?? this.masteryPct,
      content: content ?? this.content,
    );
  }

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'subject': subject,
    'name': name,
    'valuation_marks': valuationMarks,
    'est_hours': estHours,
    'completed_hours': completedHours,
    'mastery_pct': masteryPct,
    'content': content,
  };

  factory Chapter.fromMap(Map<String, dynamic> map) => Chapter(
    id: map['id'] as int?,
    subject: normalizeSubject(map['subject'] as String),
    name: map['name'] as String,
    valuationMarks: (map['valuation_marks'] as num).toInt(),
    estHours: (map['est_hours'] as num).toDouble(),
    completedHours: (map['completed_hours'] as num?)?.toDouble() ?? 0.0,
    masteryPct: (map['mastery_pct'] as num?)?.toDouble() ?? 0.0,
    content: (map['content'] as String?) ?? '',
  );
}

class Question {
  final int? id;
  final int chapterId;
  final String questionTex;
  final String optA;
  final String optB;
  final String optC;
  final String optD;
  final int correctIdx;
  final String explanationTex;
  final int marks;

  const Question({
    this.id,
    required this.chapterId,
    required this.questionTex,
    required this.optA,
    required this.optB,
    required this.optC,
    required this.optD,
    required this.correctIdx,
    required this.explanationTex,
    this.marks = 1,
  });

  List<String> get options => [optA, optB, optC, optD];

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'chapter_id': chapterId,
    'question_tex': questionTex,
    'opt_a': optA,
    'opt_b': optB,
    'opt_c': optC,
    'opt_d': optD,
    'correct_idx': correctIdx,
    'explanation_tex': explanationTex,
    'marks': marks,
  };

  factory Question.fromMap(Map<String, dynamic> map) => Question(
    id: map['id'] as int?,
    chapterId: (map['chapter_id'] as num).toInt(),
    questionTex: map['question_tex'] as String,
    optA: map['opt_a'] as String,
    optB: map['opt_b'] as String,
    optC: map['opt_c'] as String,
    optD: map['opt_d'] as String,
    correctIdx: (map['correct_idx'] as num).toInt(),
    explanationTex: map['explanation_tex'] as String,
    marks: (map['marks'] as num?)?.toInt() ?? 1,
  );
}

class ExamAttempt {
  final int? id;
  final String title;
  final String date;
  final double score;
  final double totalMarks;
  final String chapterBreakdownJson;

  const ExamAttempt({
    this.id,
    required this.title,
    required this.date,
    required this.score,
    required this.totalMarks,
    required this.chapterBreakdownJson,
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'date': date,
    'score': score,
    'total_marks': totalMarks,
    'chapter_breakdown_json': chapterBreakdownJson,
  };

  factory ExamAttempt.fromMap(Map<String, dynamic> map) => ExamAttempt(
    id: map['id'] as int?,
    title: map['title'] as String,
    date: map['date'] as String,
    score: (map['score'] as num).toDouble(),
    totalMarks: (map['total_marks'] as num).toDouble(),
    chapterBreakdownJson: map['chapter_breakdown_json'] as String,
  );
}

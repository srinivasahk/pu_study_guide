import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import '../widgets/math_markdown.dart';

enum _ExamStage { setup, active, report }

class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  static const List<String> _scopes = ['All (PCMB)', ...kSubjects];

  _ExamStage _stage = _ExamStage.setup;
  bool _loading = true;

  List<Chapter> _chapters = [];
  List<Question> _allQuestions = [];
  List<ExamAttempt> _attempts = [];

  // Generator settings
  String _scope = 'All (PCMB)';
  int _questionCount = 10;
  bool _negativeMarking = false;

  // Active exam state
  List<Question> _paper = [];
  final Map<int, int> _answers = {};
  int _currentIdx = 0;
  int _remainingSeconds = 0;
  Timer? _timer;

  // Report state
  ExamAttempt? _activeReport;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    final chapters = await DatabaseHelper.instance.getChapters();
    final questions = await DatabaseHelper.instance.getQuestions();
    final attempts = await DatabaseHelper.instance.getExamAttempts();
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      _allQuestions = questions;
      _attempts = attempts;
      _loading = false;
      final maxQ = _filteredPool().length;
      if (maxQ > 0) _questionCount = min(_questionCount, maxQ).clamp(1, maxQ);
    });
  }

  List<Question> _filteredPool() {
    if (_scope == 'All (PCMB)') return List<Question>.from(_allQuestions);
    final ids = _chapters
        .where((c) => c.subject == _scope && c.id != null)
        .map((c) => c.id!)
        .toSet();
    return _allQuestions.where((q) => ids.contains(q.chapterId)).toList();
  }

  void _startExam() {
    final pool = _filteredPool();
    if (pool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No questions available for selected scope.')),
      );
      return;
    }
    pool.shuffle(Random());
    final count = _questionCount.clamp(1, pool.length);
    final paper = pool.take(count).toList();

    _timer?.cancel();
    setState(() {
      _paper = paper;
      _answers.clear();
      _currentIdx = 0;
      _remainingSeconds = count * 120; // 2 mins per question
      _stage = _ExamStage.active;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        _submitExam();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _submitExam() async {
    _timer?.cancel();
    final chapterMap = {for (final c in _chapters) if (c.id != null) c.id!: c};
    final chapterStats = <int, Map<String, dynamic>>{};

    var score = 0.0;
    var totalMarks = 0.0;

    for (var i = 0; i < _paper.length; i++) {
      final q = _paper[i];
      final ch = chapterMap[q.chapterId];
      totalMarks += q.marks;

      final stat = chapterStats.putIfAbsent(
        q.chapterId,
        () => {
          'chapter_id': q.chapterId,
          'name': ch?.name ?? 'Chapter ${q.chapterId}',
          'subject': ch?.subject ?? '',
          'valuation_marks': ch?.valuationMarks ?? 0,
          'paper_marks': 0.0,
          'earned': 0.0,
        },
      );
      stat['paper_marks'] = (stat['paper_marks'] as double) + q.marks;

      final picked = _answers[i];
      if (picked != null) {
        final delta = picked == q.correctIdx
            ? q.marks.toDouble()
            : (_negativeMarking ? -0.25 : 0.0);
        score += delta;
        stat['earned'] = (stat['earned'] as double) + delta;
      }
    }

    final attempt = ExamAttempt(
      title: '$_scope Exam (${_paper.length} Qs${_negativeMarking ? ', -0.25' : ''})',
      date: DateTime.now().toIso8601String().split('T').first,
      score: score,
      totalMarks: totalMarks,
      chapterBreakdownJson: jsonEncode(chapterStats.values.toList()),
    );

    await DatabaseHelper.instance.insertExamAttempt(attempt);
    final attempts = await DatabaseHelper.instance.getExamAttempts();
    if (!mounted) return;
    setState(() {
      _attempts = attempts;
      _activeReport = attempt;
      _stage = _ExamStage.report;
    });
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget _buildSetup() {
    final poolSize = _filteredPool().length;
    final sliderMax = max(1, min(poolSize, 60));
    final count = _questionCount.clamp(1, sliderMax);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Generate PUC1 Mock Exam',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final scope in _scopes)
                      ChoiceChip(
                        label: Text(scope),
                        selected: _scope == scope,
                        onSelected: (_) {
                          setState(() {
                            _scope = scope;
                            final maxQ = min(_filteredPool().length, 60);
                            if (maxQ > 0) {
                              _questionCount = _questionCount.clamp(1, maxQ);
                            }
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Questions: ${poolSize == 0 ? 0 : count} / $poolSize available  •  ${count * 2} min',
                ),
                if (sliderMax > 1)
                  Slider(
                    value: count.toDouble(),
                    min: 1,
                    max: sliderMax.toDouble(),
                    divisions: sliderMax - 1,
                    label: '$count',
                    onChanged: (v) => setState(() => _questionCount = v.round()),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Negative Marking (-0.25)'),
                  subtitle: const Text('Deduct 0.25 marks per wrong answer'),
                  value: _negativeMarking,
                  onChanged: (v) => setState(() => _negativeMarking = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: poolSize == 0 ? null : _startExam,
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start Timed Exam'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Past Attempts', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (_attempts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No exam attempts yet.'),
            ),
          )
        else
          for (final a in _attempts)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(a.title),
                subtitle: Text(a.date),
                trailing: Text(
                  '${a.score.toStringAsFixed(2)} / ${a.totalMarks.toStringAsFixed(0)}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                onTap: () => setState(() {
                  _activeReport = a;
                  _stage = _ExamStage.report;
                }),
              ),
            ),
      ],
    );
  }

  Widget _buildActiveExam() {
    final q = _paper[_currentIdx];
    final selected = _answers[_currentIdx];
    const labels = ['A', 'B', 'C', 'D'];
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        Container(
          color: colors.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _paper.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${i + 1}'),
                      selected: i == _currentIdx,
                      avatar: _answers.containsKey(i)
                          ? const Icon(Icons.check, size: 14)
                          : null,
                      onSelected: (_) => setState(() => _currentIdx = i),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Question ${_currentIdx + 1} of ${_paper.length}'),
                  Text('${q.marks} mark(s)'),
                ],
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: MathText(
                    q.questionTex,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(fontSize: 16, height: 1.45),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < 4; i++)
                Card(
                  color: selected == i ? colors.primaryContainer : null,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      if (selected == i) {
                        _answers.remove(_currentIdx);
                      } else {
                        _answers[_currentIdx] = i;
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            child: Text(
                              labels[i],
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: MathText(
                              q.options[i],
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              OutlinedButton(
                onPressed:
                    _currentIdx > 0 ? () => setState(() => _currentIdx--) : null,
                child: const Text('Prev'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _currentIdx + 1 < _paper.length
                    ? () => setState(() => _currentIdx++)
                    : null,
                child: const Text('Next'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _submitExam,
                child: const Text('Submit'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReport() {
    final report = _activeReport!;
    final breakdown = (jsonDecode(report.chapterBreakdownJson) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final pct = report.totalMarks > 0
        ? ((report.score / report.totalMarks) * 100).clamp(0.0, 100.0)
        : 0.0;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.title, style: Theme.of(context).textTheme.titleMedium),
                Text(report.date, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                Text(
                  'Score: ${report.score.toStringAsFixed(2)} / ${report.totalMarks.toStringAsFixed(0)} '
                  '(${pct.toStringAsFixed(1)}%)',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: pct / 100.0),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Chapter Valuation Report',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        for (final row in breakdown)
          Builder(builder: (context) {
            final earned = (row['earned'] as num).toDouble();
            final valMarks = (row['valuation_marks'] as num).toInt();
            final paperMarks = (row['paper_marks'] as num?)?.toDouble() ?? 0.0;
            final ratio =
                valMarks > 0 ? (earned / valMarks).clamp(0.0, 1.0) : 0.0;
            final subj = (row['subject'] as String?) ?? '';
            final accent = subjectAccentColor(subj);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 11,
                                backgroundColor: accent.withValues(alpha: 0.16),
                                child: Text(
                                  subjectShortCode(subj),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$subj • ${row['name']}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${earned.toStringAsFixed(2)} / $valMarks val marks',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Paper subtotal: ${earned.toStringAsFixed(2)} / ${paperMarks.toStringAsFixed(0)} marks',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: ratio),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => setState(() => _stage = _ExamStage.setup),
          child: const Text('Back to Exam Generator'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _stage == _ExamStage.report ? 'Valuation Report' : 'Exam Papers',
        ),
        actions: [
          if (_stage == _ExamStage.active)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Chip(
                  avatar: const Icon(Icons.timer, size: 16),
                  label: Text(_formatTime(_remainingSeconds)),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : switch (_stage) {
              _ExamStage.setup => _buildSetup(),
              _ExamStage.active => _buildActiveExam(),
              _ExamStage.report => _buildReport(),
            },
    );
  }
}

import 'package:material_ui/material_ui.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import '../widgets/math_markdown.dart';

class QuizScreen extends StatefulWidget {
  final int? initialChapterId;

  const QuizScreen({super.key, this.initialChapterId});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<Chapter> _chapters = [];
  String _subjectFilter = 'All';
  Chapter? _selectedChapter;
  List<Question> _questions = [];
  int _qIndex = 0;
  int? _selectedIdx;
  int _correctCount = 0;
  int _answeredCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  List<Chapter> get _visibleChapters => _subjectFilter == 'All'
      ? _chapters
      : _chapters.where((c) => c.subject == _subjectFilter).toList();

  Future<void> _loadChapters() async {
    final chapters = await DatabaseHelper.instance.getChapters();
    if (!mounted) return;
    Chapter? initial;
    if (widget.initialChapterId != null) {
      initial = chapters.where((c) => c.id == widget.initialChapterId).firstOrNull;
    }
    initial ??= chapters.firstOrNull;

    setState(() {
      _chapters = chapters;
      if (initial != null && widget.initialChapterId != null) {
        _subjectFilter = initial.subject;
      }
      _loading = false;
    });
    if (initial != null) {
      await _selectChapter(initial);
    }
  }

  Future<void> _selectSubjectFilter(String subj) async {
    setState(() => _subjectFilter = subj);
    final visible = _visibleChapters;
    if (visible.isEmpty) {
      setState(() {
        _selectedChapter = null;
        _questions = [];
      });
    } else if (_selectedChapter == null ||
        !visible.any((c) => c.id == _selectedChapter!.id)) {
      await _selectChapter(visible.first);
    }
  }

  Future<void> _selectChapter(Chapter chapter) async {
    final questions =
        await DatabaseHelper.instance.getQuestions(chapterId: chapter.id);
    if (!mounted) return;
    setState(() {
      _selectedChapter = chapter;
      _questions = questions;
      _qIndex = 0;
      _selectedIdx = null;
      _correctCount = 0;
      _answeredCount = 0;
    });
  }

  Future<void> _submitAnswer(int idx) async {
    if (_selectedIdx != null || _selectedChapter == null) return;
    final q = _questions[_qIndex];
    final isCorrect = idx == q.correctIdx;
    final newAnswered = _answeredCount + 1;
    final newCorrect = _correctCount + (isCorrect ? 1 : 0);
    final newMastery = (newCorrect / newAnswered) * 100.0;
    final updatedChapter = _selectedChapter!.copyWith(masteryPct: newMastery);

    setState(() {
      _selectedIdx = idx;
      _answeredCount = newAnswered;
      _correctCount = newCorrect;
      _selectedChapter = updatedChapter;
      _chapters = _chapters
          .map((c) => c.id == updatedChapter.id ? updatedChapter : c)
          .toList();
    });

    await DatabaseHelper.instance.updateChapter(updatedChapter);
  }

  void _nextOrRestart() {
    setState(() {
      if (_qIndex + 1 < _questions.length) {
        _qIndex++;
        _selectedIdx = null;
      } else {
        _qIndex = 0;
        _selectedIdx = null;
        _correctCount = 0;
        _answeredCount = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleChapters = _visibleChapters;
    final q = _questions.isNotEmpty ? _questions[_qIndex] : null;
    const labels = ['A', 'B', 'C', 'D'];
    final filters = ['All', ...kSubjects];

    return Scaffold(
      appBar: AppBar(title: const Text('Practice Q&A')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _chapters.isEmpty
              ? const Center(child: Text('No chapters available.'))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final f in filters)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(f),
                                selected: _subjectFilter == f,
                                onSelected: (_) => _selectSubjectFilter(f),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (visibleChapters.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 48),
                        child: Center(child: Text('No chapters in this subject.')),
                      )
                    else ...[
                      DropdownButtonFormField<int>(
                        key: ValueKey('$_subjectFilter-${_selectedChapter?.id}'),
                        initialValue: _selectedChapter?.id,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Chapter',
                          border: OutlineInputBorder(),
                        ),
                        items: visibleChapters
                            .map((c) => DropdownMenuItem<int>(
                                  value: c.id,
                                  child: Text(
                                    '${c.subject} • ${c.name} (${c.masteryPct.toStringAsFixed(0)}%)',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (id) {
                          final idx = visibleChapters.indexWhere((c) => c.id == id);
                          if (idx != -1) _selectChapter(visibleChapters[idx]);
                        },
                      ),
                      const SizedBox(height: 12),
                      if (q == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 48),
                          child: Center(child: Text('No questions in this chapter.')),
                        )
                      else ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Question ${_qIndex + 1} / ${_questions.length}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              '${q.marks} mark(s) • Mastery ${_selectedChapter!.masteryPct.toStringAsFixed(0)}%',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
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
                          Builder(builder: (context) {
                            final answered = _selectedIdx != null;
                            final isCorrect = i == q.correctIdx;
                            final isSelected = i == _selectedIdx;
                            Color? cardColor;
                            IconData? trailingIcon;
                            Color? iconColor;

                            if (answered && isCorrect) {
                              cardColor = Colors.green.shade50;
                              trailingIcon = Icons.check_circle;
                              iconColor = Colors.green;
                            } else if (answered && isSelected && !isCorrect) {
                              cardColor = Colors.red.shade50;
                              trailingIcon = Icons.cancel;
                              iconColor = Colors.red;
                            }

                            return Card(
                              color: cardColor,
                              margin: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: answered ? null : () => _submitAnswer(i),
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
                                      if (trailingIcon != null)
                                        Icon(trailingIcon, color: iconColor),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        if (_selectedIdx != null) ...[
                          const SizedBox(height: 8),
                          Card(
                            color: _selectedIdx == q.correctIdx
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedIdx == q.correctIdx
                                        ? 'Correct!'
                                        : 'Incorrect',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: _selectedIdx == q.correctIdx
                                              ? Colors.green.shade800
                                              : Colors.red.shade800,
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  MathText(
                                    q.explanationTex,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 14.5, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _nextOrRestart,
                            child: Text(
                              _qIndex + 1 < _questions.length
                                  ? 'Next Question'
                                  : 'Restart Chapter Quiz',
                            ),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
    );
  }
}

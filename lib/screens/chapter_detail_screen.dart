import 'package:material_ui/material_ui.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import '../widgets/math_markdown.dart';
import 'quiz_screen.dart';

class ChapterDetailScreen extends StatefulWidget {
  final Chapter chapter;

  const ChapterDetailScreen({super.key, required this.chapter});

  @override
  State<ChapterDetailScreen> createState() => _ChapterDetailScreenState();
}

class _ChapterDetailScreenState extends State<ChapterDetailScreen> {
  late Chapter _chapter;
  int _questionCount = 0;

  @override
  void initState() {
    super.initState();
    _chapter = widget.chapter;
    _loadQuestionCount();
  }

  Future<void> _loadQuestionCount() async {
    if (_chapter.id == null) return;
    final qs = await DatabaseHelper.instance.getQuestions(chapterId: _chapter.id);
    if (!mounted) return;
    setState(() => _questionCount = qs.length);
  }

  Future<void> _refreshChapter() async {
    final all = await DatabaseHelper.instance.getChapters();
    final updated = all.where((c) => c.id == _chapter.id).firstOrNull;
    if (!mounted || updated == null) return;
    setState(() => _chapter = updated);
    await _loadQuestionCount();
  }

  Future<void> _logHours() async {
    final ctrl = TextEditingController(text: '1.0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Study Hours'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Add Completed Hours',
            helperText:
                'Current: ${_chapter.completedHours.toStringAsFixed(1)} / ${_chapter.estHours.toStringAsFixed(1)} h',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final add = double.tryParse(ctrl.text.trim());
              if (add == null || add <= 0) return;
              final updated = _chapter.copyWith(
                completedHours: _chapter.completedHours + add,
              );
              await DatabaseHelper.instance.updateChapter(updated);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Log'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == true) await _refreshChapter();
  }

  Future<void> _editContent() async {
    final ctrl = TextEditingController(text: _chapter.content);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Chapter Notes'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: ctrl,
            maxLines: 14,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: r'Markdown + inline $LaTeX$ notes...',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final updated = _chapter.copyWith(content: ctrl.text.trim());
              await DatabaseHelper.instance.updateChapter(updated);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == true) await _refreshChapter();
  }

  @override
  Widget build(BuildContext context) {
    final accent = subjectAccentColor(_chapter.subject);
    final progress = _chapter.estHours > 0
        ? (_chapter.completedHours / _chapter.estHours).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_chapter.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_alarm),
            tooltip: 'Log Hours',
            onPressed: _logHours,
          ),
          IconButton(
            icon: const Icon(Icons.edit_note),
            tooltip: 'Edit Notes',
            onPressed: _editContent,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: accent.withValues(alpha: 0.15),
                        foregroundColor: accent,
                        child: Icon(subjectIcon(_chapter.subject), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _chapter.subject,
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              _chapter.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        label: Text('${_chapter.valuationMarks} marks'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text(
                          '${_chapter.completedHours.toStringAsFixed(1)}/${_chapter.estHours.toStringAsFixed(1)} h',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text('Mastery ${_chapter.masteryPct.toStringAsFixed(0)}%'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text('$_questionCount MCQs'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: progress),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _chapter.content.trim().isEmpty
                  ? Column(
                      children: [
                        const Text('No study notes added for this chapter yet.'),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _editContent,
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Add Notes'),
                        ),
                      ],
                    )
                  : MathMarkdownView(markdown: _chapter.content),
            ),
          ),
        ],
      ),
      floatingActionButton: _chapter.id == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => QuizScreen(initialChapterId: _chapter.id),
                  ),
                );
                await _refreshChapter();
              },
              icon: const Icon(Icons.quiz),
              label: const Text('Practice Q&A'),
            ),
    );
  }
}

import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import 'chapter_detail_screen.dart';

class ChaptersScreen extends StatefulWidget {
  const ChaptersScreen({super.key});

  @override
  State<ChaptersScreen> createState() => _ChaptersScreenState();
}

class _ChaptersScreenState extends State<ChaptersScreen> {
  List<Chapter> _chapters = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadChapters();
  }

  Future<void> _loadChapters() async {
    final chapters = await DatabaseHelper.instance.getChapters();
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      _loading = false;
    });
  }

  Future<void> _importJson() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final jsonStr = utf8.decode(await file.readAsBytes());
      final count = await DatabaseHelper.instance.importSyllabusJson(jsonStr);
      await _loadChapters();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported/updated $count chapter(s)')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  Future<void> _reloadPdfSyllabus() async {
    try {
      final count = await DatabaseHelper.instance.reloadDefaultSyllabus();
      await _loadChapters();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Synced $count PUC1 chapters from PDF syllabus')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sync failed: $e')),
      );
    }
  }

  Future<void> _showChapterDialog({
    Chapter? existing,
    String defaultSubject = 'Physics',
  }) async {
    var subject = existing?.subject ?? defaultSubject;
    if (!kSubjects.contains(subject)) subject = kSubjects.first;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final marksCtrl =
        TextEditingController(text: existing?.valuationMarks.toString() ?? '6');
    final hoursCtrl =
        TextEditingController(text: existing?.estHours.toString() ?? '6.0');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Chapter' : 'Edit Chapter'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: subject,
                  decoration: const InputDecoration(labelText: 'Subject'),
                  items: [
                    for (final s in kSubjects)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => subject = v);
                  },
                ),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Chapter Name'),
                ),
                TextField(
                  controller: marksCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Valuation Marks'),
                ),
                TextField(
                  controller: hoursCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Estimated Hours'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: contentCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Chapter Notes (Markdown + \$LaTeX\$)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final marks = int.tryParse(marksCtrl.text.trim());
                final hours = double.tryParse(hoursCtrl.text.trim());
                if (name.isEmpty || marks == null || hours == null || hours <= 0) {
                  return;
                }

                final chapter = Chapter(
                  id: existing?.id,
                  subject: subject,
                  name: name,
                  valuationMarks: marks,
                  estHours: hours,
                  completedHours: existing?.completedHours ?? 0.0,
                  masteryPct: existing?.masteryPct ?? 0.0,
                  content: contentCtrl.text.trim(),
                );
                if (existing == null) {
                  await DatabaseHelper.instance.insertChapter(chapter);
                } else {
                  await DatabaseHelper.instance.updateChapter(chapter);
                }
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    marksCtrl.dispose();
    hoursCtrl.dispose();
    contentCtrl.dispose();
    if (saved == true) _loadChapters();
  }

  Future<void> _showLogHoursDialog(Chapter chapter) async {
    final ctrl = TextEditingController(text: '1.0');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Hours — ${chapter.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Add Completed Hours',
            helperText:
                'Current: ${chapter.completedHours.toStringAsFixed(1)} / ${chapter.estHours.toStringAsFixed(1)} h',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final add = double.tryParse(ctrl.text.trim());
              if (add == null || add <= 0) return;
              await DatabaseHelper.instance.updateChapter(
                chapter.copyWith(completedHours: chapter.completedHours + add),
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Log'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == true) _loadChapters();
  }

  Widget _buildSubjectList(String subject) {
    final items = _chapters.where((c) => c.subject == subject).toList();
    if (items.isEmpty) {
      return Center(child: Text('No $subject chapters yet.'));
    }
    final accent = subjectAccentColor(subject);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final c = items[index];
        final progress =
            c.estHours > 0 ? (c.completedHours / c.estHours).clamp(0.0, 1.0) : 0.0;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ChapterDetailScreen(chapter: c),
                ),
              );
              _loadChapters();
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.menu_book_outlined),
                        tooltip: 'View Chapter Notes',
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => ChapterDetailScreen(chapter: c),
                            ),
                          );
                          _loadChapters();
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_alarm),
                        tooltip: 'Log Completed Hours',
                        onPressed: () => _showLogHoursDialog(c),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit Chapter',
                        onPressed: () => _showChapterDialog(existing: c),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete Chapter',
                        onPressed: () async {
                          if (c.id != null) {
                            await DatabaseHelper.instance.deleteChapter(c.id!);
                            _loadChapters();
                          }
                        },
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        label: Text('${c.valuationMarks} marks'),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text(
                          '${c.completedHours.toStringAsFixed(1)}/${c.estHours.toStringAsFixed(1)} h',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text('Mastery ${c.masteryPct.toStringAsFixed(0)}%'),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (c.content.trim().isNotEmpty)
                        Chip(
                          avatar: Icon(Icons.description_outlined, size: 14, color: accent),
                          label: const Text('PDF Notes'),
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
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: kSubjects.length,
      child: Builder(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            title: const Text('PUC1 Chapters'),
            actions: [
              IconButton(
                icon: const Icon(Icons.sync),
                tooltip: 'Sync PDF Syllabus',
                onPressed: _reloadPdfSyllabus,
              ),
              IconButton(
                icon: const Icon(Icons.upload_file),
                tooltip: 'Import JSON',
                onPressed: _importJson,
              ),
            ],
            bottom: TabBar(
              isScrollable: false,
              tabs: [
                for (final subj in kSubjects)
                  Tab(
                    icon: Icon(subjectIcon(subj), size: 18),
                    text: subj,
                  ),
              ],
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  children: [
                    for (final subj in kSubjects) _buildSubjectList(subj),
                  ],
                ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              final tabIndex = DefaultTabController.of(ctx).index;
              _showChapterDialog(defaultSubject: kSubjects[tabIndex]);
            },
            tooltip: 'Add Chapter',
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );
  }
}

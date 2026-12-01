import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import 'chapter_detail_screen.dart';

class StudyPlanScreen extends StatefulWidget {
  const StudyPlanScreen({super.key});

  @override
  State<StudyPlanScreen> createState() => _StudyPlanScreenState();
}

class _PlanSlot {
  final Chapter chapter;
  final double allocatedHours;
  final double marksPerRemHour;

  const _PlanSlot({
    required this.chapter,
    required this.allocatedHours,
    required this.marksPerRemHour,
  });
}

class _StudyPlanScreenState extends State<StudyPlanScreen> {
  List<Chapter> _chapters = [];
  final Set<String> _selectedSubjects = Set<String>.from(kSubjects);
  double _dailyHours = 4.0;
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

  List<Chapter> get _filteredChapters => _chapters
      .where((c) => _selectedSubjects.contains(c.subject))
      .toList();

  List<List<_PlanSlot>> _generateSchedule() {
    final queue = _filteredChapters
        .map((c) => (chapter: c, remaining: c.estHours - c.completedHours))
        .where((e) => e.remaining > 0.01)
        .map((e) => (
              chapter: e.chapter,
              remaining: e.remaining,
              priority: e.chapter.valuationMarks / e.remaining,
            ))
        .toList()
      ..sort((a, b) {
        final cmp = b.priority.compareTo(a.priority);
        return cmp != 0
            ? cmp
            : b.chapter.valuationMarks.compareTo(a.chapter.valuationMarks);
      });

    final days = <List<_PlanSlot>>[];
    var idx = 0;
    var rem = queue.isNotEmpty ? queue[0].remaining : 0.0;

    while (idx < queue.length) {
      var dayCap = _dailyHours;
      final slots = <_PlanSlot>[];

      while (dayCap > 0.01 && idx < queue.length) {
        final item = queue[idx];
        final alloc = min(dayCap, rem);
        slots.add(_PlanSlot(
          chapter: item.chapter,
          allocatedHours: alloc,
          marksPerRemHour: item.priority,
        ));
        dayCap -= alloc;
        rem -= alloc;

        if (rem <= 0.01) {
          idx++;
          if (idx < queue.length) rem = queue[idx].remaining;
        }
      }
      days.add(slots);
    }
    return days;
  }

  void _toggleSubject(String subject) {
    setState(() {
      if (_selectedSubjects.contains(subject)) {
        if (_selectedSubjects.length > 1) {
          _selectedSubjects.remove(subject);
        }
      } else {
        _selectedSubjects.add(subject);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredChapters;
    final schedule = _generateSchedule();
    final totalRemHours = filtered.fold<double>(
      0.0,
      (sum, c) => sum + max(0.0, c.estHours - c.completedHours),
    );
    final totalMarks = filtered.fold<int>(0, (sum, c) => sum + c.valuationMarks);
    final allSelected = _selectedSubjects.length == kSubjects.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PUC1 Study Plan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _loadChapters,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Daily Study Hours: ${_dailyHours.toStringAsFixed(1)} h',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${schedule.length} day(s) • ${totalRemHours.toStringAsFixed(1)} h left',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        Slider(
                          value: _dailyHours,
                          min: 1.0,
                          max: 12.0,
                          divisions: 22,
                          label: '${_dailyHours.toStringAsFixed(1)} h',
                          onChanged: (v) => setState(() => _dailyHours = v),
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            FilterChip(
                              label: const Text('All (PCMB)'),
                              selected: allSelected,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => setState(() {
                                _selectedSubjects
                                  ..clear()
                                  ..addAll(kSubjects);
                              }),
                            ),
                            for (final subj in kSubjects)
                              FilterChip(
                                avatar: CircleAvatar(
                                  backgroundColor:
                                      subjectAccentColor(subj).withValues(alpha: 0.2),
                                  child: Text(
                                    subjectShortCode(subj),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: subjectAccentColor(subj),
                                    ),
                                  ),
                                ),
                                label: Text(subj),
                                selected: _selectedSubjects.contains(subj),
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => _toggleSubject(subj),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${filtered.length} chapters • $totalMarks total valuation marks',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: schedule.isEmpty
                      ? const Center(child: Text('All selected chapters completed!'))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          itemCount: schedule.length,
                          itemBuilder: (context, dayIdx) {
                            final slots = schedule[dayIdx];
                            final dayTotal = slots.fold<double>(
                              0.0,
                              (s, e) => s + e.allocatedHours,
                            );
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Day ${dayIdx + 1}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(fontWeight: FontWeight.bold),
                                        ),
                                        Text('${dayTotal.toStringAsFixed(1)} h'),
                                      ],
                                    ),
                                    const Divider(),
                                    for (final slot in slots)
                                      Builder(builder: (context) {
                                        final accent =
                                            subjectAccentColor(slot.chapter.subject);
                                        return ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          onTap: () async {
                                            await Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) => ChapterDetailScreen(
                                                  chapter: slot.chapter,
                                                ),
                                              ),
                                            );
                                            _loadChapters();
                                          },
                                          leading: CircleAvatar(
                                            radius: 15,
                                            backgroundColor:
                                                accent.withValues(alpha: 0.16),
                                            child: Text(
                                              subjectShortCode(slot.chapter.subject),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                          title: Text(slot.chapter.name),
                                          subtitle: Text(
                                            '${slot.chapter.subject} • ${slot.chapter.valuationMarks} marks • '
                                            '${slot.marksPerRemHour.toStringAsFixed(2)} marks/rem hr',
                                          ),
                                          trailing: Text(
                                            '${slot.allocatedHours.toStringAsFixed(1)} h',
                                            style: Theme.of(context).textTheme.titleSmall,
                                          ),
                                        );
                                      }),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

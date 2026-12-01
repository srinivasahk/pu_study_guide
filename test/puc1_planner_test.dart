import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puc1_planner/models/models.dart';
import 'package:puc1_planner/widgets/math_markdown.dart';

void main() {
  test('assets/puc1_syllabus.json covers all 4 PDF subjects with notes and MCQs', () {
    final file = File('assets/puc1_syllabus.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final chapters = decoded['chapters'] as List<dynamic>;
    expect(chapters.length, 59);

    final counts = <String, int>{};
    var totalQuestions = 0;

    for (final raw in chapters) {
      final c = raw as Map<String, dynamic>;
      final subject = normalizeSubject(c['subject'] as String);
      counts[subject] = (counts[subject] ?? 0) + 1;
      expect((c['content'] as String).trim().length, greaterThan(100));

      final qs = c['questions'] as List<dynamic>;
      expect(qs.length, greaterThanOrEqualTo(3));
      totalQuestions += qs.length;
    }

    expect(counts['Physics'], 14);
    expect(counts['Chemistry'], 7);
    expect(counts['Math'], 16);
    expect(counts['Biology'], 22);
    expect(totalQuestions, 177);
  });

  test('Chapter serialization preserves content and normalizes subject', () {
    const ch = Chapter(
      id: 1,
      subject: 'Biology',
      name: '1. The Living World',
      valuationMarks: 3,
      estHours: 4.0,
      content: '# Notes\n- **Metabolism** is a defining property.',
    );

    final map = ch.toMap();
    final roundTrip = Chapter.fromMap({...map, 'subject': 'Bio'});
    expect(roundTrip.subject, 'Biology');
    expect(roundTrip.content, ch.content);
    expect(normalizeSubject('Maths'), 'Math');
    expect(normalizeSubject('Chem'), 'Chemistry');
  });

  testWidgets('MathMarkdownView and MathText render without errors', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                MathMarkdownView(
                  markdown: '# 1. Test\n\n## Core\n- **Formula:** \$E = mc^2\$\n\n\$\$a^2 + b^2 = c^2\$\$',
                ),
                MathText(r'Find $\sin^2 x + \cos^2 x$.'),
                MathText(r'\frac{v_0^2}{2g}'),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}

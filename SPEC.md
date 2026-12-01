# App Spec: PUC1 Planner (Flutter)

## Architecture & Packages
- Offline-first SQLite via `sqflite` + `path` (`puc1_planner.db`).
- Math & Markdown rendering via `flutter_math_fork` + `lib/widgets/math_markdown.dart` (supports mixed prose + inline `$...$` / display `$$...$$` LaTeX and legacy pure LaTeX).
- Bulk JSON import via `file_picker` + `dart:convert`.
- State: `StatefulWidget` + singleton `DatabaseHelper` in `lib/db/database_helper.dart`.
- Material 3 theme (`useMaterial3: true`), indigo/teal palette with distinct accents per subject.

## Subjects & PDF-Aligned Syllabus (`assets/puc1_syllabus.json`)
- **Physics** (14 chapters — `011stPUPhysicsPart-1Final.pdf`, `021stPUPhysicsPart-2Final.pdf`)
- **Chemistry** (7 units — `Science-NCERT-Class-XI-Chemistry_removed.pdf`)
- **Math** (16 chapters — `ncert-books-for-class-11-maths.pdf`)
- **Biology** (22 chapters — `NCERT-Class-11-Biology.pdf`)

## Folder Structure
- `lib/main.dart`: `Puc1PlannerApp` + `BottomNavigationBar` with 4 tabs (Study Plan, Chapters, Practice Q&A, Exam Papers).
- `lib/models/models.dart`: `kSubjects`, subject helpers, `Chapter` (with `content`), `Question`, `ExamAttempt`.
- `lib/db/database_helper.dart`: SQLite tables (`chapters`, `questions`, `exam_attempts`), PDF syllabus seeding/sync, upsert JSON import.
- `lib/widgets/math_markdown.dart`: `MathText` and `MathMarkdownView` renderers.
- `lib/screens/study_plan_screen.dart`: Daily schedule sorted by chapter valuation (`valuation_marks / remaining_hours`) with multi-subject PCMB filter chips.
- `lib/screens/chapters_screen.dart`: 4-subject tabs (Physics, Chemistry, Math, Biology), PDF notes badge, chapter CRUD, hour logging, Sync PDF Syllabus & Import JSON actions.
- `lib/screens/chapter_detail_screen.dart`: Full PDF-aligned chapter notes viewer/editor with quick hour logging and direct Practice Q&A launch.
- `lib/screens/quiz_screen.dart`: Subject-filtered chapter-wise objective MCQs with LaTeX, instant explanation, and mastery % updates.
- `lib/screens/exam_screen.dart`: Timed mock exam paper generator across All (PCMB) or individual subjects + chapter-wise valuation scorecard.

## Database Schema
1. `chapters`: `id` (INT PK), `subject` (TEXT: 'Physics'|'Chemistry'|'Math'|'Biology'), `name` (TEXT), `valuation_marks` (INT), `est_hours` (REAL), `completed_hours` (REAL), `mastery_pct` (REAL), `content` (TEXT).
2. `questions`: `id` (INT PK), `chapter_id` (INT), `question_tex` (TEXT), `opt_a` (TEXT), `opt_b` (TEXT), `opt_c` (TEXT), `opt_d` (TEXT), `correct_idx` (INT 0-3), `explanation_tex` (TEXT), `marks` (INT).
3. `exam_attempts`: `id` (INT PK), `title` (TEXT), `date` (TEXT), `score` (REAL), `total_marks` (REAL), `chapter_breakdown_json` (TEXT).

import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'screens/chapters_screen.dart';
import 'screens/exam_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/study_plan_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(const Puc1PlannerApp());
}

class Puc1PlannerApp extends StatelessWidget {
  const Puc1PlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PUC1 Planner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          secondary: Colors.teal,
        ),
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  Widget _buildScreen() => switch (_currentIndex) {
        0 => const StudyPlanScreen(),
        1 => const ChaptersScreen(),
        2 => const QuizScreen(),
        _ => const ExamScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildScreen(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today),
            label: 'Study Plan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu_book),
            label: 'Chapters',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.quiz),
            label: 'Practice Q&A',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment),
            label: 'Exam Papers',
          ),
        ],
      ),
    );
  }
}

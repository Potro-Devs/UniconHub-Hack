import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'ui/access_screen.dart';
import 'ui/teacher_screens.dart';
import 'ui/admin_screens.dart';
import 'ui/student_screens.dart';
import 'features/scan_screen.dart';
import 'features/profile_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AxiApp(
      homeBuilder: (store) => switch (store.role) {
        'teacher' => TeacherScreen(
          store: store,
          onScan: () => appNavigator.currentState!.push(
            MaterialPageRoute(builder: (_) => ScanScreen(store: store)),
          ),
          onProfile: () => appNavigator.currentState!.push(
            MaterialPageRoute(builder: (_) => ProfileScreen(store: store)),
          ),
        ),
        'director' || 'supervisor' => AdminScreen(store: store),
        'student' => StudentScreen(store: store),
        _ => AccessScreen(store: store),
      },
    ),
  );
}

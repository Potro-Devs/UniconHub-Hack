import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'ui/student_screens.dart';

/// Separate entry point: no teacher/admin/scanner UI or Gemini key is imported.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AxiApp(
      studentOnly: true,
      homeBuilder: (store) => StudentScreen(store: store),
    ),
  );
}

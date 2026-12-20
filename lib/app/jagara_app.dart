import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'session_gate.dart';

class JagaraApp extends StatelessWidget {
  const JagaraApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JAGARA',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    themeMode: ThemeMode.light,
    home: const SessionGate(),
  );
}

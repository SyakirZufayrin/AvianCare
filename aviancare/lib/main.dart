import 'package:flutter/material.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'state/aviancare_state.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const AvianCareApp());
}

class AvianCareApp extends StatefulWidget {
  const AvianCareApp({super.key});

  @override
  State<AvianCareApp> createState() => _AvianCareAppState();
}

class _AvianCareAppState extends State<AvianCareApp> {
  final AvianCareState _state = AvianCareState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        return MaterialApp(
          title: 'AvianCare',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: _state.isAuthenticated
              ? MainShell(state: _state)
              : LoginScreen(state: _state),
        );
      },
    );
  }
}

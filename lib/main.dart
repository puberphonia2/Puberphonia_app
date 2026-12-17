import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'services/firebase_service.dart';
import 'screens/auth/auth_wrapper.dart';
import 'screens/connection_verification_screen.dart';

void main() async {
  debugPrint('[StartupDiagnostic] 1. main() invoked');
  // Ensure Flutter engine binding is initialized before Firebase
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[StartupDiagnostic] 2. WidgetsBinding initialized');

  // Initialize Firebase using platform-specific options
  final firebaseResult = await FirebaseService.initialize();
  debugPrint('[StartupDiagnostic] 3. Firebase initialized: isSuccess=${firebaseResult.isSuccess}, app=${firebaseResult.appName}');

  runApp(PuberphoniaApp(firebaseResult: firebaseResult));
  debugPrint('[StartupDiagnostic] 4. runApp executed');
}

class PuberphoniaApp extends StatelessWidget {
  final FirebaseInitResult firebaseResult;

  const PuberphoniaApp({
    super.key,
    required this.firebaseResult,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Puberphonia Voice Therapy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: firebaseResult.isSuccess
          ? const AuthWrapper()
          : ConnectionVerificationScreen(initialResult: firebaseResult),
    );
  }
}

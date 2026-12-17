import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase_options.dart';

/// Result container for Firebase Initialization status.
class FirebaseInitResult {
  final bool isSuccess;
  final String appName;
  final String projectId;
  final String? errorMessage;
  final bool authResolved;
  final bool firestoreResolved;

  const FirebaseInitResult({
    required this.isSuccess,
    required this.appName,
    required this.projectId,
    this.errorMessage,
    this.authResolved = false,
    this.firestoreResolved = false,
  });
}

/// Service managing Firebase Initialization and core connectivity.
class FirebaseService {
  FirebaseService._();

  static FirebaseInitResult? _lastResult;
  static FirebaseInitResult? get lastResult => _lastResult;

  /// Safely initializes Firebase and verifies service availability.
  static Future<FirebaseInitResult> initialize() async {
    try {
      late FirebaseApp app;

      // Avoid duplicate initialization if app is already initialized
      if (Firebase.apps.isNotEmpty) {
        app = Firebase.app();
      } else {
        app = await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      // Verify Firebase Auth & Cloud Firestore dependency resolution
      bool authResolved = false;
      bool firestoreResolved = false;

      try {
        final auth = FirebaseAuth.instance;
        authResolved = auth.app.name == app.name;
      } catch (e) {
        debugPrint('Firebase Auth check warning: $e');
      }

      try {
        final firestore = FirebaseFirestore.instance;
        firestoreResolved = firestore.app.name == app.name;
      } catch (e) {
        debugPrint('Firebase Firestore check warning: $e');
      }

      final result = FirebaseInitResult(
        isSuccess: true,
        appName: app.name,
        projectId: app.options.projectId,
        authResolved: authResolved,
        firestoreResolved: firestoreResolved,
      );

      _lastResult = result;
      return result;
    } catch (e, stackTrace) {
      debugPrint('Firebase Initialization Error: $e\n$stackTrace');
      final result = FirebaseInitResult(
        isSuccess: false,
        appName: 'Unknown',
        projectId: DefaultFirebaseOptions.currentPlatform.projectId,
        errorMessage: e.toString(),
      );
      _lastResult = result;
      return result;
    }
  }
}

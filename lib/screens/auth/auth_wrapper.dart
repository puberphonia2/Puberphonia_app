import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../models/user_model.dart';
import '../../core/constants/user_roles.dart';
import 'login_screen.dart';
import '../home/super_admin_home_screen.dart';
import '../home/hospital_admin_home_screen.dart';
import '../home/doctor_home_screen.dart';
import '../home/patient_home_screen.dart';

/// Central Auth & Profile routing manager.
/// Listens to Firebase Auth state, resolves user profile from Firestore,
/// enforces account active status, and routes by role.
class AuthWrapper extends StatefulWidget {
  final AuthService? authService;
  final FirestoreService? firestoreService;

  const AuthWrapper({
    super.key,
    this.authService,
    this.firestoreService,
  });

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  late final AuthService _authService;
  late final FirestoreService _firestoreService;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _firestoreService = widget.firestoreService ?? FirestoreService();
  }

  @override
  Widget build(BuildContext context) {
    debugPrint('[StartupDiagnostic] 5. AuthWrapper building StreamBuilder...');
    return StreamBuilder<User?>(
      stream: _authService.authStateChanges,
      builder: (context, authSnapshot) {
        debugPrint('[StartupDiagnostic] 6. AuthState snapshot: state=${authSnapshot.connectionState}, user=${authSnapshot.data?.uid}');
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return _buildLoadingScreen('Restoring session...');
        }

        final authUser = authSnapshot.data;

        // User is not authenticated -> show Login Screen
        if (authUser == null) {
          debugPrint('[StartupDiagnostic] 7a. Unauthenticated -> rendering LoginScreen');
          return LoginScreen(authService: _authService);
        }

        // User is authenticated -> Fetch Firestore profile using authUser.uid
        debugPrint('[StartupDiagnostic] 7b. Authenticated (UID: ${authUser.uid}) -> rendering ProfileResolver');
        return ProfileResolver(
          uid: authUser.uid,
          authService: _authService,
          firestoreService: _firestoreService,
        );
      },
    );
  }

  Widget _buildLoadingScreen(String message) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              message,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// Helper widget to resolve and validate Firestore UserModel by UID.
class ProfileResolver extends StatefulWidget {
  final String uid;
  final AuthService authService;
  final FirestoreService firestoreService;

  const ProfileResolver({
    super.key,
    required this.uid,
    required this.authService,
    required this.firestoreService,
  });

  @override
  State<ProfileResolver> createState() => _ProfileResolverState();
}

class _ProfileResolverState extends State<ProfileResolver> {
  late Future<UserModel?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ProfileResolver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _loadProfile();
    }
  }

  void _loadProfile() {
    debugPrint('[StartupDiagnostic] 8. ProfileResolver loading profile for UID: ${widget.uid}...');
    setState(() {
      _profileFuture = widget.firestoreService.getUser(widget.uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<UserModel?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        debugPrint('[StartupDiagnostic] 9. Profile FutureBuilder state: ${snapshot.connectionState}, hasData=${snapshot.hasData}, error=${snapshot.error}');
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.record_voice_over_rounded, size: 56, color: theme.colorScheme.primary),
                      const SizedBox(height: 24),
                      const CircularProgressIndicator(),
                      const SizedBox(height: 20),
                      Text(
                        'Retrieving user profile & permissions...',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'User UID: ${widget.uid}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 32),
                      OutlinedButton.icon(
                        onPressed: () => widget.authService.signOut(),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Cancel & Sign Out'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        // Firestore error handling
        if (snapshot.hasError) {
          return _buildErrorScreen(
            context: context,
            title: 'Profile Fetch Error',
            message: 'Unable to retrieve your user profile from Cloud Firestore.\nError: ${snapshot.error}',
            showRetry: true,
          );
        }

        final userModel = snapshot.data;

        // User profile document does not exist in Firestore (users/{uid})
        if (userModel == null) {
          return _buildErrorScreen(
            context: context,
            title: 'Account Not Configured',
            message: 'Your login credentials were authenticated (UID: ${widget.uid}), but your user profile document does not exist in Firestore (`users/${widget.uid}`).\n\nPlease contact your hospital administrator.',
            showRetry: true,
          );
        }

        // Account is deactivated / inactive
        if (!userModel.isActive) {
          return _buildErrorScreen(
            context: context,
            title: 'Account Deactivated',
            message: 'Your account has been deactivated. Please contact your hospital or system administrator.',
            showRetry: false,
          );
        }

        // Route based on validated role
        switch (userModel.role) {
          case UserRole.superAdmin:
            return SuperAdminHomeScreen(
              user: userModel,
              authService: widget.authService,
              firestoreService: widget.firestoreService,
            );
          case UserRole.hospitalAdmin:
            return HospitalAdminHomeScreen(
              user: userModel,
              authService: widget.authService,
              firestoreService: widget.firestoreService,
            );
          case UserRole.doctor:
            return DoctorHomeScreen(
              user: userModel,
              authService: widget.authService,
              firestoreService: widget.firestoreService,
            );
          case UserRole.patient:
            return PatientHomeScreen(
              user: userModel,
              authService: widget.authService,
              firestoreService: widget.firestoreService,
            );
        }
      },
    );
  }

  Widget _buildErrorScreen({
    required BuildContext context,
    required String title,
    required String message,
    required bool showRetry,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Error'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                color: colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.no_accounts_rounded,
                        size: 56,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onErrorContainer,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        message,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          if (showRetry) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _loadProfile,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Retry'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colorScheme.onErrorContainer,
                                  side: BorderSide(color: colorScheme.onErrorContainer),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => widget.authService.signOut(),
                              icon: const Icon(Icons.logout_rounded),
                              label: const Text('Sign Out'),
                              style: FilledButton.styleFrom(
                                backgroundColor: colorScheme.error,
                                foregroundColor: colorScheme.onError,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

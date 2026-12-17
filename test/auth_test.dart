import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:puberphonia_voice_app/core/constants/user_roles.dart';
import 'package:puberphonia_voice_app/core/theme/app_theme.dart';
import 'package:puberphonia_voice_app/models/user_model.dart';
import 'package:puberphonia_voice_app/models/hospital_model.dart';
import 'package:puberphonia_voice_app/models/exercise_model.dart';
import 'package:puberphonia_voice_app/models/exercise_completion_model.dart';
import 'package:puberphonia_voice_app/screens/auth/auth_wrapper.dart';
import 'package:puberphonia_voice_app/screens/auth/login_screen.dart';
import 'package:puberphonia_voice_app/screens/home/super_admin_home_screen.dart';
import 'package:puberphonia_voice_app/screens/home/hospital_admin_home_screen.dart';
import 'package:puberphonia_voice_app/screens/home/doctor_home_screen.dart';
import 'package:puberphonia_voice_app/screens/home/patient_home_screen.dart';
import 'package:puberphonia_voice_app/services/auth_service.dart';
import 'package:puberphonia_voice_app/services/firestore_service.dart';

// Stub User implementation
class MockUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String email;

  MockUser({required this.uid, required this.email});
}

// Fake AuthService
class FakeAuthService implements AuthService {
  final _controller = StreamController<User?>.broadcast();
  User? _currentUser;

  bool shouldFailSignIn = false;
  FirebaseAuthException? signInException;
  bool passwordResetSent = false;
  bool signedOut = false;

  void emitUser(User? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  Stream<User?> get authStateChanges => _controller.stream;

  @override
  User? get currentUser => _currentUser;

  @override
  String? get currentUid => _currentUser?.uid;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    if (shouldFailSignIn) {
      throw signInException ??
          FirebaseAuthException(code: 'invalid-credential', message: 'Invalid email or password.');
    }
    final user = MockUser(uid: 'user_123', email: email);
    emitUser(user);
    return FakeUserCredential(user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    if (shouldFailSignIn) {
      throw FirebaseAuthException(code: 'user-not-found', message: 'User not found.');
    }
    passwordResetSent = true;
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    _currentUser = null;
    _controller.add(null);
  }
}

class FakeUserCredential extends Fake implements UserCredential {
  final User _user;
  FakeUserCredential(this._user);

  @override
  User? get user => _user;
}

// Fake FirestoreService
class FakeFirestoreService extends Fake implements FirestoreService {
  final Map<String, UserModel> mockDatabase = {};
  final Map<String, HospitalModel> mockHospitals = {};
  bool shouldThrowError = false;

  @override
  Future<UserModel?> getUser(String uid) async {
    if (shouldThrowError) {
      throw Exception('Firestore network connection error');
    }
    return mockDatabase[uid];
  }

  @override
  Stream<UserModel?> streamUser(String uid) {
    return Stream.value(mockDatabase[uid]);
  }

  @override
  Future<void> createUser(UserModel user) async {
    mockDatabase[user.uid] = user;
  }

  @override
  Future<void> updateUserRole(String uid, UserRole role) async {
    if (mockDatabase.containsKey(uid)) {
      mockDatabase[uid] = mockDatabase[uid]!.copyWith(role: role);
    }
  }

  @override
  Future<void> setUserStatus(String uid, String status, {String? hospitalId, UserRole? role}) async {
    if (mockDatabase.containsKey(uid)) {
      mockDatabase[uid] = mockDatabase[uid]!.copyWith(status: status);
    }
  }

  @override
  Future<HospitalModel?> getHospital(String hospitalId) async {
    return mockHospitals[hospitalId];
  }

  @override
  Stream<HospitalModel?> streamHospital(String hospitalId) {
    return Stream.value(mockHospitals[hospitalId]);
  }

  @override
  Stream<List<HospitalModel>> streamHospitals() {
    return Stream.value(mockHospitals.values.toList());
  }

  @override
  Future<bool> isHospitalCodeUnique(String hospitalCode, {String? excludeHospitalId}) async {
    final code = hospitalCode.trim().toUpperCase();
    for (var h in mockHospitals.values) {
      if (h.hospitalCode.toUpperCase() == code && h.id != excludeHospitalId) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<void> createHospital(HospitalModel hospital, {required String superAdminUid}) async {
    final id = hospital.id.isNotEmpty ? hospital.id : 'hosp_${mockHospitals.length + 1}';
    mockHospitals[id] = hospital.copyWith(id: id, createdBy: superAdminUid);
  }

  @override
  Future<Map<String, String>> createHospitalWithAdmin({
    required String name,
    required String hospitalCode,
    String? contactEmail,
    String? contactPhone,
    String? address,
    String? city,
    String? state,
    String? country,
    required String status,
    required String adminFullName,
    required String adminEmail,
    required String adminPassword,
    required String superAdminUid,
  }) async {
    final isCodeUnique = await isHospitalCodeUnique(hospitalCode);
    if (!isCodeUnique) {
      throw Exception('Hospital code "$hospitalCode" is already in use by another facility.');
    }

    final hospitalId = 'hosp_${mockHospitals.length + 1}';
    final adminUid = 'admin_${mockDatabase.length + 1}';

    final hospital = HospitalModel(
      id: hospitalId,
      name: name,
      hospitalCode: hospitalCode,
      contactEmail: contactEmail ?? adminEmail,
      contactPhone: contactPhone,
      address: address,
      city: city,
      state: state,
      country: country,
      status: status,
      adminUid: adminUid,
      adminUids: [adminUid],
      createdBy: superAdminUid,
    );

    final adminUser = UserModel(
      uid: adminUid,
      email: adminEmail,
      displayName: adminFullName,
      phoneNumber: contactPhone,
      role: UserRole.hospitalAdmin,
      hospitalId: hospitalId,
      status: 'active',
      createdBy: superAdminUid,
    );

    mockHospitals[hospitalId] = hospital;
    mockDatabase[adminUid] = adminUser;

    return {'hospitalId': hospitalId, 'adminUid': adminUid};
  }

  @override
  Future<void> updateHospital(HospitalModel hospital) async {
    mockHospitals[hospital.id] = hospital;
  }

  @override
  Future<void> setHospitalStatus(String hospitalId, String status) async {
    if (mockHospitals.containsKey(hospitalId)) {
      mockHospitals[hospitalId] = mockHospitals[hospitalId]!.copyWith(status: status);
    }
  }

  @override
  Stream<SystemStats> streamSystemStats() {
    final totalHospitals = mockHospitals.length;
    final activeHospitals = mockHospitals.values.where((h) => h.isActive).length;
    int admins = mockDatabase.values.where((u) => u.role == UserRole.hospitalAdmin).length;
    int doctors = mockDatabase.values.where((u) => u.role == UserRole.doctor).length;
    int patients = mockDatabase.values.where((u) => u.role == UserRole.patient).length;

    return Stream.value(SystemStats(
      totalHospitals: totalHospitals,
      activeHospitals: activeHospitals,
      totalHospitalAdmins: admins,
      totalDoctors: doctors,
      totalPatients: patients,
    ));
  }

  @override
  Future<Map<String, int>> getHospitalUserCounts(String hospitalId) async {
    int admins = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.hospitalAdmin).length;
    int doctors = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.doctor).length;
    int patients = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.patient).length;
    return {'admins': admins, 'doctors': doctors, 'patients': patients};
  }

  @override
  Stream<List<UserModel>> streamHospitalAdmins({String? hospitalId}) {
    var admins = mockDatabase.values.where((u) => u.role == UserRole.hospitalAdmin);
    if (hospitalId != null && hospitalId.isNotEmpty && hospitalId != 'ALL') {
      admins = admins.where((u) => u.hospitalId == hospitalId);
    }
    return Stream.value(admins.toList());
  }

  @override
  Stream<List<UserModel>> streamDoctorsForHospital(String hospitalId) {
    return Stream.value(mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.doctor).toList());
  }

  @override
  Stream<List<UserModel>> streamPatientsForDoctor(String doctorId, {String? hospitalId}) {
    return Stream.value(mockDatabase.values.where((u) => u.assignedDoctorId == doctorId && u.role == UserRole.patient).toList());
  }

  @override
  Future<String> provisionHospitalAdminAccount({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
    required String hospitalId,
    required String superAdminUid,
  }) async {
    final newUid = 'admin_${mockDatabase.length + 1}';
    final user = UserModel(
      uid: newUid,
      email: email,
      displayName: displayName,
      phoneNumber: phoneNumber,
      role: UserRole.hospitalAdmin,
      hospitalId: hospitalId,
      status: 'active',
      createdBy: superAdminUid,
    );
    mockDatabase[newUid] = user;
    return newUid;
  }

  @override
  Stream<List<UserModel>> streamPatientsForHospital(String hospitalId) {
    return Stream.value(mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.patient).toList());
  }

  @override
  Stream<List<ExerciseCompletionModel>> streamAllCompletionsForPatient({
    required String hospitalId,
    required String patientId,
  }) {
    return Stream.value([]);
  }

  @override
  Stream<List<ExerciseCompletionModel>> streamCompletionsForExercise({
    required String hospitalId,
    required String patientId,
    required String exerciseId,
  }) {
    return Stream.value([]);
  }

  @override
  Future<String> provisionDoctorAccount({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
    String? specialization,
    String? qualification,
    String? experience,
    String? gender,
    String? address,
    required String hospitalId,
    required String hospitalAdminUid,
  }) async {
    final newUid = 'doc_${mockDatabase.length + 1}';
    final user = UserModel(
      uid: newUid,
      email: email,
      displayName: fullName,
      phoneNumber: phoneNumber,
      role: UserRole.doctor,
      hospitalId: hospitalId,
      specialization: specialization,
      qualification: qualification,
      experience: experience,
      gender: gender,
      address: address,
      status: 'active',
      createdBy: hospitalAdminUid,
    );
    mockDatabase[newUid] = user;
    return newUid;
  }

  @override
  Future<String> provisionPatientAccount({
    required String email,
    required String password,
    required String fullName,
    String? phoneNumber,
    String? gender,
    String? address,
    String? assignedDoctorId,
    required String hospitalId,
    required String createdByUid,
  }) async {
    final newUid = 'patient_${mockDatabase.length + 1}';
    final user = UserModel(
      uid: newUid,
      email: email,
      displayName: fullName,
      phoneNumber: phoneNumber,
      role: UserRole.patient,
      hospitalId: hospitalId,
      assignedDoctorId: assignedDoctorId,
      gender: gender,
      address: address,
      status: 'active',
      createdBy: createdByUid,
    );
    mockDatabase[newUid] = user;
    return newUid;
  }

  @override
  Future<void> updateDoctorProfile(UserModel doctor) async {
    mockDatabase[doctor.uid] = doctor;
  }

  @override
  Future<void> updatePatientProfile(UserModel patient) async {
    mockDatabase[patient.uid] = patient;
  }

  @override
  Future<void> assignDoctorToPatient({
    required String hospitalId,
    required String patientUid,
    required String? newDoctorUid,
    String? oldDoctorUid,
    required String assignedByUid,
    String? patientName,
  }) async {
    if (mockDatabase.containsKey(patientUid)) {
      mockDatabase[patientUid] = mockDatabase[patientUid]!.copyWith(assignedDoctorId: newDoctorUid);
    }
  }

  @override
  Stream<List<ExerciseModel>> streamExercisesForPatient({required String hospitalId, required String patientId}) {
    return Stream.value([]);
  }

  @override
  Future<void> addExerciseToPatient({required String hospitalId, required String patientId, required ExerciseModel exercise}) async {}

  @override
  Future<void> updateExercise({required String hospitalId, required String patientId, required ExerciseModel exercise}) async {}

  @override
  Future<void> deleteExercise({required String hospitalId, required String patientId, required String exerciseId}) async {}

  @override
  Future<void> reconcileHospitalData(String hospitalId) async {}

  @override
  Stream<Map<String, int>> streamHospitalDashboardStats(String hospitalId) {
    int totalDoctors = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.doctor).length;
    int activeDoctors = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.doctor && u.isActive).length;
    int totalPatients = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.patient).length;
    int activePatients = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.patient && u.isActive).length;
    int unassignedPatients = mockDatabase.values.where((u) => u.hospitalId == hospitalId && u.role == UserRole.patient && (u.assignedDoctorId == null || u.assignedDoctorId!.isEmpty)).length;

    return Stream.value({
      'totalDoctors': totalDoctors,
      'activeDoctors': activeDoctors,
      'totalPatients': totalPatients,
      'activePatients': activePatients,
      'unassignedPatients': unassignedPatients,
    });
  }
}

void main() {
  group('LoginScreen Widget Tests', () {
    late FakeAuthService fakeAuth;

    setUp(() {
      fakeAuth = FakeAuthService();
    });

    Widget buildTestableWidget(Widget child) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        home: child,
      );
    }

    testWidgets('Renders all required login UI components', (WidgetTester tester) async {
      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      expect(find.text('Puberphonia Voice Therapy'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Forgot Password?'), findsOneWidget);
    });

    testWidgets('Validates empty email and password inputs', (WidgetTester tester) async {
      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      await tester.tap(find.text('Sign In'));
      await tester.pump();

      expect(find.text('Please enter your email address.'), findsOneWidget);
      expect(find.text('Please enter your password.'), findsOneWidget);
    });

    testWidgets('Validates invalid email format', (WidgetTester tester) async {
      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      await tester.enterText(find.widgetWithText(TextFormField, 'Email Address'), 'invalidemail');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'password123');
      await tester.tap(find.text('Sign In'));
      await tester.pump();

      expect(find.text('Please enter a valid email address.'), findsOneWidget);
    });

    testWidgets('Toggles password visibility', (WidgetTester tester) async {
      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      final visibilityToggle = find.byIcon(Icons.visibility_outlined);
      expect(visibilityToggle, findsOneWidget);

      await tester.tap(visibilityToggle);
      await tester.pump();

      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });

    testWidgets('Displays mapped error message on authentication failure', (WidgetTester tester) async {
      fakeAuth.shouldFailSignIn = true;
      fakeAuth.signInException = FirebaseAuthException(
        code: 'user-not-found',
        message: 'No user account found.',
      );

      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      await tester.enterText(find.widgetWithText(TextFormField, 'Email Address'), 'unknown@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'password123');
      await tester.tap(find.text('Sign In'));
      await tester.pump();

      expect(find.text('No user account found with this email address.'), findsOneWidget);
    });

    testWidgets('Opens Forgot Password dialog and submits email', (WidgetTester tester) async {
      await tester.pumpWidget(buildTestableWidget(LoginScreen(authService: fakeAuth)));

      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Password'), findsOneWidget);
      expect(find.text('Send Reset Link'), findsOneWidget);

      final emailFields = find.widgetWithText(TextFormField, 'Email Address');
      await tester.enterText(emailFields.last, 'doctor@example.com');

      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();

      expect(fakeAuth.passwordResetSent, isTrue);
      expect(find.text('Password reset email sent! Check your inbox.'), findsOneWidget);
    });
  });

  group('AuthWrapper & Role-Based Routing Tests', () {
    late FakeAuthService fakeAuth;
    late FakeFirestoreService fakeFirestore;

    setUp(() {
      fakeAuth = FakeAuthService();
      fakeFirestore = FakeFirestoreService();
    });

    Widget buildApp() {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        home: AuthWrapper(
          authService: fakeAuth,
          firestoreService: fakeFirestore,
        ),
      );
    }

    testWidgets('Displays LoginScreen when user is unauthenticated', (WidgetTester tester) async {
      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(null);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Routes to SuperAdminHomeScreen for superAdmin role', (WidgetTester tester) async {
      const uid = 'admin_001';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'admin@system.com',
        displayName: 'Super Admin User',
        role: UserRole.superAdmin,
        status: 'active',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'admin@system.com'));
      await tester.pumpAndSettle();

      expect(find.byType(SuperAdminHomeScreen), findsOneWidget);
      expect(find.text('Puberphonia Voice Therapy'), findsWidgets);
      expect(find.textContaining('Super Admin'), findsWidgets);
    });

    testWidgets('Routes to HospitalAdminHomeScreen for hospitalAdmin role', (WidgetTester tester) async {
      const uid = 'hosp_001';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'admin@hospital.com',
        displayName: 'Hospital Admin User',
        role: UserRole.hospitalAdmin,
        hospitalId: 'hosp_123',
        status: 'active',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'admin@hospital.com'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(HospitalAdminHomeScreen), findsOneWidget);
      expect(find.text('Hospital Admin Dashboard'), findsOneWidget);
    });

    testWidgets('Routes to DoctorHomeScreen for doctor role', (WidgetTester tester) async {
      const uid = 'doc_001';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'doctor@voice.com',
        displayName: 'Dr. Smith',
        role: UserRole.doctor,
        hospitalId: 'hosp_123',
        status: 'active',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'doctor@voice.com'));
      await tester.pumpAndSettle();

      expect(find.byType(DoctorHomeScreen), findsOneWidget);
      expect(find.text('Doctor Portal'), findsNWidgets(2));
      expect(find.text('Dr. Smith'), findsOneWidget);
    });

    testWidgets('Routes to PatientHomeScreen for patient role', (WidgetTester tester) async {
      const uid = 'patient_001';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'patient@example.com',
        displayName: 'John Patient',
        role: UserRole.patient,
        assignedDoctorId: 'doc_001',
        status: 'active',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'patient@example.com'));
      await tester.pumpAndSettle();

      expect(find.byType(PatientHomeScreen), findsOneWidget);
      expect(find.text('Patient Therapy Dashboard'), findsOneWidget);
      expect(find.text('John Patient'), findsOneWidget);
    });

    testWidgets('Displays Account Not Configured screen when Firestore profile is missing', (WidgetTester tester) async {
      const uid = 'missing_profile_user';

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'missing@example.com'));
      await tester.pumpAndSettle();

      expect(find.text('Account Not Configured'), findsOneWidget);
      expect(find.textContaining('user profile document does not exist in Firestore'), findsOneWidget);
    });

    testWidgets('Displays Account Deactivated screen when user status is inactive', (WidgetTester tester) async {
      const uid = 'inactive_user';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'inactive@example.com',
        displayName: 'Inactive User',
        role: UserRole.patient,
        status: 'inactive',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'inactive@example.com'));
      await tester.pumpAndSettle();

      expect(find.text('Account Deactivated'), findsOneWidget);
    });

    testWidgets('Triggers sign out when Logout button is confirmed', (WidgetTester tester) async {
      const uid = 'doc_001';
      fakeFirestore.mockDatabase[uid] = UserModel(
        uid: uid,
        email: 'doctor@voice.com',
        displayName: 'Dr. Smith',
        role: UserRole.doctor,
        status: 'active',
      );

      await tester.pumpWidget(buildApp());
      fakeAuth.emitUser(MockUser(uid: uid, email: 'doctor@voice.com'));
      await tester.pumpAndSettle();

      expect(find.byType(DoctorHomeScreen), findsOneWidget);

      await tester.tap(find.byTooltip('Logout'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Logout'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Logout'));
      await tester.pumpAndSettle();

      expect(fakeAuth.signedOut, isTrue);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('Super Admin Dashboard & Hospital/Admin Creation Tests', () {
    late FakeAuthService fakeAuth;
    late FakeFirestoreService fakeFirestore;

    setUp(() {
      fakeAuth = FakeAuthService();
      fakeFirestore = FakeFirestoreService();
    });

    testWidgets('Super Admin Dashboard renders stats and hospital list', (WidgetTester tester) async {
      const uid = 'admin_001';
      final adminUser = UserModel(
        uid: uid,
        email: 'admin@system.com',
        displayName: 'Super Admin User',
        role: UserRole.superAdmin,
        status: 'active',
      );

      fakeFirestore.mockDatabase[uid] = adminUser;
      fakeFirestore.mockHospitals['hosp_1'] = const HospitalModel(
        id: 'hosp_1',
        name: 'Metro Voice Center',
        hospitalCode: 'MVC01',
        city: 'Metropolis',
        status: 'active',
      );

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: SuperAdminHomeScreen(
          user: adminUser,
          authService: fakeAuth,
          firestoreService: fakeFirestore,
        ),
      ));

      await tester.pumpAndSettle();

      expect(find.text('Super Admin Dashboard'), findsOneWidget);
      expect(find.text('System-Wide Live Statistics'), findsOneWidget);
      expect(find.text('Metro Voice Center'), findsOneWidget);
      expect(find.text('CODE: MVC01'), findsOneWidget);
      expect(find.text('Add Hospital'), findsOneWidget);
    });

    testWidgets('Atomically creates Hospital AND Hospital Admin in single submission', (WidgetTester tester) async {
      const uid = 'admin_001';
      final adminUser = UserModel(
        uid: uid,
        email: 'admin@system.com',
        displayName: 'Super Admin User',
        role: UserRole.superAdmin,
        status: 'active',
      );

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: SuperAdminHomeScreen(
          user: adminUser,
          authService: fakeAuth,
          firestoreService: fakeFirestore,
        ),
      ));

      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Hospital'));
      await tester.pumpAndSettle();

      expect(find.text('Register Hospital & Provision Admin'), findsOneWidget);
      expect(find.text('2. Hospital Admin Credentials'), findsOneWidget);

      // Fill Hospital Details
      await tester.enterText(find.widgetWithText(TextFormField, 'Hospital Name *'), 'St. Jude Voice Clinic');
      await tester.enterText(find.widgetWithText(TextFormField, 'Hospital Code *'), 'STJ01');
      await tester.enterText(find.widgetWithText(TextFormField, 'Hospital Email'), 'info@stjude.org');

      // Fill Admin Credentials
      await tester.enterText(find.widgetWithText(TextFormField, 'Admin Full Name *'), 'Dr. Robert Lawson');
      await tester.enterText(find.widgetWithText(TextFormField, 'Admin Email *'), 'robert.lawson@stjude.org');
      await tester.enterText(find.widgetWithText(TextFormField, 'Temporary Password *'), 'SecurePass123!');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm Password *'), 'SecurePass123!');

      await tester.tap(find.text('Create Hospital & Admin'));
      await tester.pumpAndSettle();

      // Verify Hospital was created in mock database
      expect(fakeFirestore.mockHospitals.length, equals(1));
      final createdHospital = fakeFirestore.mockHospitals.values.first;
      expect(createdHospital.name, equals('St. Jude Voice Clinic'));
      expect(createdHospital.hospitalCode, equals('STJ01'));

      // Verify Hospital Admin profile document was created in mock database
      final createdAdmin = fakeFirestore.mockDatabase.values.firstWhere((u) => u.email == 'robert.lawson@stjude.org');
      expect(createdAdmin.displayName, equals('Dr. Robert Lawson'));
      expect(createdAdmin.role, equals(UserRole.hospitalAdmin));
      expect(createdAdmin.hospitalId, equals(createdHospital.id));
      expect(createdHospital.adminUid, equals(createdAdmin.uid));
    });

    testWidgets('Validates password confirmation mismatch', (WidgetTester tester) async {
      const uid = 'admin_001';
      final adminUser = UserModel(
        uid: uid,
        email: 'admin@system.com',
        displayName: 'Super Admin User',
        role: UserRole.superAdmin,
        status: 'active',
      );

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: SuperAdminHomeScreen(
          user: adminUser,
          authService: fakeAuth,
          firestoreService: fakeFirestore,
        ),
      ));

      await tester.pumpAndSettle();

      await tester.tap(find.text('Add Hospital'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Hospital Name *'), 'Apollo Clinic');
      await tester.enterText(find.widgetWithText(TextFormField, 'Hospital Code *'), 'APO01');
      await tester.enterText(find.widgetWithText(TextFormField, 'Admin Full Name *'), 'Dr. Adams');
      await tester.enterText(find.widgetWithText(TextFormField, 'Admin Email *'), 'adams@apollo.org');
      await tester.enterText(find.widgetWithText(TextFormField, 'Temporary Password *'), 'Pass1234');
      await tester.enterText(find.widgetWithText(TextFormField, 'Confirm Password *'), 'Pass5678');

      await tester.tap(find.text('Create Hospital & Admin'));
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match.'), findsOneWidget);
    });
  });
}

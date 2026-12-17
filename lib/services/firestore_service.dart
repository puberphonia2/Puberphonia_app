import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/constants/firestore_collections.dart';
import '../core/constants/user_roles.dart';
import '../models/user_model.dart';
import '../models/hospital_model.dart';
import '../models/exercise_model.dart';
import '../models/exercise_completion_model.dart';
import 'audio_service.dart';

/// Permanent Firebase Storage upload result.
class AudioUploadResult {
  final String downloadUrl;
  final String storagePath;

  const AudioUploadResult({required this.downloadUrl, required this.storagePath});
}

/// Container for system-wide live dashboard statistics.
class SystemStats {
  final int totalHospitals;
  final int activeHospitals;
  final int totalHospitalAdmins;
  final int totalDoctors;
  final int totalPatients;

  const SystemStats({
    required this.totalHospitals,
    required this.activeHospitals,
    required this.totalHospitalAdmins,
    required this.totalDoctors,
    required this.totalPatients,
  });
}

/// Centralized Firestore and Firebase Storage Data Service.
class FirestoreService {
  final FirebaseFirestore _firestore;

  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  // =========================================================================
  // 1. SYSTEM-WIDE ADMIN & STATS OPERATIONS
  // =========================================================================

  Stream<SystemStats> streamSystemStats() {
    return _firestore.collection(FirestoreCollections.users).snapshots().asyncMap((userSnapshot) async {
      final hospitalSnapshot = await _firestore.collection(FirestoreCollections.hospitals).get();

      int totalHospitals = hospitalSnapshot.docs.length;
      int activeHospitals = hospitalSnapshot.docs.where((doc) {
        final data = doc.data();
        return data['status'] == 'active';
      }).length;

      int totalHospitalAdmins = 0;
      int totalDoctors = 0;
      int totalPatients = 0;

      for (var doc in userSnapshot.docs) {
        final data = doc.data();
        final roleStr = data['role'] as String? ?? '';
        if (roleStr == UserRole.hospitalAdmin.name || roleStr == 'admin' || roleStr == 'hospitalAdmin') {
          totalHospitalAdmins++;
        } else if (roleStr == UserRole.doctor.name || roleStr == 'doctor') {
          totalDoctors++;
        } else if (roleStr == UserRole.patient.name || roleStr == 'patient') {
          totalPatients++;
        }
      }

      return SystemStats(
        totalHospitals: totalHospitals,
        activeHospitals: activeHospitals,
        totalHospitalAdmins: totalHospitalAdmins,
        totalDoctors: totalDoctors,
        totalPatients: totalPatients,
      );
    });
  }

  // =========================================================================
  // 2. USER PROFILE OPERATIONS
  // =========================================================================

  Future<UserModel?> getUser(String uid) async {
    try {
      if (uid.isEmpty) return null;
      final doc = await _firestore.collection(FirestoreCollections.users).doc(uid).get();
      if (!doc.exists) return null;
      return UserModel.fromDocumentSnapshot(doc);
    } catch (e) {
      debugPrint('FirestoreService getUser error: $e');
      return null;
    }
  }

  Stream<UserModel?> streamUser(String uid) {
    if (uid.isEmpty) return Stream.value(null);
    return _firestore
        .collection(FirestoreCollections.users)
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? UserModel.fromDocumentSnapshot(doc) : null);
  }

  Future<void> createUser(UserModel user) async {
    await createUserProfile(user);
  }

  Future<void> createUserProfile(UserModel user) async {
    try {
      await _firestore
          .collection(FirestoreCollections.users)
          .doc(user.uid)
          .set(user.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('FirestoreService createUserProfile error: $e');
      rethrow;
    }
  }

  Future<void> updateUserProfile({
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    try {
      data['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore.collection(FirestoreCollections.users).doc(uid).update(data);
    } catch (e) {
      debugPrint('FirestoreService updateUserProfile error: $e');
      rethrow;
    }
  }

  Future<void> updateUserRole(String uid, UserRole role) async {
    final roleStr = role == UserRole.hospitalAdmin ? 'admin' : role.name;
    await updateUserProfile(uid: uid, data: {'role': roleStr});
  }

  Future<void> setUserStatus(String uid, String status, {String? hospitalId, UserRole? role}) async {
    final updateData = <String, dynamic>{'status': status};
    if (hospitalId != null && hospitalId.isNotEmpty) {
      updateData['hospitalId'] = hospitalId;
    }
    if (role != null) {
      updateData['role'] = role == UserRole.hospitalAdmin ? 'admin' : role.name;
    }
    await updateUserProfile(uid: uid, data: updateData);
  }

  Future<void> toggleUserStatus(String uid, bool isCurrentlyActive) async {
    final newStatus = isCurrentlyActive ? 'inactive' : 'active';
    await updateUserProfile(uid: uid, data: {'status': newStatus});
  }

  // =========================================================================
  // 3. HOSPITAL OPERATIONS
  // =========================================================================

  Stream<List<HospitalModel>> streamHospitals() {
    return streamAllHospitals();
  }

  Stream<List<HospitalModel>> streamAllHospitals() {
    return _firestore.collection(FirestoreCollections.hospitals).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => HospitalModel.fromDocumentSnapshot(doc)).toList();
    });
  }

  Stream<HospitalModel?> streamHospital(String hospitalId) {
    if (hospitalId.isEmpty) return Stream.value(null);
    return _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(hospitalId)
        .snapshots()
        .map((doc) => doc.exists ? HospitalModel.fromDocumentSnapshot(doc) : null);
  }

  Future<HospitalModel?> getHospital(String hospitalId) async {
    try {
      if (hospitalId.isEmpty) return null;
      final doc = await _firestore.collection(FirestoreCollections.hospitals).doc(hospitalId).get();
      if (!doc.exists) return null;
      return HospitalModel.fromDocumentSnapshot(doc);
    } catch (e) {
      debugPrint('FirestoreService getHospital error: $e');
      return null;
    }
  }

  Future<bool> isHospitalCodeUnique(String hospitalCode, {String? excludeHospitalId}) async {
    final code = hospitalCode.trim().toUpperCase();
    final snapshot = await _firestore.collection(FirestoreCollections.hospitals).get();
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final existingCode = (data['hospitalCode'] as String? ?? '').trim().toUpperCase();
      if (existingCode == code && doc.id != excludeHospitalId) {
        return false;
      }
    }
    return true;
  }

  Future<void> createHospital(HospitalModel hospital, {required String superAdminUid}) async {
    try {
      final data = hospital.toMap();
      data['createdBy'] = superAdminUid;
      await _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(hospital.id)
          .set(data, SetOptions(merge: true));
    } catch (e) {
      debugPrint('FirestoreService createHospital error: $e');
      rethrow;
    }
  }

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

    final hospitalRef = _firestore.collection(FirestoreCollections.hospitals).doc();
    final hospitalId = hospitalRef.id;

    final secondaryApp = await Firebase.initializeApp(
      name: 'ProvisionHospitalAdmin_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: adminEmail,
        password: adminPassword,
      );

      final adminUid = cred.user!.uid;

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

      await hospitalRef.set(hospital.toMap());
      await _firestore.collection(FirestoreCollections.users).doc(adminUid).set(adminUser.toMap());

      await secondaryAuth.signOut();
      await secondaryApp.delete();

      return {'hospitalId': hospitalId, 'adminUid': adminUid};
    } catch (e) {
      await secondaryApp.delete();
      rethrow;
    }
  }

  Future<void> updateHospital(HospitalModel hospital) async {
    try {
      final data = hospital.toMap();
      data['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(hospital.id)
          .update(data);
    } catch (e) {
      debugPrint('FirestoreService updateHospital error: $e');
      rethrow;
    }
  }

  Future<void> setHospitalStatus(String hospitalId, String status) async {
    await toggleHospitalStatus(hospitalId, status == 'inactive');
  }

  Future<void> toggleHospitalStatus(String hospitalId, bool isCurrentlyActive) async {
    final newStatus = isCurrentlyActive ? 'inactive' : 'active';
    await _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(hospitalId)
        .update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, int>> getHospitalUserCounts(String hospitalId) async {
    final snapshot = await _firestore
        .collection(FirestoreCollections.users)
        .where('hospitalId', isEqualTo: hospitalId)
        .get();

    int admins = 0;
    int doctors = 0;
    int patients = 0;

    for (var doc in snapshot.docs) {
      final data = doc.data();
      final roleStr = data['role'] as String? ?? '';
      if (roleStr == UserRole.hospitalAdmin.name || roleStr == 'admin' || roleStr == 'hospitalAdmin') {
        admins++;
      } else if (roleStr == UserRole.doctor.name || roleStr == 'doctor') {
        doctors++;
      } else if (roleStr == UserRole.patient.name || roleStr == 'patient') {
        patients++;
      }
    }

    return {'admins': admins, 'doctors': doctors, 'patients': patients};
  }

  Stream<List<UserModel>> streamHospitalAdmins({String? hospitalId}) {
    Query query = _firestore.collection(FirestoreCollections.users);
    if (hospitalId != null && hospitalId.isNotEmpty && hospitalId != 'ALL') {
      query = query.where('hospitalId', isEqualTo: hospitalId);
    }
    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => UserModel.fromDocumentSnapshot(doc))
          .where((u) => u.role == UserRole.hospitalAdmin)
          .toList();
    });
  }

  // =========================================================================
  // 4. HOSPITAL ADMIN: DOCTOR & PATIENT MANAGEMENT
  // =========================================================================

  Stream<List<UserModel>> streamDoctorsForHospital(String hospitalId) {
    return streamDoctorsByHospital(hospitalId);
  }

  Stream<List<UserModel>> streamDoctorsByHospital(String hospitalId) {
    if (hospitalId.isEmpty) return Stream.value([]);
    return _firestore
        .collection(FirestoreCollections.users)
        .where('hospitalId', isEqualTo: hospitalId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserModel.fromDocumentSnapshot(doc))
          .where((u) => u.role == UserRole.doctor)
          .toList();
    });
  }

  Stream<List<UserModel>> streamPatientsForHospital(String hospitalId) {
    return streamPatientsByHospital(hospitalId);
  }

  Stream<List<UserModel>> streamPatientsByHospital(String hospitalId) {
    if (hospitalId.isEmpty) return Stream.value([]);
    return _firestore
        .collection(FirestoreCollections.users)
        .where('hospitalId', isEqualTo: hospitalId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserModel.fromDocumentSnapshot(doc))
          .where((u) => u.role == UserRole.patient)
          .toList();
    });
  }

  Stream<List<UserModel>> streamPatientsForDoctor(String doctorId, {String? hospitalId}) {
    if (doctorId.isEmpty) return Stream.value([]);
    return _firestore
        .collection(FirestoreCollections.users)
        .where('assignedDoctorId', isEqualTo: doctorId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => UserModel.fromDocumentSnapshot(doc)).toList();
    });
  }

  Future<String> provisionHospitalAdminAccount({
    required String email,
    required String password,
    required String displayName,
    String? phoneNumber,
    required String hospitalId,
    required String superAdminUid,
  }) async {
    final secondaryApp = await Firebase.initializeApp(
      name: 'ProvisionAdmin_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(email: email, password: password);
      final adminUid = cred.user!.uid;

      final user = UserModel(
        uid: adminUid,
        email: email,
        displayName: displayName,
        phoneNumber: phoneNumber,
        role: UserRole.hospitalAdmin,
        hospitalId: hospitalId,
        status: 'active',
        createdBy: superAdminUid,
      );

      await _firestore.collection(FirestoreCollections.users).doc(adminUid).set(user.toMap());
      await secondaryAuth.signOut();
      await secondaryApp.delete();

      return adminUid;
    } catch (e) {
      await secondaryApp.delete();
      rethrow;
    }
  }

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
    final secondaryApp = await Firebase.initializeApp(
      name: 'ProvisionDoctor_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(email: email, password: password);
      final docUid = cred.user!.uid;

      final user = UserModel(
        uid: docUid,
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

      await _firestore.collection(FirestoreCollections.users).doc(docUid).set(user.toMap());
      await secondaryAuth.signOut();
      await secondaryApp.delete();

      return docUid;
    } catch (e) {
      await secondaryApp.delete();
      rethrow;
    }
  }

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
    final secondaryApp = await Firebase.initializeApp(
      name: 'ProvisionPatient_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(email: email, password: password);
      final patUid = cred.user!.uid;

      final user = UserModel(
        uid: patUid,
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

      await _firestore.collection(FirestoreCollections.users).doc(patUid).set(user.toMap());
      await secondaryAuth.signOut();
      await secondaryApp.delete();

      return patUid;
    } catch (e) {
      await secondaryApp.delete();
      rethrow;
    }
  }

  Future<void> updateDoctorProfile(UserModel doctor) async {
    await createUserProfile(doctor);
  }

  Future<void> updatePatientProfile(UserModel patient) async {
    await createUserProfile(patient);
  }

  Future<void> assignDoctorToPatient({
    required String hospitalId,
    required String patientUid,
    required String? newDoctorUid,
    String? oldDoctorUid,
    required String assignedByUid,
    String? patientName,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newDoctorUid == null || newDoctorUid.isEmpty) {
        updateData['assignedDoctorId'] = FieldValue.delete();
      } else {
        updateData['assignedDoctorId'] = newDoctorUid;
      }

      await _firestore.collection(FirestoreCollections.users).doc(patientUid).update(updateData);
    } catch (e) {
      debugPrint('FirestoreService assignDoctorToPatient error: $e');
      rethrow;
    }
  }

  Future<void> assignPatientToDoctor({
    required String patientId,
    required String doctorId,
  }) async {
    await assignDoctorToPatient(
      hospitalId: 'default_hospital',
      patientUid: patientId,
      newDoctorUid: doctorId,
      assignedByUid: 'system',
    );
  }

  Future<void> unassignPatientDoctor(String patientId) async {
    await assignDoctorToPatient(
      hospitalId: 'default_hospital',
      patientUid: patientId,
      newDoctorUid: null,
      assignedByUid: 'system',
    );
  }

  Future<void> reconcileHospitalData(String hospitalId) async {}

  Stream<Map<String, int>> streamHospitalDashboardStats(String hospitalId) {
    if (hospitalId.isEmpty) return Stream.value({'totalDoctors': 0, 'activeDoctors': 0, 'totalPatients': 0, 'activePatients': 0, 'unassignedPatients': 0});

    return _firestore
        .collection(FirestoreCollections.users)
        .where('hospitalId', isEqualTo: hospitalId)
        .snapshots()
        .map((snapshot) {
      int totalDoctors = 0;
      int activeDoctors = 0;
      int totalPatients = 0;
      int activePatients = 0;
      int unassignedPatients = 0;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final roleStr = data['role'] as String? ?? '';
        final status = data['status'] as String? ?? 'active';
        final doctorId = data['assignedDoctorId'] as String? ?? '';

        if (roleStr == UserRole.doctor.name || roleStr == 'doctor') {
          totalDoctors++;
          if (status == 'active') activeDoctors++;
        } else if (roleStr == UserRole.patient.name || roleStr == 'patient') {
          totalPatients++;
          if (status == 'active') activePatients++;
          if (doctorId.isEmpty) unassignedPatients++;
        }
      }

      return {
        'totalDoctors': totalDoctors,
        'activeDoctors': activeDoctors,
        'totalPatients': totalPatients,
        'activePatients': activePatients,
        'unassignedPatients': unassignedPatients,
      };
    });
  }

  // =========================================================================
  // 5. EXERCISE PRESCRIPTION OPERATIONS
  // =========================================================================

  Stream<List<ExerciseModel>> streamExercisesForPatient({
    required String hospitalId,
    required String patientId,
  }) {
    if (patientId.isEmpty) return Stream.value([]);
    final effectiveHospitalId = hospitalId.isNotEmpty ? hospitalId : 'default_hospital';

    return _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(effectiveHospitalId)
        .collection('patients')
        .doc(patientId)
        .collection('exercises')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ExerciseModel.fromDocumentSnapshot(doc)).toList();
    });
  }

  Future<void> addExerciseToPatient({
    required String hospitalId,
    required String patientId,
    required ExerciseModel exercise,
  }) async {
    try {
      final docRef = _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(hospitalId.isNotEmpty ? hospitalId : 'default_hospital')
          .collection('patients')
          .doc(patientId)
          .collection('exercises')
          .doc();

      final data = exercise.copyWith(exerciseId: docRef.id).toMap();
      await docRef.set(data);
    } catch (e) {
      debugPrint('FirestoreService addExerciseToPatient error: $e');
      rethrow;
    }
  }

  Future<void> updateExercise({
    required String hospitalId,
    required String patientId,
    required ExerciseModel exercise,
  }) async {
    try {
      final data = exercise.toMap();
      data['updatedAt'] = FieldValue.serverTimestamp();

      await _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(hospitalId.isNotEmpty ? hospitalId : 'default_hospital')
          .collection('patients')
          .doc(patientId)
          .collection('exercises')
          .doc(exercise.exerciseId)
          .update(data);
    } catch (e) {
      debugPrint('FirestoreService updateExercise error: $e');
      rethrow;
    }
  }

  Future<void> deleteExercise({
    required String hospitalId,
    required String patientId,
    required String exerciseId,
  }) async {
    try {
      await _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(hospitalId.isNotEmpty ? hospitalId : 'default_hospital')
          .collection('patients')
          .doc(patientId)
          .collection('exercises')
          .doc(exerciseId)
          .delete();
    } catch (e) {
      debugPrint('FirestoreService deleteExercise error: $e');
      rethrow;
    }
  }

  // =========================================================================
  // 6. EXERCISE COMPLETIONS & TRACKING
  // =========================================================================

  Future<void> recordExerciseCompletion({
    required String hospitalId,
    required String patientId,
    required String exerciseId,
    required ExerciseCompletionModel completion,
  }) async {
    try {
      final effectiveHospitalId = hospitalId.isNotEmpty ? hospitalId : 'default_hospital';

      // Unique deterministic completion ID for session on date to prevent duplicate records
      final compId = completion.completionId.isNotEmpty
          ? completion.completionId
          : '${exerciseId}_${completion.dateString}_session_${completion.sessionIndex}';

      final compRef = _firestore
          .collection(FirestoreCollections.hospitals)
          .doc(effectiveHospitalId)
          .collection('patients')
          .doc(patientId)
          .collection('exercises')
          .doc(exerciseId)
          .collection('completions')
          .doc(compId);

      final data = completion.toMap();
      data['completionId'] = compRef.id;

      debugPrint('[CompletionWrite] Writing completion document to path: ${compRef.path}');
      await compRef.set(data, SetOptions(merge: true));
      debugPrint('[CompletionWrite] Firestore write CONFIRMED for path: ${compRef.path}');
    } catch (e) {
      debugPrint('[CompletionWrite] ERROR writing completion to Firestore: $e');
      rethrow;
    }
  }

  Stream<List<ExerciseCompletionModel>> streamCompletionsForDate({
    required String hospitalId,
    required String patientId,
    required String exerciseId,
    required String dateString,
  }) {
    if (patientId.isEmpty || exerciseId.isEmpty) return Stream.value([]);
    final effectiveHospitalId = hospitalId.isNotEmpty ? hospitalId : 'default_hospital';

    return _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(effectiveHospitalId)
        .collection('patients')
        .doc(patientId)
        .collection('exercises')
        .doc(exerciseId)
        .collection('completions')
        .where('dateString', isEqualTo: dateString)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ExerciseCompletionModel.fromDocumentSnapshot(doc)).toList();
    });
  }

  Stream<List<ExerciseCompletionModel>> streamAllCompletionsForPatient({
    required String hospitalId,
    required String patientId,
  }) {
    if (patientId.isEmpty) return Stream.value([]);
    final effectiveHospitalId = hospitalId.isNotEmpty ? hospitalId : 'default_hospital';

    return _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(effectiveHospitalId)
        .collection('patients')
        .doc(patientId)
        .collection('exercises')
        .snapshots()
        .asyncMap((exercisesSnap) async {
      final List<ExerciseCompletionModel> allCompletions = [];
      for (var exDoc in exercisesSnap.docs) {
        try {
          final compSnap = await exDoc.reference.collection('completions').get();
          for (var cDoc in compSnap.docs) {
            allCompletions.add(ExerciseCompletionModel.fromDocumentSnapshot(cDoc));
          }
        } catch (e) {
          debugPrint('[CompletionsStream] Error fetching completions for exercise ${exDoc.id}: $e');
        }
      }
      allCompletions.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return allCompletions;
    });
  }

  Stream<List<ExerciseCompletionModel>> streamCompletionsForExercise({
    required String hospitalId,
    required String patientId,
    required String exerciseId,
  }) {
    if (patientId.isEmpty || exerciseId.isEmpty) return Stream.value([]);
    final effectiveHospitalId = hospitalId.isNotEmpty ? hospitalId : 'default_hospital';

    return _firestore
        .collection(FirestoreCollections.hospitals)
        .doc(effectiveHospitalId)
        .collection('patients')
        .doc(patientId)
        .collection('exercises')
        .doc(exerciseId)
        .collection('completions')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ExerciseCompletionModel.fromDocumentSnapshot(doc)).toList();
    });
  }

  // =========================================================================
  // 7. FIREBASE STORAGE AUDIO UPLOAD
  // =========================================================================

  /// Directly persists reference audio as a Base64 Data URI string for Firestore storage.
  /// No Firebase Storage network requests are attempted, ensuring 100% Spark free plan compatibility.
  Future<AudioUploadResult> uploadReferenceAudio({
    required String hospitalId,
    required String patientId,
    required String filePath,
    Uint8List? audioBytes,
  }) async {
    try {
      Uint8List? dataToUpload = audioBytes;

      if ((dataToUpload == null || dataToUpload.isEmpty) && filePath.startsWith('data:audio/')) {
        return AudioUploadResult(downloadUrl: filePath, storagePath: '');
      }

      if ((dataToUpload == null || dataToUpload.isEmpty) && filePath.startsWith('blob:')) {
        final response = await http.get(Uri.parse(filePath));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          dataToUpload = response.bodyBytes;
        } else {
          throw Exception('The browser recording bytes are unavailable. Please record the audio again.');
        }
      } else if ((dataToUpload == null || dataToUpload.isEmpty) && filePath.startsWith('http')) {
        final response = await http.get(Uri.parse(filePath));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          dataToUpload = response.bodyBytes;
        } else {
          throw Exception('Could not download the selected audio (HTTP ${response.statusCode}).');
        }
      } else if ((dataToUpload == null || dataToUpload.isEmpty) && filePath.isNotEmpty && !kIsWeb) {
        final file = File(filePath);
        if (file.existsSync()) dataToUpload = await file.readAsBytes();
      }

      if (dataToUpload == null || dataToUpload.isEmpty) {
        throw Exception('No audio bytes are available for reference audio persistence.');
      }

      // Validate document size safety for Base64 storage in Firestore (limit to 700 KB raw bytes -> ~933 KB Base64)
      if (dataToUpload.length > 700000) {
        throw Exception('Audio clip is too large (${(dataToUpload.length / 1024).toStringAsFixed(1)} KB). Please record a shorter 5-10 second reference clip.');
      }

      final mimeType = detectMimeType(filePath, dataToUpload);
      final base64String = base64Encode(dataToUpload);
      final dataUri = 'data:$mimeType;base64,$base64String';

      debugPrint('[AudioUpload] Successfully generated Base64 Data URI (${dataToUpload.length} bytes, $mimeType). Direct Firestore persistence (no Storage calls).');
      return AudioUploadResult(downloadUrl: dataUri, storagePath: '');
    } catch (e) {
      debugPrint('[AudioUpload] Reference audio persistence failed: $e');
      rethrow;
    }
  }

  /// Updates clinical diagnosis, symptoms, and medical notes for a patient.
  Future<void> updatePatientMedicalInfo({
    required String hospitalId,
    required String patientId,
    String? clinicalDiagnosis,
    String? symptoms,
    String? medicalHistory,
    String? doctorNotes,
    String? medicalNotes,
    String? treatmentNotes,
    int? age,
    String? dateOfBirth,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (clinicalDiagnosis != null) updateData['clinicalDiagnosis'] = clinicalDiagnosis;
      if (symptoms != null) updateData['symptoms'] = symptoms;
      if (medicalHistory != null) updateData['medicalHistory'] = medicalHistory;
      if (doctorNotes != null) updateData['doctorNotes'] = doctorNotes;
      if (medicalNotes != null) updateData['medicalNotes'] = medicalNotes;
      if (treatmentNotes != null) updateData['treatmentNotes'] = treatmentNotes;
      if (age != null) updateData['age'] = age;
      if (dateOfBirth != null) updateData['dateOfBirth'] = dateOfBirth;

      await _firestore.collection(FirestoreCollections.users).doc(patientId).update(updateData);
    } catch (e) {
      debugPrint('FirestoreService updatePatientMedicalInfo error: $e');
      rethrow;
    }
  }
}

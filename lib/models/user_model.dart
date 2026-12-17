import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/user_roles.dart';

/// Data model representing a user in the Puberphonia Voice Therapy application.
/// Uses Firebase Auth UID as the document ID and user identity.
class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final String? phoneNumber;
  final UserRole role;
  final String? hospitalId;
  final String? assignedDoctorId;
  final String? specialization;
  final String? qualification;
  final String? experience;
  final String? gender;
  final String? address;
  final int? age;
  final String? dateOfBirth;
  final String? clinicalDiagnosis;
  final String? symptoms;
  final String? medicalNotes;
  final String? treatmentNotes;
  final String status; // 'active' or 'inactive'
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastLoginAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    this.phoneNumber,
    required this.role,
    this.hospitalId,
    this.assignedDoctorId,
    this.specialization,
    this.qualification,
    this.experience,
    this.gender,
    this.address,
    this.age,
    this.dateOfBirth,
    this.clinicalDiagnosis,
    this.symptoms,
    this.medicalNotes,
    this.treatmentNotes,
    String? status,
    bool? isActive,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.lastLoginAt,
  }) : status = status ?? ((isActive ?? true) ? 'active' : 'inactive');

  bool get isActive => status.toLowerCase() == 'active';
  String? get doctorId => assignedDoctorId;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'phoneNumber': phoneNumber,
      'role': role.key,
      'hospitalId': hospitalId,
      'doctorId': assignedDoctorId,
      'assignedDoctorId': assignedDoctorId,
      'specialization': specialization,
      'qualification': qualification,
      'experience': experience,
      'gender': gender,
      'address': address,
      'age': age,
      'dateOfBirth': dateOfBirth,
      'clinicalDiagnosis': clinicalDiagnosis,
      'symptoms': symptoms,
      'medicalNotes': medicalNotes,
      'treatmentNotes': treatmentNotes,
      'status': status,
      'createdBy': createdBy,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
      'lastLoginAt': lastLoginAt != null ? Timestamp.fromDate(lastLoginAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    String statusStr = 'active';
    if (map.containsKey('status')) {
      statusStr = map['status'] as String? ?? 'active';
    } else if (map.containsKey('isActive')) {
      statusStr = (map['isActive'] as bool? ?? true) ? 'active' : 'inactive';
    }

    final docId = map['assignedDoctorId'] as String? ?? map['doctorId'] as String?;

    return UserModel(
      uid: documentId,
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? map['phone'] as String?,
      role: UserRole.fromString(map['role'] as String?),
      hospitalId: map['hospitalId'] as String?,
      assignedDoctorId: docId,
      specialization: map['specialization'] as String?,
      qualification: map['qualification'] as String?,
      experience: map['experience'] as String?,
      gender: map['gender'] as String?,
      address: map['address'] as String?,
      age: (map['age'] as num?)?.toInt(),
      dateOfBirth: map['dateOfBirth'] as String?,
      clinicalDiagnosis: map['clinicalDiagnosis'] as String? ?? map['diagnosis'] as String?,
      symptoms: map['symptoms'] as String?,
      medicalNotes: map['medicalNotes'] as String? ?? map['history'] as String?,
      treatmentNotes: map['treatmentNotes'] as String?,
      status: statusStr,
      createdBy: map['createdBy'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      lastLoginAt: (map['lastLoginAt'] as Timestamp?)?.toDate(),
    );
  }

  factory UserModel.fromDocumentSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel.fromMap(data, doc.id);
  }

  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? phoneNumber,
    UserRole? role,
    String? hospitalId,
    String? assignedDoctorId,
    String? specialization,
    String? qualification,
    String? experience,
    String? gender,
    String? address,
    int? age,
    String? dateOfBirth,
    String? clinicalDiagnosis,
    String? symptoms,
    String? medicalNotes,
    String? treatmentNotes,
    String? status,
    bool? isActive,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastLoginAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      hospitalId: hospitalId ?? this.hospitalId,
      assignedDoctorId: assignedDoctorId ?? this.assignedDoctorId,
      specialization: specialization ?? this.specialization,
      qualification: qualification ?? this.qualification,
      experience: experience ?? this.experience,
      gender: gender ?? this.gender,
      address: address ?? this.address,
      age: age ?? this.age,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      clinicalDiagnosis: clinicalDiagnosis ?? this.clinicalDiagnosis,
      symptoms: symptoms ?? this.symptoms,
      medicalNotes: medicalNotes ?? this.medicalNotes,
      treatmentNotes: treatmentNotes ?? this.treatmentNotes,
      status: status ?? (isActive != null ? (isActive ? 'active' : 'inactive') : this.status),
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }
}

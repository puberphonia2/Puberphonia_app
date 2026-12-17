import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Data model representing a Voice Exercise assigned to a Patient by a Doctor.
class ExerciseModel {
  final String exerciseId;
  final String patientId;
  final String doctorId;
  final String hospitalId;
  final String exerciseName;
  final String description; // Purpose of exercise
  final String instructions; // Step-by-step instructions
  final String precautions; // Clinical precautions or instructions
  final String frequency; // e.g. "Daily"
  final String reminderTime;
  final String status; // 'active', 'completed', 'paused'
  final int sessionsPerDay; // e.g. 3
  final int repetitionsPerSession; // e.g. 5
  final String? doctorNotes;
  final String? referenceAudioUrl; // Base64 Data URI or Storage URL
  final String? referenceAudioStoragePath;
  final String? referenceAudioDuration;
  final Map<String, dynamic>? referenceFeatures; // Extracted AI feature JSON object
  final String? referenceFeatureSchemaVersion;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ExerciseModel({
    required this.exerciseId,
    required this.patientId,
    required this.doctorId,
    required this.hospitalId,
    required this.exerciseName,
    this.description = '',
    this.instructions = '',
    this.precautions = '',
    this.frequency = 'Daily',
    this.reminderTime = '09:00 AM',
    this.status = 'active',
    this.sessionsPerDay = 1,
    this.repetitionsPerSession = 5,
    this.doctorNotes,
    this.referenceAudioUrl,
    this.referenceAudioStoragePath,
    this.referenceAudioDuration,
    this.referenceFeatures,
    this.referenceFeatureSchemaVersion,
    this.startDate,
    this.endDate,
    this.createdAt,
    this.updatedAt,
  });

  bool get isActive => status.toLowerCase() == 'active';
  int get totalRepetitionsPerDay => sessionsPerDay * repetitionsPerSession;

  Map<String, dynamic> toMap() {
    return {
      'exerciseId': exerciseId,
      'patientId': patientId,
      'doctorId': doctorId,
      'hospitalId': hospitalId,
      'exerciseName': exerciseName,
      'description': description,
      'instructions': instructions,
      'precautions': precautions,
      'frequency': frequency,
      'reminderTime': reminderTime,
      'status': status,
      'sessionsPerDay': sessionsPerDay,
      'repetitionsPerSession': repetitionsPerSession,
      'doctorNotes': doctorNotes,
      'referenceAudioUrl': referenceAudioUrl,
      'referenceAudioStoragePath': referenceAudioStoragePath,
      'referenceAudioDuration': referenceAudioDuration,
      // Store complete referenceFeatures JSON as a string in Firestore to avoid nested array limitation
      'referenceFeatures': referenceFeatures != null ? jsonEncode(referenceFeatures) : null,
      'referenceFeatureSchemaVersion': referenceFeatureSchemaVersion,
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory ExerciseModel.fromMap(Map<String, dynamic> map, String documentId) {
    Map<String, dynamic>? parsedFeatures;
    if (map['referenceFeatures'] != null) {
      final rawRef = map['referenceFeatures'];
      if (rawRef is String) {
        try {
          final decoded = jsonDecode(rawRef);
          if (decoded is Map) {
            parsedFeatures = Map<String, dynamic>.from(decoded);
          }
        } catch (e) {
          debugPrint('ExerciseModel error decoding referenceFeatures JSON string: $e');
        }
      } else if (rawRef is Map) {
        parsedFeatures = Map<String, dynamic>.from(rawRef);
      }
    }

    return ExerciseModel(
      exerciseId: documentId,
      patientId: map['patientId'] as String? ?? '',
      doctorId: map['doctorId'] as String? ?? '',
      hospitalId: map['hospitalId'] as String? ?? '',
      exerciseName: map['exerciseName'] as String? ?? 'Voice Exercise',
      description: map['description'] as String? ?? '',
      instructions: map['instructions'] as String? ?? '',
      precautions: map['precautions'] as String? ?? '',
      frequency: map['frequency'] as String? ?? 'Daily',
      reminderTime: map['reminderTime'] as String? ?? '09:00 AM',
      status: map['status'] as String? ?? 'active',
      sessionsPerDay: (map['sessionsPerDay'] as num?)?.toInt() ?? 1,
      repetitionsPerSession: (map['repetitionsPerSession'] as num?)?.toInt() ?? 5,
      doctorNotes: map['doctorNotes'] as String?,
      referenceAudioUrl: map['referenceAudioUrl'] as String? ?? map['audioUrl'] as String?,
      referenceAudioStoragePath: map['referenceAudioStoragePath'] as String?,
      referenceAudioDuration: map['referenceAudioDuration'] as String?,
      referenceFeatures: parsedFeatures,
      referenceFeatureSchemaVersion: map['referenceFeatureSchemaVersion'] as String?,
      startDate: (map['startDate'] as Timestamp?)?.toDate(),
      endDate: (map['endDate'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory ExerciseModel.fromDocumentSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ExerciseModel.fromMap(data, doc.id);
  }

  ExerciseModel copyWith({
    String? exerciseId,
    String? patientId,
    String? doctorId,
    String? hospitalId,
    String? exerciseName,
    String? description,
    String? instructions,
    String? precautions,
    String? frequency,
    String? reminderTime,
    String? status,
    int? sessionsPerDay,
    int? repetitionsPerSession,
    String? doctorNotes,
    String? referenceAudioUrl,
    String? referenceAudioStoragePath,
    String? referenceAudioDuration,
    Map<String, dynamic>? referenceFeatures,
    String? referenceFeatureSchemaVersion,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ExerciseModel(
      exerciseId: exerciseId ?? this.exerciseId,
      patientId: patientId ?? this.patientId,
      doctorId: doctorId ?? this.doctorId,
      hospitalId: hospitalId ?? this.hospitalId,
      exerciseName: exerciseName ?? this.exerciseName,
      description: description ?? this.description,
      instructions: instructions ?? this.instructions,
      precautions: precautions ?? this.precautions,
      frequency: frequency ?? this.frequency,
      reminderTime: reminderTime ?? this.reminderTime,
      status: status ?? this.status,
      sessionsPerDay: sessionsPerDay ?? this.sessionsPerDay,
      repetitionsPerSession: repetitionsPerSession ?? this.repetitionsPerSession,
      doctorNotes: doctorNotes ?? this.doctorNotes,
      referenceAudioUrl: referenceAudioUrl ?? this.referenceAudioUrl,
      referenceAudioStoragePath: referenceAudioStoragePath ?? this.referenceAudioStoragePath,
      referenceAudioDuration: referenceAudioDuration ?? this.referenceAudioDuration,
      referenceFeatures: referenceFeatures ?? this.referenceFeatures,
      referenceFeatureSchemaVersion: referenceFeatureSchemaVersion ?? this.referenceFeatureSchemaVersion,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

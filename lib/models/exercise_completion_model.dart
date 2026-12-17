import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Data model representing an individual session completion record for an exercise.
class ExerciseCompletionModel {
  final String completionId;
  final String exerciseId;
  final String patientId;
  final String doctorId;
  final String hospitalId;
  final DateTime completedAt;
  final String dateString; // Formatted "yyyy-MM-dd" for daily grouping
  final int sessionIndex; // e.g. 1, 2, 3
  final String sessionName; // e.g. "Session 1 of 3"
  final int repetitionsCompleted; // e.g. 5
  final String? patientNotes;
  final String? recordingUrl;
  final double? overallSimilarity;
  final bool? accepted;
  final double? threshold;
  final String? verificationMessage;
  final String? verificationFeedback;
  final Map<String, dynamic>? featureScores;
  final Map<String, dynamic>? patientFeatures;

  const ExerciseCompletionModel({
    required this.completionId,
    required this.exerciseId,
    required this.patientId,
    required this.doctorId,
    required this.hospitalId,
    required this.completedAt,
    required this.dateString,
    this.sessionIndex = 1,
    this.sessionName = 'Session 1',
    this.repetitionsCompleted = 5,
    this.patientNotes,
    this.recordingUrl,
    this.overallSimilarity,
    this.accepted,
    this.threshold,
    this.verificationMessage,
    this.verificationFeedback,
    this.featureScores,
    this.patientFeatures,
  });

  Map<String, dynamic> toMap() {
    return {
      'completionId': completionId,
      'exerciseId': exerciseId,
      'patientId': patientId,
      'doctorId': doctorId,
      'hospitalId': hospitalId,
      'completedAt': Timestamp.fromDate(completedAt),
      'dateString': dateString,
      'sessionIndex': sessionIndex,
      'sessionName': sessionName,
      'repetitionsCompleted': repetitionsCompleted,
      'patientNotes': patientNotes,
      'recordingUrl': recordingUrl,
      'overallSimilarity': overallSimilarity,
      'accepted': accepted,
      'threshold': threshold,
      'verificationMessage': verificationMessage,
      'verificationFeedback': verificationFeedback,
      'featureScores': featureScores != null ? jsonEncode(featureScores) : null,
      'patientFeatures': patientFeatures != null ? jsonEncode(patientFeatures) : null,
    };
  }

  factory ExerciseCompletionModel.fromMap(Map<String, dynamic> map, String documentId) {
    final timestamp = map['completedAt'] as Timestamp?;
    final completedAt = timestamp?.toDate() ?? DateTime.now();
    final dateStr = map['dateString'] as String? ??
        "${completedAt.year}-${completedAt.month.toString().padLeft(2, '0')}-${completedAt.day.toString().padLeft(2, '0')}";

    Map<String, dynamic>? parseJsonOrMap(dynamic val) {
      if (val == null) return null;
      if (val is String) {
        try {
          final decoded = jsonDecode(val);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (e) {
          debugPrint('ExerciseCompletionModel error decoding JSON string: $e');
        }
      } else if (val is Map) {
        return Map<String, dynamic>.from(val);
      }
      return null;
    }

    return ExerciseCompletionModel(
      completionId: documentId,
      exerciseId: map['exerciseId'] as String? ?? '',
      patientId: map['patientId'] as String? ?? '',
      doctorId: map['doctorId'] as String? ?? '',
      hospitalId: map['hospitalId'] as String? ?? '',
      completedAt: completedAt,
      dateString: dateStr,
      sessionIndex: (map['sessionIndex'] as num?)?.toInt() ?? 1,
      sessionName: map['sessionName'] as String? ?? 'Session 1',
      repetitionsCompleted: (map['repetitionsCompleted'] as num?)?.toInt() ?? 5,
      patientNotes: map['patientNotes'] as String?,
      recordingUrl: map['recordingUrl'] as String?,
      overallSimilarity: (map['overallSimilarity'] as num?)?.toDouble(),
      accepted: map['accepted'] as bool?,
      threshold: (map['threshold'] as num?)?.toDouble(),
      verificationMessage: map['verificationMessage'] as String?,
      verificationFeedback: map['verificationFeedback'] as String?,
      featureScores: parseJsonOrMap(map['featureScores']),
      patientFeatures: parseJsonOrMap(map['patientFeatures']),
    );
  }

  factory ExerciseCompletionModel.fromDocumentSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ExerciseCompletionModel.fromMap(data, doc.id);
  }
}

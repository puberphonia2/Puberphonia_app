import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/user_model.dart';
import '../../models/exercise_model.dart';
import '../../models/exercise_completion_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../services/voice_engine_service.dart';

const Color _kPrimaryTeal = Color(0xFF00668A);
const Color _kLightTeal = Color(0xFFE6F2F7);
const Color _kCompletedGreen = Color(0xFF2E7D32);
const Color _kCompletedLightGreen = Color(0xFFE8F5E9);
const Color _kPendingBlue = Color(0xFF0288D1);
const Color _kPendingLightBlue = Color(0xFFE1F5FE);
const Color _kMissedRed = Color(0xFFD32F2F);
const Color _kMissedLightRed = Color(0xFFFDEDED);
const Color _kWarningOrange = Color(0xFFED6C02);
const Color _kWarningLightOrange = Color(0xFFFFF4E5);

bool _isSameDay(DateTime d1, DateTime d2) {
  return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
}

bool _isFutureDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  return target.isAfter(today);
}

bool _isPastDay(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  return target.isBefore(today);
}

class PatientHomeScreen extends StatefulWidget {
  final UserModel user;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  const PatientHomeScreen({
    super.key,
    required this.user,
    this.authService,
    this.firestoreService,
  });

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  late final AuthService _authService;
  late final FirestoreService _firestoreService;
  final AudioService _audioService = AudioService();

  int _selectedIndex = 0;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _firestoreService = widget.firestoreService ?? FirestoreService();
  }

  @override
  void dispose() {
    _audioService.dispose();
    super.dispose();
  }

  String get _hospitalId => widget.user.hospitalId ?? '';
  String get _doctorId => widget.user.assignedDoctorId ?? widget.user.doctorId ?? '';

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out of Puberphonia Voice Therapy?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await _authService.signOut();
            },
            style: FilledButton.styleFrom(backgroundColor: _kPrimaryTeal),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Future<bool> _markSessionCompleted(
    ExerciseModel exercise,
    int sessionIndex, {
    DateTime? targetDate,
    Map<String, dynamic>? verificationResult,
    String? recordingUrl,
  }) async {
    final dateToRecord = targetDate ?? _selectedDate;

    if (!_isSameDay(dateToRecord, DateTime.now())) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can only complete therapy sessions scheduled for today.'),
          backgroundColor: _kWarningOrange,
        ),
      );
      return false;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(dateToRecord);
    final effectiveHospitalId = exercise.hospitalId.isNotEmpty
        ? exercise.hospitalId
        : (_hospitalId.isNotEmpty ? _hospitalId : (widget.user.hospitalId ?? 'default_hospital'));

    String? feedbackStr;
    if (verificationResult != null && verificationResult['feedback'] != null) {
      final fb = verificationResult['feedback'];
      if (fb is List) {
        feedbackStr = fb.join('. ');
      } else {
        feedbackStr = fb.toString();
      }
    }

    final completion = ExerciseCompletionModel(
      completionId: '',
      exerciseId: exercise.exerciseId,
      patientId: widget.user.uid,
      doctorId: exercise.doctorId,
      hospitalId: effectiveHospitalId,
      completedAt: DateTime.now(),
      dateString: dateStr,
      sessionIndex: sessionIndex,
      sessionName: 'Session $sessionIndex of ${exercise.sessionsPerDay}',
      repetitionsCompleted: exercise.repetitionsPerSession,
      recordingUrl: recordingUrl,
      overallSimilarity: (verificationResult?['overall_similarity'] as num?)?.toDouble(),
      accepted: verificationResult?['accepted'] as bool?,
      threshold: (verificationResult?['threshold'] as num?)?.toDouble(),
      verificationMessage: verificationResult?['message'] as String?,
      verificationFeedback: feedbackStr,
      featureScores: verificationResult?['feature_scores'] != null
          ? Map<String, dynamic>.from(verificationResult!['feature_scores'] as Map)
          : null,
      patientFeatures: verificationResult?['patient_features'] != null
          ? Map<String, dynamic>.from(verificationResult!['patient_features'] as Map)
          : null,
    );

    try {
      await _firestoreService.recordExerciseCompletion(
        hospitalId: effectiveHospitalId,
        patientId: widget.user.uid,
        exerciseId: exercise.exerciseId,
        completion: completion,
      );

      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Session $sessionIndex marked as completed!'),
          backgroundColor: _kCompletedGreen,
        ),
      );
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to record completion: $e'), backgroundColor: _kMissedRed),
      );
      return false;
    }
  }

  void _showCelebrationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: _kCompletedLightGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, size: 64, color: _kCompletedGreen),
            ),
            const SizedBox(height: 16),
            const Text(
              'Great Job!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
            ),
            const SizedBox(height: 8),
            const Text(
              'You have completed today\'s voice therapy sessions.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black87),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _kLightTeal,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today_rounded, size: 18, color: _kPrimaryTeal),
                  SizedBox(width: 8),
                  Text('Next Session: Tomorrow', style: TextStyle(fontWeight: FontWeight.bold, color: _kPrimaryTeal)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: FilledButton.styleFrom(backgroundColor: _kPrimaryTeal),
                child: const Text('Back to Dashboard'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFD),
      appBar: AppBar(
        backgroundColor: _kPrimaryTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Patient Therapy Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: _confirmLogout,
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            _buildMyDetailsTab(theme),
            _buildAssignedTasksTab(theme),
            _buildHistoryAndRecordsTab(theme),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(15),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: NavigationBar(
          elevation: 0,
          backgroundColor: Colors.white,
          indicatorColor: _kLightTeal,
          selectedIndex: _selectedIndex,
          onDestinationSelected: (int index) {
            setState(() {
              _selectedIndex = index;
            });
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded, color: Colors.grey),
              selectedIcon: Icon(Icons.person_rounded, color: _kPrimaryTeal),
              label: 'My Details',
            ),
            NavigationDestination(
              icon: Icon(Icons.task_alt_outlined, color: Colors.grey),
              selectedIcon: Icon(Icons.task_alt_rounded, color: _kPrimaryTeal),
              label: 'Assigned Tasks',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_edu_outlined, color: Colors.grey),
              selectedIcon: Icon(Icons.history_edu_rounded, color: _kPrimaryTeal),
              label: 'History & Records',
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 1: MY DETAILS DASHBOARD (Screen 1)
  // ==========================================

  Widget _buildMyDetailsTab(ThemeData theme) {
    return StreamBuilder<List<ExerciseModel>>(
      stream: _firestoreService.streamExercisesForPatient(
        hospitalId: _hospitalId,
        patientId: widget.user.uid,
      ),
      builder: (context, exercisesSnap) {
        final exercises = exercisesSnap.data ?? [];

        return StreamBuilder<List<ExerciseCompletionModel>>(
          stream: _firestoreService.streamAllCompletionsForPatient(
            hospitalId: _hospitalId,
            patientId: widget.user.uid,
          ),
          builder: (context, completionsSnap) {
            final completions = completionsSnap.data ?? [];
            final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
            final todayCompletions = completions.where((c) => c.dateString == todayStr).toList();
            final totalRequiredToday = exercises.fold<int>(0, (sum, e) => sum + e.sessionsPerDay);

            final overallProgressPct = completions.isEmpty
                ? 0
                : ((completions.length / (math.max(1, exercises.length * 15))) * 100).clamp(0, 100).toInt();

            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Welcome Curved Header
                  Container(
                    decoration: const BoxDecoration(
                      color: _kPrimaryTeal,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: Colors.white,
                              child: Text(
                                widget.user.displayName.isNotEmpty ? widget.user.displayName[0].toUpperCase() : 'P',
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Welcome,', style: TextStyle(color: Colors.white70, fontSize: 13)),
                                  Text(
                                    widget.user.displayName.isNotEmpty ? widget.user.displayName : 'Patient',
                                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(40),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text('Patient', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Doctor Card
                        _buildDoctorCard(theme),

                        const SizedBox(height: 12),

                        // Hospital Card
                        _buildHospitalCard(theme),

                        const SizedBox(height: 20),

                        // Voice Therapy Journey Section Header
                        const Text(
                          'Your Voice Therapy Journey',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                        ),
                        const SizedBox(height: 12),

                        // Stats Summary Row
                        Row(
                          children: [
                            Expanded(
                              child: Card(
                                elevation: 1,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: const BoxDecoration(
                                              color: _kCompletedLightGreen,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.check_circle, color: _kCompletedGreen, size: 20),
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              '${todayCompletions.length}/${totalRequiredToday > 0 ? totalRequiredToday : 3}',
                                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _kCompletedGreen),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Text('Sessions Today', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Card(
                                elevation: 1,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: const BoxDecoration(
                                              color: _kLightTeal,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.bar_chart_rounded, color: _kPrimaryTeal, size: 20),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '$overallProgressPct%',
                                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Text('Overall Progress', style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Motivational Card
                        Card(
                          elevation: 1,
                          color: _kWarningLightOrange,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: _kWarningOrange.withAlpha(60)),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(14.0),
                            child: Row(
                              children: [
                                Icon(Icons.star_rounded, color: _kWarningOrange, size: 28),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Keep going!', style: TextStyle(fontWeight: FontWeight.bold, color: _kWarningOrange, fontSize: 13)),
                                      Text('You\'re making great progress in your voice recovery.', style: TextStyle(fontSize: 12, color: Colors.black87)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Personal Details Card
                        Card(
                          elevation: 1,
                          color: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Personal Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _kPrimaryTeal)),
                                const Divider(height: 20),
                                _buildDetailRow('Age / DOB', '${widget.user.age ?? "N/A"} years (${widget.user.dateOfBirth ?? "Not specified"})'),
                                _buildDetailRow('Gender', widget.user.gender ?? 'Not specified'),
                                _buildDetailRow('Phone', widget.user.phoneNumber ?? 'Not specified'),
                                _buildDetailRow('Address', widget.user.address ?? 'Not specified'),
                                _buildDetailRow('Patient ID', widget.user.uid),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDoctorCard(ThemeData theme) {
    if (_doctorId.isEmpty) {
      return Card(
        elevation: 1,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(16.0),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: _kLightTeal,
                child: Icon(Icons.person_outline_rounded, color: _kPrimaryTeal),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text('Primary Doctor Not Assigned Yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ],
          ),
        ),
      );
    }

    return FutureBuilder<UserModel?>(
      future: _firestoreService.getUser(_doctorId),
      builder: (context, snapshot) {
        final doc = snapshot.data;
        final docName = doc?.displayName.isNotEmpty == true ? 'Dr. ${doc!.displayName}' : 'Assigned Doctor';
        final spec = (doc != null && doc.specialization != null && doc.specialization!.isNotEmpty)
            ? doc.specialization!
            : 'Consultant ENT / Voice Specialist';

        return Card(
          elevation: 1,
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: _kLightTeal,
                  child: const Icon(Icons.medical_services_rounded, color: _kPrimaryTeal, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(docName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(spec, style: const TextStyle(color: _kPrimaryTeal, fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.grey),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHospitalCard(ThemeData theme) {
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _kLightTeal,
              child: const Icon(Icons.local_hospital_rounded, color: _kPrimaryTeal, size: 24),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Puberphonia Voice Center', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  SizedBox(height: 2),
                  Text('Main Clinical Facility', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 2: ASSIGNED TASKS (Screens 2, 3, 4, 7, 8)
  // ==========================================

  Widget _buildAssignedTasksTab(ThemeData theme) {
    return StreamBuilder<List<ExerciseModel>>(
      stream: _firestoreService.streamExercisesForPatient(
        hospitalId: _hospitalId,
        patientId: widget.user.uid,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _kPrimaryTeal));
        }

        final exercises = snapshot.data ?? [];

        // Screen 7: No Tasks State
        if (exercises.isEmpty) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                const SizedBox(height: 40),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: _kLightTeal,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.assignment_turned_in_outlined, size: 64, color: _kPrimaryTeal),
                ),
                const SizedBox(height: 24),
                const Text(
                  'No exercises assigned yet',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Please contact your doctor for further instructions.',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedIndex = 0;
                    });
                  },
                  icon: const Icon(Icons.person_rounded),
                  label: const Text('Go to Profile'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _kPrimaryTeal,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
              ],
            ),
          );
        }

        return StreamBuilder<List<ExerciseCompletionModel>>(
          stream: _firestoreService.streamAllCompletionsForPatient(
            hospitalId: _hospitalId,
            patientId: widget.user.uid,
          ),
          builder: (context, completionsSnap) {
            final completions = completionsSnap.data ?? [];
            final selectedDateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
            final completionsOnSelectedDate = completions.where((c) => c.dateString == selectedDateStr).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Date Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Assigned Tasks',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded, color: _kPrimaryTeal),
                            onPressed: () {
                              setState(() {
                                _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                              });
                            },
                          ),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate,
                                firstDate: DateTime.now().subtract(const Duration(days: 90)),
                                lastDate: DateTime.now().add(const Duration(days: 90)),
                              );
                              if (picked != null) {
                                setState(() {
                                  _selectedDate = picked;
                                });
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _kLightTeal,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 14, color: _kPrimaryTeal),
                                  const SizedBox(width: 6),
                                  Text(
                                    DateFormat('MMM dd, yyyy').format(_selectedDate),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: _kPrimaryTeal, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded, color: _kPrimaryTeal),
                            onPressed: () {
                              setState(() {
                                _selectedDate = _selectedDate.add(const Duration(days: 1));
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Prescribed Exercises Cards (Screen 2)
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: exercises.length,
                    itemBuilder: (context, index) {
                      final exercise = exercises[index];
                      final exCompletionsOnDate = completionsOnSelectedDate.where((c) => c.exerciseId == exercise.exerciseId).toList();
                      final completedCount = exCompletionsOnDate.length;
                      final totalSessions = exercise.sessionsPerDay;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 16),
                        elevation: 1,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => _ExerciseDetailScreen(
                                  exercise: exercise,
                                  patientUser: widget.user,
                                  hospitalId: _hospitalId,
                                  firestoreService: _firestoreService,
                                  audioService: _audioService,
                                  initialDate: _selectedDate,
                                  onSessionCompleted: (sessionNum, result, url) async {
                                    final ok = await _markSessionCompleted(
                                      exercise,
                                      sessionNum,
                                      targetDate: _selectedDate,
                                      verificationResult: result,
                                      recordingUrl: url,
                                    );
                                    if (ok && (exCompletionsOnDate.length + 1) >= exercise.sessionsPerDay) {
                                      _showCelebrationDialog();
                                    }
                                    return ok;
                                  },
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: const BoxDecoration(
                                        color: _kLightTeal,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.graphic_eq_rounded, color: _kPrimaryTeal, size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            exercise.exerciseName,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                          if (exercise.description.isNotEmpty)
                                            Text(
                                              exercise.description,
                                              style: const TextStyle(color: Colors.grey, fontSize: 12),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    const Icon(Icons.timer_outlined, size: 14, color: _kPrimaryTeal),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${exercise.sessionsPerDay * 5} min per day • ${exercise.sessionsPerDay} sessions',
                                      style: const TextStyle(fontSize: 12, color: Colors.black87),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text('Progress Today', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                        Text(
                                          '$completedCount / $totalSessions',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: (completedCount / math.max(1, totalSessions)).clamp(0.0, 1.0),
                                        backgroundColor: Colors.grey.shade200,
                                        color: completedCount >= totalSessions ? _kCompletedGreen : _kPrimaryTeal,
                                        minHeight: 6,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 8),

                  // "Sessions for Selected Date" Breakdown
                  Text(
                    'Sessions for ${DateFormat('MMMM dd').format(_selectedDate)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                  ),
                  const SizedBox(height: 10),

                  ..._buildSessionsForSelectedDate(exercises, completionsOnSelectedDate),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildSessionsForSelectedDate(
    List<ExerciseModel> exercises,
    List<ExerciseCompletionModel> completionsOnSelectedDate,
  ) {
    final List<Widget> sessionWidgets = [];

    for (var exercise in exercises) {
      final exCompletions = completionsOnSelectedDate.where((c) => c.exerciseId == exercise.exerciseId).toList();

      for (int sIndex = 0; sIndex < exercise.sessionsPerDay; sIndex++) {
        final sessionNum = sIndex + 1;
        final isDone = exCompletions.any((c) => c.sessionIndex == sessionNum);
        final scheduledTimeStr = _getScheduledTime(exercise.reminderTime, sessionNum, exercise.sessionsPerDay);

        final isFutureDate = _isFutureDay(_selectedDate);
        final isPastDate = _isPastDay(_selectedDate);

        String statusBadgeText = 'Pending';
        Color statusBgColor = _kPendingLightBlue;
        Color statusTextColor = _kPendingBlue;

        if (isDone) {
          statusBadgeText = 'Completed';
          statusBgColor = _kCompletedGreen.withAlpha(30);
          statusTextColor = _kCompletedGreen;
        } else if (isFutureDate) {
          statusBadgeText = 'Upcoming';
          statusBgColor = _kLightTeal;
          statusTextColor = _kPrimaryTeal;
        } else if (isPastDate) {
          statusBadgeText = 'Missed';
          statusBgColor = _kMissedLightRed;
          statusTextColor = _kMissedRed;
        }

        sessionWidgets.add(
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 0.5,
            color: isDone ? _kCompletedLightGreen : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isDone ? _kCompletedGreen.withAlpha(80) : Colors.grey.shade200,
              ),
            ),
            child: ListTile(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => _SessionDetailScreen(
                      exercise: exercise,
                      sessionIndex: sessionNum,
                      scheduledTimeStr: scheduledTimeStr,
                      patientUser: widget.user,
                      hospitalId: _hospitalId,
                      firestoreService: _firestoreService,
                      audioService: _audioService,
                      targetDate: _selectedDate,
                      isInitiallyCompleted: isDone,
                      onCompleted: (verifyResult, recUrl) async {
                        final ok = await _markSessionCompleted(
                          exercise,
                          sessionNum,
                          targetDate: _selectedDate,
                          verificationResult: verifyResult,
                          recordingUrl: recUrl,
                        );
                        if (ok) {
                          final updatedCount = exCompletions.length + 1;
                          if (updatedCount >= exercise.sessionsPerDay) {
                            _showCelebrationDialog();
                          }
                        }
                      },
                    ),
                  ),
                );
              },
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: isDone ? _kCompletedGreen : (isFutureDate ? _kLightTeal : (isPastDate ? _kMissedLightRed : _kLightTeal)),
                child: Icon(
                  isDone
                      ? Icons.check_rounded
                      : (isFutureDate ? Icons.lock_clock_rounded : (isPastDate ? Icons.error_outline_rounded : Icons.play_arrow_rounded)),
                  size: 16,
                  color: isDone ? Colors.white : (isPastDate ? _kMissedRed : _kPrimaryTeal),
                ),
              ),
              title: Text(
                'Session $sessionNum • $scheduledTimeStr',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isDone ? _kCompletedGreen : Colors.black87,
                ),
              ),
              subtitle: Text(exercise.exerciseName, style: const TextStyle(fontSize: 12, color: Colors.grey)),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusBadgeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: statusTextColor,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return sessionWidgets;
  }

  // ==========================================
  // TAB 3: HISTORY & RECORDS (Screen 6)
  // ==========================================

  Widget _buildHistoryAndRecordsTab(ThemeData theme) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: _kPrimaryTeal,
              unselectedLabelColor: Colors.grey,
              indicatorColor: _kPrimaryTeal,
              indicatorWeight: 3,
              tabs: [
                Tab(text: 'Exercise History'),
                Tab(text: 'Audio Records'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildExerciseHistorySubTab(),
                _buildAudioRecordsSubTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseHistorySubTab() {
    return StreamBuilder<List<ExerciseModel>>(
      stream: _firestoreService.streamExercisesForPatient(
        hospitalId: _hospitalId,
        patientId: widget.user.uid,
      ),
      builder: (context, exercisesSnap) {
        final exercises = exercisesSnap.data ?? [];
        final totalSessionsPerDay = exercises.fold<int>(0, (sum, e) => sum + e.sessionsPerDay);

        return StreamBuilder<List<ExerciseCompletionModel>>(
          stream: _firestoreService.streamAllCompletionsForPatient(
            hospitalId: _hospitalId,
            patientId: widget.user.uid,
          ),
          builder: (context, completionsSnap) {
            if (completionsSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: _kPrimaryTeal));
            }

            final completions = completionsSnap.data ?? [];

            if (completions.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Text('No session completions logged yet.', style: TextStyle(color: Colors.grey)),
                ),
              );
            }

            final Map<String, List<ExerciseCompletionModel>> groupedByDate = {};
            for (var c in completions) {
              groupedByDate.putIfAbsent(c.dateString, () => []).add(c);
            }

            final sortedDates = groupedByDate.keys.toList()..sort((a, b) => b.compareTo(a));

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sortedDates.length,
              itemBuilder: (context, index) {
                final dateStr = sortedDates[index];
                final dateCompletions = groupedByDate[dateStr] ?? [];
                final targetTotal = totalSessionsPerDay > 0 ? totalSessionsPerDay : 3;
                final pct = ((dateCompletions.length / targetTotal) * 100).clamp(0, 100).toInt();

                DateTime parsedDate;
                try {
                  parsedDate = DateFormat('yyyy-MM-dd').parse(dateStr);
                } catch (_) {
                  parsedDate = DateTime.now();
                }

                Color pctBgColor = _kCompletedLightGreen;
                Color pctTextColor = _kCompletedGreen;
                if (pct < 50) {
                  pctBgColor = _kMissedLightRed;
                  pctTextColor = _kMissedRed;
                } else if (pct < 100) {
                  pctBgColor = _kWarningLightOrange;
                  pctTextColor = _kWarningOrange;
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 1,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  child: ExpansionTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: _kLightTeal,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.calendar_month_rounded, color: _kPrimaryTeal, size: 20),
                    ),
                    title: Text(
                      DateFormat('MMM dd, yyyy').format(parsedDate),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: Text('${dateCompletions.length} / $targetTotal sessions completed', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: pctBgColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$pct%',
                        style: TextStyle(fontWeight: FontWeight.bold, color: pctTextColor, fontSize: 12),
                      ),
                    ),
                    children: dateCompletions.map((c) {
                      final simText = c.overallSimilarity != null ? ' • Similarity: ${c.overallSimilarity!.toStringAsFixed(1)}%' : '';
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.check_circle_rounded, color: _kCompletedGreen, size: 18),
                        title: Text('${c.sessionName}$simText', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        subtitle: Text(
                          c.verificationFeedback?.isNotEmpty == true
                              ? 'AI Feedback: ${c.verificationFeedback}'
                              : 'Reps: ${c.repetitionsCompleted}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Text(DateFormat('hh:mm a').format(c.completedAt), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      );
                    }).toList(),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildAudioRecordsSubTab() {
    return StreamBuilder<List<ExerciseModel>>(
      stream: _firestoreService.streamExercisesForPatient(
        hospitalId: _hospitalId,
        patientId: widget.user.uid,
      ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _kPrimaryTeal));
        }

        final exercises = snapshot.data ?? [];
        final audioExercises = exercises.where((e) => e.referenceAudioUrl != null && e.referenceAudioUrl!.isNotEmpty).toList();

        if (audioExercises.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24.0),
              child: Text('No doctor reference audio guides available.', style: TextStyle(color: Colors.grey)),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: audioExercises.length,
          itemBuilder: (context, index) {
            final ex = audioExercises[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 1,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: _kLightTeal,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.audiotrack_rounded, color: _kPrimaryTeal, size: 20),
                ),
                title: Text(ex.exerciseName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Doctor Reference Audio Guide', style: TextStyle(fontSize: 12, color: Colors.grey)),
                trailing: IconButton(
                  icon: const Icon(Icons.play_circle_fill_rounded, color: _kCompletedGreen, size: 36),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await _audioService.playAudio(ex.referenceAudioUrl!);
                    if (!ok && mounted) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Audio is unavailable or link expired. Please ask your doctor to re-record.'),
                          backgroundColor: _kWarningOrange,
                        ),
                      );
                    }
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// SCREEN 3: EXERCISE DETAIL (Full Date View & Calendar Breakdown)
// =========================================================================

class _ExerciseDetailScreen extends StatefulWidget {
  final ExerciseModel exercise;
  final UserModel patientUser;
  final String hospitalId;
  final FirestoreService firestoreService;
  final AudioService audioService;
  final DateTime initialDate;
  final Future<bool> Function(int sessionNum, Map<String, dynamic>? verifyResult, String? recUrl) onSessionCompleted;

  const _ExerciseDetailScreen({
    required this.exercise,
    required this.patientUser,
    required this.hospitalId,
    required this.firestoreService,
    required this.audioService,
    required this.initialDate,
    required this.onSessionCompleted,
  });

  @override
  State<_ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<_ExerciseDetailScreen> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
  }

  List<DateTime> _generateDateRange() {
    final start = widget.exercise.startDate ?? DateTime.now().subtract(const Duration(days: 3));
    final end = widget.exercise.endDate ?? DateTime.now().add(const Duration(days: 10));

    final list = <DateTime>[];
    var current = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);

    while (!current.isAfter(last)) {
      list.add(current);
      current = current.add(const Duration(days: 1));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final dates = _generateDateRange();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFD),
      appBar: AppBar(
        backgroundColor: _kPrimaryTeal,
        foregroundColor: Colors.white,
        title: const Text('Exercise Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: StreamBuilder<List<ExerciseCompletionModel>>(
        stream: widget.firestoreService.streamAllCompletionsForPatient(
          hospitalId: widget.hospitalId,
          patientId: widget.patientUser.uid,
        ),
        builder: (context, snapshot) {
          final completions = snapshot.data ?? [];
          final selectedDateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
          final completionsOnSelectedDate = completions.where(
            (c) => c.exerciseId == widget.exercise.exerciseId && c.dateString == selectedDateStr,
          ).toList();

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Exercise Header Card
                Card(
                  elevation: 1,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                color: _kLightTeal,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.graphic_eq_rounded, color: _kPrimaryTeal, size: 28),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.exercise.exerciseName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                                  ),
                                  Text(
                                    '${widget.exercise.sessionsPerDay} Sessions/day • ${widget.exercise.repetitionsPerSession} Reps/session',
                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (widget.exercise.description.isNotEmpty) ...[
                          const Divider(height: 20),
                          const Text('Clinical Purpose:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _kPrimaryTeal)),
                          Text(widget.exercise.description, style: const TextStyle(fontSize: 13, color: Colors.black87)),
                        ],
                        if (widget.exercise.referenceAudioUrl != null && widget.exercise.referenceAudioUrl!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await widget.audioService.playAudio(widget.exercise.referenceAudioUrl!);
                              if (!ok && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Audio reference is unavailable.')),
                                );
                              }
                            },
                            icon: const Icon(Icons.play_circle_fill_rounded, color: _kCompletedGreen),
                            label: const Text('Listen to Reference Audio'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _kPrimaryTeal,
                              side: const BorderSide(color: _kPrimaryTeal),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Date Selector Calendar Bar (Horizontal)
                const Text('Select Date', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _kPrimaryTeal)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 70,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: dates.length,
                    itemBuilder: (context, index) {
                      final d = dates[index];
                      final dStr = DateFormat('yyyy-MM-dd').format(d);
                      final isSelected = dStr == selectedDateStr;
                      final isToday = dStr == todayStr;

                      final exCompsForD = completions.where((c) => c.exerciseId == widget.exercise.exerciseId && c.dateString == dStr).toList();
                      final isCompletedDate = exCompsForD.length >= widget.exercise.sessionsPerDay;
                      final isPartialDate = exCompsForD.isNotEmpty && exCompsForD.length < widget.exercise.sessionsPerDay;
                      final isPastDate = _isPastDay(d);

                      Color borderColor = Colors.grey.shade300;
                      Color statusDotColor = Colors.transparent;

                      if (isCompletedDate) {
                        statusDotColor = _kCompletedGreen;
                        if (!isSelected) borderColor = _kCompletedGreen;
                      } else if (isPartialDate) {
                        statusDotColor = _kWarningOrange;
                        if (!isSelected) borderColor = _kWarningOrange;
                      } else if (isPastDate) {
                        statusDotColor = _kMissedRed;
                      }

                      if (isSelected) borderColor = _kPrimaryTeal;

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedDate = d;
                          });
                        },
                        child: Container(
                          width: 56,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? _kPrimaryTeal : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor, width: isSelected ? 2 : 1),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                DateFormat('EEE').format(d),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: isSelected ? Colors.white70 : Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? Colors.white : Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (statusDotColor != Colors.transparent)
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: isSelected ? Colors.white : statusDotColor,
                                    shape: BoxShape.circle,
                                  ),
                                )
                              else if (isToday)
                                const Text('Today', style: TextStyle(fontSize: 8, color: _kPrimaryTeal, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 20),

                // Sessions Breakdown Title
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sessions for ${DateFormat('MMM dd, yyyy').format(_selectedDate)}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: _kPrimaryTeal),
                    ),
                    Text(
                      '${completionsOnSelectedDate.length}/${widget.exercise.sessionsPerDay} Done',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: _kCompletedGreen),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Sessions List (Timeline / Cards)
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: widget.exercise.sessionsPerDay,
                  itemBuilder: (context, sIndex) {
                    final sessionNum = sIndex + 1;
                    final isDone = completionsOnSelectedDate.any((c) => c.sessionIndex == sessionNum);
                    final scheduledTimeStr = _getScheduledTime(widget.exercise.reminderTime, sessionNum, widget.exercise.sessionsPerDay);

                    final isFutureDate = _isFutureDay(_selectedDate);
                    final isPastDate = _isPastDay(_selectedDate);

                    String statusText = 'Pending';
                    Color statusColor = _kPendingBlue;

                    if (isDone) {
                      statusText = 'Completed';
                      statusColor = _kCompletedGreen;
                    } else if (isFutureDate) {
                      statusText = 'Upcoming';
                      statusColor = _kPrimaryTeal;
                    } else if (isPastDate) {
                      statusText = 'Missed';
                      statusColor = _kMissedRed;
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 1,
                      color: isDone ? _kCompletedLightGreen : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isDone ? _kCompletedGreen.withAlpha(80) : Colors.grey.shade200,
                        ),
                      ),
                      child: ListTile(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => _SessionDetailScreen(
                                exercise: widget.exercise,
                                sessionIndex: sessionNum,
                                scheduledTimeStr: scheduledTimeStr,
                                patientUser: widget.patientUser,
                                hospitalId: widget.hospitalId,
                                firestoreService: widget.firestoreService,
                                audioService: widget.audioService,
                                targetDate: _selectedDate,
                                isInitiallyCompleted: isDone,
                                onCompleted: (verifyResult, recUrl) async {
                                  await widget.onSessionCompleted(sessionNum, verifyResult, recUrl);
                                },
                              ),
                            ),
                          );
                        },
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: isDone ? _kCompletedGreen : (isFutureDate ? _kLightTeal : (isPastDate ? _kMissedLightRed : _kLightTeal)),
                          child: Icon(
                            isDone
                                ? Icons.check_rounded
                                : (isFutureDate ? Icons.lock_clock_rounded : (isPastDate ? Icons.error_outline_rounded : Icons.play_arrow_rounded)),
                            size: 16,
                            color: isDone ? Colors.white : (isPastDate ? _kMissedRed : _kPrimaryTeal),
                          ),
                        ),
                        title: Text('Session $sessionNum • $scheduledTimeStr', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text(
                          statusText,
                          style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w500),
                        ),
                        trailing: Icon(
                          isDone ? Icons.check_circle_rounded : Icons.play_circle_fill_rounded,
                          color: statusColor,
                          size: 28,
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 16),

                // Info banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _kLightTeal,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded, color: _kPrimaryTeal, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _isSameDay(_selectedDate, DateTime.now())
                              ? 'Please record practice voice and complete verification for best results.'
                              : (_isFutureDay(_selectedDate)
                                  ? 'This is a future date. Sessions can only be completed on the scheduled date.'
                                  : 'This is a past date. Viewing historical session details.'),
                          style: const TextStyle(fontSize: 12, color: _kPrimaryTeal, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// =========================================================================
// SCREEN 4: SESSION DETAIL SCREEN (Voice Record, AI Verify & Mark Complete)
// =========================================================================

class _SessionDetailScreen extends StatefulWidget {
  final ExerciseModel exercise;
  final int sessionIndex;
  final String scheduledTimeStr;
  final UserModel patientUser;
  final String hospitalId;
  final FirestoreService firestoreService;
  final AudioService audioService;
  final DateTime targetDate;
  final bool isInitiallyCompleted;
  final Future<void> Function(Map<String, dynamic>? verificationResult, String? recordingUrl) onCompleted;

  const _SessionDetailScreen({
    required this.exercise,
    required this.sessionIndex,
    required this.scheduledTimeStr,
    required this.patientUser,
    required this.hospitalId,
    required this.firestoreService,
    required this.audioService,
    required this.targetDate,
    required this.isInitiallyCompleted,
    required this.onCompleted,
  });

  @override
  State<_SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<_SessionDetailScreen> {
  late bool _isCompleted;
  bool _isSubmitting = false;

  bool _isRecordingPractice = false;
  String? _practicePath;
  Uint8List? _practiceBytes;
  bool _isPlayingPractice = false;

  bool _isVerifying = false;
  Map<String, dynamic>? _verificationResult;
  String? _verificationError;
  String? _uploadedPatientRecordingUrl;

  @override
  void initState() {
    super.initState();
    _isCompleted = widget.isInitiallyCompleted;
  }

  bool get _isToday => _isSameDay(widget.targetDate, DateTime.now());
  bool get _isFuture => _isFutureDay(widget.targetDate);

  bool get _hasVerifiedSuccess {
    return _verificationResult != null &&
        _verificationResult!['success'] == true &&
        _verificationResult!['accepted'] == true;
  }

  Future<void> _togglePracticeRecording() async {
    if (_isRecordingPractice) {
      final path = await widget.audioService.stopRecording();
      final bytes = widget.audioService.currentRecordingBytes;
      setState(() {
        _isRecordingPractice = false;
        _practicePath = path;
        _practiceBytes = bytes;
        _verificationResult = null; // Reset verification on new recording
        _verificationError = null;
      });
    } else {
      final success = await widget.audioService.startRecording();
      if (success) {
        setState(() {
          _isRecordingPractice = true;
          _practicePath = null;
          _practiceBytes = null;
          _verificationResult = null;
          _verificationError = null;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to access microphone.')),
        );
      }
    }
  }

  Future<void> _togglePracticePlayback() async {
    if (_practicePath == null && _practiceBytes == null) return;

    if (_isPlayingPractice) {
      await widget.audioService.stopPlayback();
      setState(() {
        _isPlayingPractice = false;
      });
    } else {
      String playSource = _practicePath ?? '';
      if (_practiceBytes != null && _practiceBytes!.isNotEmpty) {
        playSource = 'data:audio/webm;base64,${base64Encode(_practiceBytes!)}';
      }
      final ok = await widget.audioService.playAudio(playSource);
      setState(() {
        _isPlayingPractice = ok;
      });
    }
  }

  Future<void> _verifyVoiceAttempt() async {
    if (_practicePath == null && _practiceBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please record your voice attempt first.')),
      );
      return;
    }

    setState(() {
      _isVerifying = true;
      _verificationError = null;
    });

    try {
      // 1. Upload patient recording to Firebase Storage
      final patientUpload = await widget.firestoreService.uploadReferenceAudio(
        hospitalId: widget.hospitalId,
        patientId: widget.patientUser.uid,
        filePath: _practicePath ?? '',
        audioBytes: _practiceBytes,
      );
      final patientUrl = patientUpload.downloadUrl;
      _uploadedPatientRecordingUrl = patientUrl;

      // 2. Retrieve doctor reference features
      Map<String, dynamic>? refFeatures = widget.exercise.referenceFeatures;

      // On-the-fly extraction if referenceFeatures not pre-computed on exercise
      if (refFeatures == null && widget.exercise.referenceAudioUrl != null && widget.exercise.referenceAudioUrl!.isNotEmpty) {
        debugPrint('[PatientVerification] Reference features missing on exercise, extracting on-the-fly...');
        final voiceEngine = VoiceEngineService();
        refFeatures = await voiceEngine.extractFeatures(audioUrl: widget.exercise.referenceAudioUrl!);
      }

      if (refFeatures == null) {
        throw Exception('Doctor reference features not available for this exercise. Please contact your doctor.');
      }

      // 3. Call POST /verify-exercise
      final voiceEngine = VoiceEngineService();
      final verifyRes = await voiceEngine.verifyExercise(
        referenceFeatures: refFeatures,
        patientAudioBytes: _practiceBytes,
        patientAudioPath: _practicePath,
        patientAudioUrl: patientUrl,
      );

      setState(() {
        _verificationResult = verifyRes;
        _isVerifying = false;
      });

      if (!mounted) return;
      final accepted = verifyRes['accepted'] == true;
      final sim = (verifyRes['overall_similarity'] as num?)?.toDouble() ?? 0.0;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accepted
              ? 'Voice verification accepted! Similarity: ${sim.toStringAsFixed(1)}%'
              : 'Voice verification score (${sim.toStringAsFixed(1)}%) below target threshold. Please retry.'),
          backgroundColor: accepted ? _kCompletedGreen : _kWarningOrange,
        ),
      );
    } catch (e) {
      debugPrint('[PatientVerification] Verification error: $e');
      if (!mounted) return;
      setState(() {
        _verificationError = e.toString().replaceFirst('Exception: ', '');
        _isVerifying = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification error: $_verificationError'),
          backgroundColor: _kMissedRed,
        ),
      );
    }
  }

  Future<void> _handleMarkCompleted() async {
    if (_isCompleted || _isSubmitting || !_isToday) return;

    if (!_hasVerifiedSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please record practice voice and pass AI verification before completing.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.onCompleted(_verificationResult, _uploadedPatientRecordingUrl);
      if (!mounted) return;
      setState(() {
        _isCompleted = true;
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Session ${widget.sessionIndex} completed and verified!'),
          backgroundColor: _kCompletedGreen,
        ),
      );
    } catch (e) {
      debugPrint('[SessionDetail] Mark completed error: $e');
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save completion: $e'),
          backgroundColor: _kMissedRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String statusTitle = 'Pending Session';
    String statusSubtitle = 'Scheduled Time: ${widget.scheduledTimeStr}';
    Color statusColor = _kPendingBlue;
    Color statusBgColor = _kPendingLightBlue;
    IconData statusIcon = Icons.schedule_rounded;

    if (_isCompleted) {
      statusTitle = 'Completed Session';
      statusSubtitle = 'Well done! You completed Session ${widget.sessionIndex}.';
      statusColor = _kCompletedGreen;
      statusBgColor = _kCompletedLightGreen;
      statusIcon = Icons.check_circle_rounded;
    } else if (_isFuture) {
      statusTitle = 'Upcoming Session';
      statusSubtitle = 'Scheduled for ${DateFormat('MMM dd, yyyy').format(widget.targetDate)} • ${widget.scheduledTimeStr}';
      statusColor = _kPrimaryTeal;
      statusBgColor = _kLightTeal;
      statusIcon = Icons.lock_clock_rounded;
    } else if (!_isToday) {
      statusTitle = 'Missed Session';
      statusSubtitle = 'Scheduled for ${DateFormat('MMM dd, yyyy').format(widget.targetDate)}';
      statusColor = _kMissedRed;
      statusBgColor = _kMissedLightRed;
      statusIcon = Icons.error_outline_rounded;
    }

    String buttonText = 'Mark as Completed';
    if (_isCompleted) {
      buttonText = 'Session Completed';
    } else if (_isFuture) {
      buttonText = 'Available on ${DateFormat('MMM dd').format(widget.targetDate)}';
    } else if (!_isToday) {
      buttonText = 'Past Session (Expired)';
    } else if (!_hasVerifiedSuccess) {
      buttonText = 'Record & Verify Voice First';
    }

    final bool canComplete = !_isCompleted && _isToday && !_isSubmitting && _hasVerifiedSuccess;

    return Scaffold(
      backgroundColor: const Color(0xFFF7FBFD),
      appBar: AppBar(
        backgroundColor: _kPrimaryTeal,
        foregroundColor: Colors.white,
        title: Text('Session ${widget.sessionIndex}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            Card(
              elevation: 1,
              color: statusBgColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: statusColor),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(statusIcon, size: 54, color: statusColor),
                    const SizedBox(height: 10),
                    Text(
                      statusTitle,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      statusSubtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Reference Audio Player Card
            Card(
              elevation: 1,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Doctor Reference Audio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _kPrimaryTeal)),
                    const SizedBox(height: 12),
                    if (widget.exercise.referenceAudioUrl != null && widget.exercise.referenceAudioUrl!.isNotEmpty) ...[
                      Row(
                        children: [
                          IconButton.filled(
                            onPressed: () async {
                              final ok = await widget.audioService.playAudio(widget.exercise.referenceAudioUrl!);
                              if (!ok && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Audio reference is unavailable.')),
                                );
                              }
                            },
                            icon: const Icon(Icons.play_arrow_rounded, size: 28),
                            style: IconButton.styleFrom(backgroundColor: _kPrimaryTeal, foregroundColor: Colors.white),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Listen to Doctor Guide', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text('Tap to play voice reference', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const Text('No audio reference attached by doctor.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Step-by-Step Instructions Card
            Card(
              elevation: 1,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Instructions & Steps', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _kPrimaryTeal)),
                    const Divider(height: 20),
                    Text(
                      widget.exercise.instructions.isNotEmpty ? widget.exercise.instructions : 'Perform as instructed by doctor.',
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                    if (widget.exercise.precautions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Clinical Precautions:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: _kWarningOrange)),
                      Text(widget.exercise.precautions, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Patient Voice Recording & AI Verification Section
            if (!_isCompleted && _isToday) ...[
              Card(
                elevation: 1,
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Patient Voice Practice & AI Verification', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _kPrimaryTeal)),
                      const SizedBox(height: 4),
                      const Text('Record your voice attempt to verify pitch and acoustic match with the doctor reference.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      const Divider(height: 20),

                      // Record / Stop Buttons
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _isVerifying ? null : _togglePracticeRecording,
                              icon: Icon(_isRecordingPractice ? Icons.stop_rounded : Icons.mic_rounded),
                              label: Text(_isRecordingPractice ? 'Stop Recording' : 'Record Practice Voice'),
                              style: FilledButton.styleFrom(
                                backgroundColor: _isRecordingPractice ? Colors.red : _kPrimaryTeal,
                              ),
                            ),
                          ),
                          if (_practicePath != null || _practiceBytes != null) ...[
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              onPressed: _togglePracticePlayback,
                              icon: Icon(_isPlayingPractice ? Icons.stop_rounded : Icons.play_arrow_rounded),
                              color: _kPrimaryTeal,
                            ),
                          ],
                        ],
                      ),

                      if (_practicePath != null || _practiceBytes != null) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _isVerifying ? null : _verifyVoiceAttempt,
                            icon: _isVerifying
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _kPrimaryTeal))
                                : const Icon(Icons.psychology_rounded, color: _kPrimaryTeal),
                            label: Text(_isVerifying ? 'Analyzing Voice with AI Engine...' : 'Verify Voice Exercise with AI'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _kPrimaryTeal,
                              side: const BorderSide(color: _kPrimaryTeal, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],

                      // AI Verification Result Display Card
                      if (_verificationResult != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _hasVerifiedSuccess ? _kCompletedLightGreen : _kWarningLightOrange,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _hasVerifiedSuccess ? _kCompletedGreen : _kWarningOrange),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _hasVerifiedSuccess ? Icons.verified_rounded : Icons.warning_amber_rounded,
                                    color: _hasVerifiedSuccess ? _kCompletedGreen : _kWarningOrange,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _hasVerifiedSuccess ? 'AI Verification Passed (Accepted)' : 'Voice Match Below Target (Retry)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: _hasVerifiedSuccess ? _kCompletedGreen : _kWarningOrange,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${((_verificationResult!['overall_similarity'] as num?)?.toDouble() ?? 0.0).toStringAsFixed(1)}%',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: _hasVerifiedSuccess ? _kCompletedGreen : _kWarningOrange,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_verificationResult!['message'] != null)
                                Text(
                                  _verificationResult!['message'].toString(),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              if (_verificationResult!['feedback'] != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _verificationResult!['feedback'] is List
                                      ? (_verificationResult!['feedback'] as List).join('\n• ')
                                      : _verificationResult!['feedback'].toString(),
                                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Mark as Completed Button
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: canComplete ? _handleMarkCompleted : null,
                icon: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Icon(
                        _isCompleted
                            ? Icons.check_circle_rounded
                            : (_isFuture ? Icons.lock_clock_rounded : (_isToday ? Icons.check_rounded : Icons.history_rounded)),
                      ),
                label: Text(
                  buttonText,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: canComplete ? _kCompletedGreen : Colors.grey,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Helper function to compute scheduled session time strings
String _getScheduledTime(String reminderTimeStr, int sessionIndex, int totalSessions) {
  try {
    DateTime baseTime;
    try {
      final parsed = DateFormat('hh:mm a').parse(reminderTimeStr);
      baseTime = DateTime(2026, 1, 1, parsed.hour, parsed.minute);
    } catch (_) {
      baseTime = DateTime(2026, 1, 1, 9, 0); // Default 9:00 AM
    }

    int offsetHours = 0;
    if (totalSessions > 1) {
      if (sessionIndex == 1) {
        offsetHours = 0;
      } else if (sessionIndex == 2) {
        offsetHours = 5;
      } else if (sessionIndex == 3) {
        offsetHours = 10;
      } else {
        offsetHours = (sessionIndex - 1) * 3;
      }
    }

    final start = baseTime.add(Duration(hours: offsetHours));
    final end = start.add(const Duration(minutes: 5));
    return '${DateFormat('h:mm a').format(start)} - ${DateFormat('h:mm a').format(end)}';
  } catch (_) {
    return 'Session $sessionIndex';
  }
}

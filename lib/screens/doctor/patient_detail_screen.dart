import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import '../../models/user_model.dart';
import '../../models/exercise_model.dart';
import '../../models/exercise_completion_model.dart';
import '../../services/firestore_service.dart';
import '../../services/audio_service.dart';
import '../../services/voice_engine_service.dart';

class PatientDetailScreen extends StatefulWidget {
  final UserModel patient;
  final UserModel doctor;
  final String hospitalId;
  final FirestoreService firestoreService;

  const PatientDetailScreen({
    super.key,
    required this.patient,
    required this.doctor,
    required this.hospitalId,
    required this.firestoreService,
  });

  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final AudioService _audioService = AudioService();

  // --- Assign Exercise Form Controllers & State ---
  final _assignFormKey = GlobalKey<FormState>();
  final _exerciseNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _precautionsController = TextEditingController();
  final _doctorNotesController = TextEditingController();

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now().add(const Duration(days: 14));
  int _sessionsPerDay = 3;
  int _repetitionsPerSession = 5;
  final TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);

  bool _isRecordingAudio = false;
  bool _isPlayingAudio = false;
  String? _recordedAudioPath;
  Uint8List? _recordedAudioBytes;
  bool _isSubmittingPrescription = false;

  // --- Patient Medical Info Edit State ---
  final _diagnosisController = TextEditingController();
  final _symptomsController = TextEditingController();
  final _medicalNotesController = TextEditingController();
  final _treatmentNotesController = TextEditingController();
  final _ageController = TextEditingController();
  final _dobController = TextEditingController();
  bool _isEditingMedicalInfo = false;
  bool _isSavingMedicalInfo = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    _diagnosisController.text = widget.patient.clinicalDiagnosis ?? '';
    _symptomsController.text = widget.patient.symptoms ?? '';
    _medicalNotesController.text = widget.patient.medicalNotes ?? '';
    _treatmentNotesController.text = widget.patient.treatmentNotes ?? '';
    _ageController.text = widget.patient.age?.toString() ?? '';
    _dobController.text = widget.patient.dateOfBirth ?? '';
  }

  @override
  void dispose() {
    _tabController.dispose();
    _audioService.dispose();
    _exerciseNameController.dispose();
    _descriptionController.dispose();
    _instructionsController.dispose();
    _precautionsController.dispose();
    _doctorNotesController.dispose();
    _diagnosisController.dispose();
    _symptomsController.dispose();
    _medicalNotesController.dispose();
    _treatmentNotesController.dispose();
    _ageController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  int get _calculatedDurationDays => _endDate.difference(_startDate).inDays + 1;
  int get _calculatedTotalRepsPerDay => _sessionsPerDay * _repetitionsPerSession;

  Future<void> _selectStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 14));
        }
      });
    }
  }

  Future<void> _selectEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: _startDate.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
    }
  }

  Future<void> _toggleAudioRecording() async {
    if (_isRecordingAudio) {
      final path = await _audioService.stopRecording();
      final recordedBytes = _audioService.currentRecordingBytes;
      setState(() {
        _isRecordingAudio = false;
        _recordedAudioPath = path;
        _recordedAudioBytes = recordedBytes;
      });
    } else {
      final success = await _audioService.startRecording();
      if (success) {
        setState(() {
          _isRecordingAudio = true;
          _recordedAudioPath = null;
          _recordedAudioBytes = null;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to access microphone. Please check permissions.')),
        );
      }
    }
  }

  Future<void> _toggleAudioPlayback() async {
    if (_recordedAudioPath == null && _recordedAudioBytes == null) return;

    if (_isPlayingAudio) {
      await _audioService.stopPlayback();
      setState(() {
        _isPlayingAudio = false;
      });
    } else {
      String playSource = _recordedAudioPath ?? '';

      if (_recordedAudioBytes != null && _recordedAudioBytes!.isNotEmpty) {
        final base64Str = base64Encode(_recordedAudioBytes!);
        final mimeType = detectMimeType(_recordedAudioPath, _recordedAudioBytes);
        playSource = 'data:$mimeType;base64,$base64Str';
      }

      final success = await _audioService.playAudio(playSource);
      setState(() {
        _isPlayingAudio = success;
      });
    }
  }

  Future<void> _pickAudioFile() async {
    try {
      final dynamic result = await FilePickerPlatform.instance.pickFiles(
        type: FileType.audio,
      );
      if (result != null) {
        final List files = (result.files is List) ? result.files : [];
        if (files.isNotEmpty) {
          final dynamic pickedFile = files.first;
          final String name = pickedFile.name;
          final String? path = pickedFile.path;
          final Uint8List? bytes = pickedFile.bytes;

          debugPrint('[FilePicker] Picked audio file: $name (${bytes?.length ?? 0} bytes)');

          setState(() {
            _recordedAudioPath = path ?? name;
            _recordedAudioBytes = bytes;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Audio file attached: $name'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[FilePicker] Error picking audio file: $e');
    }
  }

  Future<void> _savePrescription() async {
    if (!_assignFormKey.currentState!.validate()) return;
    final formattedReminder = _reminderTime.format(context);

    setState(() {
      _isSubmittingPrescription = true;
    });

    try {
      String? audioUrl;
      String? audioStoragePath;
      Map<String, dynamic>? referenceFeatures;
      String? schemaVersion;

      if (_recordedAudioPath != null || _recordedAudioBytes != null) {
        final audioUpload = await widget.firestoreService.uploadReferenceAudio(
          hospitalId: widget.hospitalId,
          patientId: widget.patient.uid,
          filePath: _recordedAudioPath ?? '',
          audioBytes: _recordedAudioBytes,
        );
        audioUrl = audioUpload.downloadUrl;
        audioStoragePath = audioUpload.storagePath;

        if (audioUrl.isNotEmpty) {
          try {
            final voiceEngine = VoiceEngineService();
            final featureResult = await voiceEngine.extractFeatures(
              audioBytes: _recordedAudioBytes,
              filePath: _recordedAudioPath,
              audioUrl: audioUrl,
            );
            referenceFeatures = featureResult;
            schemaVersion = featureResult['schema_version']?.toString() ?? '1.1';
            debugPrint('[DoctorPrescription] AI Voice feature extraction succeeded!');
          } catch (featErr) {
            debugPrint('[DoctorPrescription] Feature extraction error: $featErr');
            if (!mounted) return;
            setState(() {
              _isSubmittingPrescription = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Audio uploaded, but AI feature extraction failed: ${featErr.toString().replaceFirst("Exception: ", "")}. Please ensure recording contains clear voice.'),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 6),
              ),
            );
            return; // Don't create exercise without valid voice reference features
          }
        }
      }

      final newExercise = ExerciseModel(
        exerciseId: '',
        patientId: widget.patient.uid,
        doctorId: widget.doctor.uid,
        hospitalId: widget.hospitalId,
        exerciseName: _exerciseNameController.text.trim(),
        description: _descriptionController.text.trim(),
        instructions: _instructionsController.text.trim(),
        precautions: _precautionsController.text.trim(),
        frequency: 'Daily',
        reminderTime: formattedReminder,
        status: 'active',
        sessionsPerDay: _sessionsPerDay,
        repetitionsPerSession: _repetitionsPerSession,
        doctorNotes: _doctorNotesController.text.trim(),
        referenceAudioUrl: audioUrl,
        referenceAudioStoragePath: audioStoragePath,
        referenceFeatures: referenceFeatures,
        referenceFeatureSchemaVersion: schemaVersion,
        startDate: _startDate,
        endDate: _endDate,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await widget.firestoreService.addExerciseToPatient(
        hospitalId: widget.hospitalId,
        patientId: widget.patient.uid,
        exercise: newExercise,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Exercise prescribed successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      // Reset Form
      _exerciseNameController.clear();
      _descriptionController.clear();
      _instructionsController.clear();
      _precautionsController.clear();
      _doctorNotesController.clear();
      _recordedAudioPath = null;
      _audioService.deleteCurrentRecording();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to assign exercise: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmittingPrescription = false;
        });
      }
    }
  }

  Future<void> _saveMedicalInfo() async {
    setState(() {
      _isSavingMedicalInfo = true;
    });

    try {
      final parsedAge = int.tryParse(_ageController.text.trim());

      await widget.firestoreService.updatePatientMedicalInfo(
        hospitalId: widget.hospitalId,
        patientId: widget.patient.uid,
        clinicalDiagnosis: _diagnosisController.text.trim(),
        symptoms: _symptomsController.text.trim(),
        medicalNotes: _medicalNotesController.text.trim(),
        treatmentNotes: _treatmentNotesController.text.trim(),
        age: parsedAge,
        dateOfBirth: _dobController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Patient clinical profile updated!'), backgroundColor: Colors.green),
      );

      setState(() {
        _isEditingMedicalInfo = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update medical info: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSavingMedicalInfo = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.patient.displayName.isNotEmpty ? widget.patient.displayName : 'Patient Workspace',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              'Patient ID: ${widget.patient.uid} • ${widget.patient.gender ?? "Voice User"}',
              style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.assignment_add, size: 20), text: 'Assign Exercise'),
            Tab(icon: Icon(Icons.analytics_outlined, size: 20), text: 'History'),
            Tab(icon: Icon(Icons.person_outline, size: 20), text: 'Patient Profile'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildAssignExerciseTab(),
            _buildHistoryTab(),
            _buildPatientProfileTab(),
          ],
        ),
      ),
    );
  }

  // --- TAB 1: ASSIGN EXERCISE ---

  Widget _buildAssignExerciseTab() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _assignFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Quick Preset Pickers
            Card(
              color: colorScheme.surfaceContainerHigh,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Quick Preset Exercises:', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Humming Technique'),
                          onPressed: () {
                            _exerciseNameController.text = 'Humming Technique';
                            _descriptionController.text = 'Resonance exercise to lower pitch strain.';
                            _instructionsController.text = 'Hum gently at comfortable pitch for 5 seconds. Focus on facial vibration.';
                          },
                        ),
                        ActionChip(
                          label: const Text('Half-Swallow Boom'),
                          onPressed: () {
                            _exerciseNameController.text = 'Half-Swallow Boom';
                            _descriptionController.text = 'Lowers laryngeal position during phonation.';
                            _instructionsController.text = 'Initiate swallow, stop halfway, and speak "BOOM" in a deep resonant voice.';
                          },
                        ),
                        ActionChip(
                          label: const Text('Head Turn Phonation'),
                          onPressed: () {
                            _exerciseNameController.text = 'Head Turn Phonation';
                            _descriptionController.text = 'Assists vocal cord closure during chest register.';
                            _instructionsController.text = 'Turn head to left/right shoulder and produce deep vowel "AH".';
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Section A: Exercise Information
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.description_outlined, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('A. Exercise Information', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(height: 20),

                    TextFormField(
                      controller: _exerciseNameController,
                      decoration: const InputDecoration(
                        labelText: 'Exercise Title *',
                        hintText: 'e.g. Humming & Yawn-Sigh Technique',
                        prefixIcon: Icon(Icons.record_voice_over),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please enter exercise title.' : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Purpose & Description *',
                        hintText: 'Describe clinical purpose (e.g. Lowers vocal pitch strain)',
                        prefixIcon: Icon(Icons.center_focus_strong),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please enter exercise description.' : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _instructionsController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Step-by-Step Patient Instructions *',
                        hintText: '1. Inhale deeply\n2. Begin humming on deep pitch\n3. Repeat for 5 seconds',
                        prefixIcon: Icon(Icons.format_list_numbered),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'Please enter patient instructions.' : null,
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _precautionsController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Clinical Precautions & Notes',
                        hintText: 'e.g. Stop immediately if vocal fatigue or throat pain occurs.',
                        prefixIcon: Icon(Icons.warning_amber_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Section B: Reference Audio Recording
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.mic_outlined, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('B. Doctor Reference Audio Recording', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Text(
                      'Record or attach a reference audio guide for the patient to listen and imitate.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Divider(height: 20),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          if (_isRecordingAudio) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.fiber_manual_record, color: Colors.red, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Recording Reference Voice... (${_audioService.recordingDurationSeconds}s)',
                                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ] else if (_recordedAudioPath != null || _recordedAudioBytes != null) ...[
                            Row(
                              children: [
                                const Icon(Icons.audiotrack, color: Colors.green),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Reference Audio Attached: ${_recordedAudioPath ?? "File Attached"}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(_isPlayingAudio ? Icons.stop : Icons.play_arrow),
                                  onPressed: _toggleAudioPlayback,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () {
                                    setState(() {
                                      _recordedAudioPath = null;
                                      _recordedAudioBytes = null;
                                    });
                                    _audioService.deleteCurrentRecording();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],

                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _toggleAudioRecording,
                                icon: Icon(_isRecordingAudio ? Icons.stop : Icons.mic),
                                label: Text(_isRecordingAudio ? 'Stop Recording' : 'Record Reference Audio'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: _isRecordingAudio ? Colors.red : colorScheme.primary,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _pickAudioFile,
                                icon: const Icon(Icons.upload_file),
                                label: const Text('Upload File'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  final ok = await _audioService.playSampleSound();
                                  if (!ok && mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(content: Text('Test audio failed. Please check browser speaker volume.')),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.volume_up, size: 16),
                                label: const Text('Test Speaker'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Section C: Exercise Schedule
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.calendar_month_outlined, color: colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('C. Exercise Schedule & Frequency', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _selectStartDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(labelText: 'Start Date *', prefixIcon: Icon(Icons.event)),
                              child: Text(DateFormat('MMM d, yyyy').format(_startDate)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _selectEndDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(labelText: 'End Date *', prefixIcon: Icon(Icons.event_available)),
                              child: Text(DateFormat('MMM d, yyyy').format(_endDate)),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer.withAlpha(120),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Total Program Duration: $_calculatedDurationDays days',
                        style: TextStyle(fontWeight: FontWeight.bold, color: colorScheme.onPrimaryContainer),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Sessions per Day', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline),
                                    onPressed: _sessionsPerDay > 1 ? () => setState(() => _sessionsPerDay--) : null,
                                  ),
                                  Text('$_sessionsPerDay', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: () => setState(() => _sessionsPerDay++),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Reps per Session', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline),
                                    onPressed: _repetitionsPerSession > 1 ? () => setState(() => _repetitionsPerSession--) : null,
                                  ),
                                  Text('$_repetitionsPerSession', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: () => setState(() => _repetitionsPerSession++),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline, color: Colors.green.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Target Total: $_calculatedTotalRepsPerDay repetitions per day ($_sessionsPerDay sessions × $_repetitionsPerSession reps)',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextFormField(
                      controller: _doctorNotesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Doctor Additional Clinical Notes',
                        hintText: 'e.g. Practice in front of mirror for laryngeal posture.',
                        prefixIcon: Icon(Icons.note_alt_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Section D: Save Prescription Button
            FilledButton.icon(
              onPressed: _isSubmittingPrescription ? null : _savePrescription,
              icon: _isSubmittingPrescription
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.assignment_turned_in),
              label: Text(_isSubmittingPrescription ? 'Saving Prescription...' : 'Assign Exercise & Save Prescription'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // --- TAB 2: HISTORY ---

  Widget _buildHistoryTab() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<ExerciseModel>>(
      stream: widget.firestoreService.streamExercisesForPatient(
        hospitalId: widget.hospitalId,
        patientId: widget.patient.uid,
      ),
      builder: (context, exercisesSnap) {
        if (exercisesSnap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final exercises = exercisesSnap.data ?? [];

        return StreamBuilder<List<ExerciseCompletionModel>>(
          stream: widget.firestoreService.streamAllCompletionsForPatient(
            hospitalId: widget.hospitalId,
            patientId: widget.patient.uid,
          ),
          builder: (context, completionsSnap) {
            if (completionsSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final completions = completionsSnap.data ?? [];

            // Calculate Today's Stats
            final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
            final todayCompletions = completions.where((c) => c.dateString == todayStr).toList();

            int totalAssignedSessionsToday = 0;
            for (var ex in exercises) {
              if (ex.isActive) totalAssignedSessionsToday += ex.sessionsPerDay;
            }

            final completedCountToday = todayCompletions.length;
            final missedCountToday = (totalAssignedSessionsToday - completedCountToday).clamp(0, 99);
            final todayCompletionPct = totalAssignedSessionsToday > 0
                ? ((completedCountToday / totalAssignedSessionsToday) * 100).clamp(0.0, 100.0)
                : 0.0;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Daily Report Card
                  Card(
                    color: colorScheme.primaryContainer.withAlpha(120),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Daily Report (${DateFormat('MMM d, yyyy').format(DateTime.now())})', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMetricTile('Assigned', '$totalAssignedSessionsToday', Colors.blue),
                              _buildMetricTile('Completed', '$completedCountToday', Colors.green),
                              _buildMetricTile('Missed', '$missedCountToday', Colors.orange),
                              _buildMetricTile('Score', '${todayCompletionPct.toStringAsFixed(1)}%', colorScheme.primary),
                            ],
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: todayCompletionPct / 100,
                            backgroundColor: Colors.grey.shade200,
                            color: Colors.green,
                            minHeight: 8,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Weekly Summary Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Weekly Completion Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('Total Completed Sessions: ${completions.length}', style: theme.textTheme.bodyMedium),
                          const Divider(height: 16),

                          if (completions.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Center(child: Text('No completed exercise sessions recorded yet.')),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: completions.length > 10 ? 10 : completions.length,
                              itemBuilder: (context, index) {
                                final c = completions[index];
                                return ListTile(
                                  leading: const Icon(Icons.check_circle, color: Colors.green),
                                  title: Text(c.sessionName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('Date: ${c.dateString} • Reps: ${c.repetitionsCompleted}'),
                                  trailing: Text(DateFormat('hh:mm a').format(c.completedAt)),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Exercise-wise History
                  Text('Prescribed Exercises History', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),

                  if (exercises.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Center(child: Text('No exercises prescribed yet for this patient.')),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: exercises.length,
                      itemBuilder: (context, index) {
                        final ex = exercises[index];
                        final exCompletions = completions.where((c) => c.exerciseId == ex.exerciseId).toList();

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ExpansionTile(
                            leading: CircleAvatar(
                              backgroundColor: colorScheme.secondaryContainer,
                              child: Icon(Icons.fitness_center, color: colorScheme.onSecondaryContainer),
                            ),
                            title: Text(ex.exerciseName, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('Sessions: ${ex.sessionsPerDay}/day • Reps: ${ex.repetitionsPerSession} • Total Completed: ${exCompletions.length}'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (ex.description.isNotEmpty) Text('Purpose: ${ex.description}'),
                                    const SizedBox(height: 4),
                                    Text('Instructions: ${ex.instructions}'),
                                    const SizedBox(height: 8),
                                    if (ex.referenceAudioUrl != null && ex.referenceAudioUrl!.isNotEmpty) ...[
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () async {
                                              final messenger = ScaffoldMessenger.of(context);
                                              final ok = await _audioService.playAudio(ex.referenceAudioUrl!);
                                              if (!ok && mounted) {
                                                messenger.showSnackBar(
                                                  const SnackBar(
                                                    content: Text('Audio is unavailable or expired. Please re-record or re-upload.'),
                                                    backgroundColor: Colors.orange,
                                                  ),
                                                );
                                              }
                                            },
                                            icon: const Icon(Icons.play_arrow),
                                            label: const Text('Play Doctor Reference Audio'),
                                          ),
                                          if (ex.referenceFeatures == null)
                                            OutlinedButton.icon(
                                              onPressed: () async {
                                                final messenger = ScaffoldMessenger.of(context);
                                                try {
                                                  messenger.showSnackBar(
                                                    const SnackBar(content: Text('Extracting AI features from reference audio...')),
                                                  );
                                                  final voiceEngine = VoiceEngineService();
                                                  final featResult = await voiceEngine.extractFeatures(audioUrl: ex.referenceAudioUrl!);
                                                  final updatedEx = ex.copyWith(
                                                    referenceFeatures: featResult,
                                                    referenceFeatureSchemaVersion: featResult['schema_version']?.toString() ?? '1.1',
                                                  );
                                                  await widget.firestoreService.updateExercise(
                                                    hospitalId: widget.hospitalId,
                                                    patientId: widget.patient.uid,
                                                    exercise: updatedEx,
                                                  );
                                                  if (mounted) {
                                                    messenger.showSnackBar(
                                                      const SnackBar(
                                                        content: Text('AI Voice features extracted and saved successfully!'),
                                                        backgroundColor: Colors.green,
                                                      ),
                                                    );
                                                  }
                                                } catch (err) {
                                                  if (mounted) {
                                                    messenger.showSnackBar(
                                                      SnackBar(
                                                        content: Text('Feature extraction error: ${err.toString().replaceFirst("Exception: ", "")}'),
                                                        backgroundColor: Colors.red,
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                              icon: const Icon(Icons.psychology_rounded),
                                              label: const Text('Extract AI Voice Features'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: Colors.teal,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMetricTile(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }

  // --- TAB 3: PATIENT PROFILE ---

  Widget _buildPatientProfileTab() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Demographics Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: colorScheme.primaryContainer,
                        child: Icon(Icons.person, size: 32, color: colorScheme.onPrimaryContainer),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.patient.displayName.isNotEmpty ? widget.patient.displayName : 'Patient Account',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(widget.patient.email, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  _buildInfoRow('Age / DOB', '${widget.patient.age ?? "N/A"} years (${widget.patient.dateOfBirth ?? "Not recorded"})'),
                  _buildInfoRow('Gender', widget.patient.gender ?? 'Not specified'),
                  _buildInfoRow('Phone', widget.patient.phoneNumber ?? 'Not specified'),
                  _buildInfoRow('Address', widget.patient.address ?? 'Not specified'),
                  _buildInfoRow('Account Status', widget.patient.isActive ? 'Active' : 'Inactive'),
                  _buildInfoRow('Hospital ID', widget.hospitalId),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Puberphonia Clinical Info Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Puberphonia Clinical Info', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: Icon(_isEditingMedicalInfo ? Icons.close : Icons.edit),
                        onPressed: () {
                          setState(() {
                            _isEditingMedicalInfo = !_isEditingMedicalInfo;
                          });
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 20),

                  if (_isEditingMedicalInfo) ...[
                    TextFormField(
                      controller: _diagnosisController,
                      decoration: const InputDecoration(labelText: 'Clinical Diagnosis', prefixIcon: Icon(Icons.medical_information)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _symptomsController,
                      decoration: const InputDecoration(labelText: 'Symptoms & Voice Strain', prefixIcon: Icon(Icons.record_voice_over)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _medicalNotesController,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Medical History & Laryngeal Notes', prefixIcon: Icon(Icons.history)),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _treatmentNotesController,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Treatment Plan & Clinical Notes', prefixIcon: Icon(Icons.note_alt)),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _isSavingMedicalInfo ? null : _saveMedicalInfo,
                      icon: const Icon(Icons.save),
                      label: const Text('Save Clinical Profile'),
                    ),
                  ] else ...[
                    _buildInfoRow('Clinical Diagnosis', widget.patient.clinicalDiagnosis ?? 'Puberphonia (Mutational Falsetto)'),
                    _buildInfoRow('Symptoms', widget.patient.symptoms ?? 'High pitch vocal strain, pitch breaks, weak resonance'),
                    _buildInfoRow('Medical History', widget.patient.medicalNotes ?? 'No laryngeal pathology detected.'),
                    _buildInfoRow('Treatment Plan', widget.patient.treatmentNotes ?? 'Voice therapy exercises: Humming, Half-Swallow Boom.'),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

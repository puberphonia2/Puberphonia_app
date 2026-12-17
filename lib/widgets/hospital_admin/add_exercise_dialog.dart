import 'package:flutter/material.dart';
import '../../models/exercise_model.dart';
import '../../services/firestore_service.dart';

class AddExerciseDialog extends StatefulWidget {
  final FirestoreService firestoreService;
  final String hospitalId;
  final String patientId;
  final String doctorId;
  final ExerciseModel? exerciseToEdit;

  const AddExerciseDialog({
    super.key,
    required this.firestoreService,
    required this.hospitalId,
    required this.patientId,
    required this.doctorId,
    this.exerciseToEdit,
  });

  @override
  State<AddExerciseDialog> createState() => _AddExerciseDialogState();
}

class _AddExerciseDialogState extends State<AddExerciseDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _instructionsController;
  late TextEditingController _frequencyController;
  late TextEditingController _reminderTimeController;

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.exerciseToEdit != null;

  @override
  void initState() {
    super.initState();
    final e = widget.exerciseToEdit;
    _nameController = TextEditingController(text: e?.exerciseName ?? '');
    _descriptionController = TextEditingController(text: e?.description ?? '');
    _instructionsController = TextEditingController(text: e?.instructions ?? '');
    _frequencyController = TextEditingController(text: e?.frequency ?? 'Daily - 3 times');
    _reminderTimeController = TextEditingController(text: e?.reminderTime ?? '09:00 AM');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _instructionsController.dispose();
    _frequencyController.dispose();
    _reminderTimeController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final exercise = ExerciseModel(
        exerciseId: widget.exerciseToEdit?.exerciseId ?? '',
        patientId: widget.patientId,
        doctorId: widget.doctorId,
        hospitalId: widget.hospitalId,
        exerciseName: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        instructions: _instructionsController.text.trim(),
        frequency: _frequencyController.text.trim(),
        reminderTime: _reminderTimeController.text.trim(),
        status: widget.exerciseToEdit?.status ?? 'active',
        startDate: DateTime.now(),
      );

      if (_isEditing) {
        await widget.firestoreService.updateExercise(
          hospitalId: widget.hospitalId,
          patientId: widget.patientId,
          exercise: exercise,
        );
      } else {
        await widget.firestoreService.addExerciseToPatient(
          hospitalId: widget.hospitalId,
          patientId: widget.patientId,
          exercise: exercise,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 500;

    final dialogWidth = media.size.width > 540 ? 540.0 : media.size.width * 0.92;
    final maxDialogHeight = media.size.height * 0.88;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 16.0 : 20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(_isEditing ? Icons.edit_note_rounded : Icons.fitness_center_rounded, color: colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit Prescribed Exercise' : 'Prescribe Voice Exercise',
                          style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Patient ID: ${widget.patientId}',
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const Divider(height: 16),

              // Form
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_errorMessage != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Preset Dropdown
                        if (!_isEditing) ...[
                          DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                              labelText: 'Preset Exercise Quick Pick',
                              prefixIcon: Icon(Icons.playlist_add_check_rounded),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Sustained "AAAAAA"', child: Text('Sustained "AAAAAA" (Pitch Stability)')),
                              DropdownMenuItem(value: 'Sustained "EEEEE"', child: Text('Sustained "EEEEE" (Resonance Control)')),
                              DropdownMenuItem(value: 'Pitch Gliding (Low to High)', child: Text('Pitch Gliding (Low to High Pitch)')),
                              DropdownMenuItem(value: 'Humming & Resonance', child: Text('Humming & Nasal Resonance Exercise')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _nameController.text = val;
                                  if (val.contains('AAAAAA')) {
                                    _descriptionController.text = 'Sustain the vowel /a/ at comfortable low pitch.';
                                    _instructionsController.text = 'Take a deep diaphragmatic breath, relax shoulders, and sustain "AAAAAA" for 10-15 seconds.';
                                  } else if (val.contains('EEEEE')) {
                                    _descriptionController.text = 'Sustain the vowel /e/ with forward resonance.';
                                    _instructionsController.text = 'Focus on anterior chest and mask resonance while producing steady "EEEEE".';
                                  } else if (val.contains('Gliding')) {
                                    _descriptionController.text = 'Glide smoothly from low pitch to target chest pitch.';
                                    _instructionsController.text = 'Slide pitch smoothly without voice breaks from low to optimal chest register.';
                                  }
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Exercise Name
                        TextFormField(
                          controller: _nameController,
                          enabled: !_isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Exercise Name *',
                            hintText: 'e.g., Sustained "AAAAAA"',
                            prefixIcon: Icon(Icons.record_voice_over_rounded),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Exercise name is required.';
                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        // Description
                        TextFormField(
                          controller: _descriptionController,
                          enabled: !_isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Clinical Description',
                            hintText: 'Short summary of exercise objective',
                            prefixIcon: Icon(Icons.info_outline_rounded),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Instructions
                        TextFormField(
                          controller: _instructionsController,
                          enabled: !_isSubmitting,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Detailed Instructions for Patient',
                            hintText: '1. Inhale deeply\n2. Maintain relaxed posture\n3. Hold vowel for 10s',
                            prefixIcon: Icon(Icons.description_outlined),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Frequency & Reminder
                        if (isCompact) ...[
                          TextFormField(
                            controller: _frequencyController,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              labelText: 'Frequency',
                              hintText: 'e.g., 3x Daily',
                              prefixIcon: Icon(Icons.repeat_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _reminderTimeController,
                            enabled: !_isSubmitting,
                            decoration: const InputDecoration(
                              labelText: 'Reminder Time',
                              hintText: '09:00 AM',
                              prefixIcon: Icon(Icons.alarm_rounded),
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _frequencyController,
                                  enabled: !_isSubmitting,
                                  decoration: const InputDecoration(
                                    labelText: 'Frequency',
                                    hintText: 'e.g., 3x Daily',
                                    prefixIcon: Icon(Icons.repeat_rounded),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _reminderTimeController,
                                  enabled: !_isSubmitting,
                                  decoration: const InputDecoration(
                                    labelText: 'Reminder Time',
                                    hintText: '09:00 AM',
                                    prefixIcon: Icon(Icons.alarm_rounded),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              const Divider(height: 16),

              // Actions (Wrapped)
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton.icon(
                    onPressed: _isSubmitting ? null : _submitForm,
                    icon: _isSubmitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(_isEditing ? Icons.save_rounded : Icons.check_circle_rounded),
                    label: Text(_isEditing ? 'Save Changes' : 'Prescribe Exercise'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

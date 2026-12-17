import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/exercise_model.dart';
import '../../services/firestore_service.dart';
import 'add_exercise_dialog.dart';

class PatientDetailsDialog extends StatefulWidget {
  final UserModel patient;
  final String hospitalId;
  final String currentUserId;
  final List<UserModel> availableDoctors;
  final FirestoreService firestoreService;
  final VoidCallback onEditPatient;
  final VoidCallback onToggleStatus;
  final Function(String? newDoctorUid) onAssignDoctor;

  const PatientDetailsDialog({
    super.key,
    required this.patient,
    required this.hospitalId,
    required this.currentUserId,
    required this.availableDoctors,
    required this.firestoreService,
    required this.onEditPatient,
    required this.onToggleStatus,
    required this.onAssignDoctor,
  });

  @override
  State<PatientDetailsDialog> createState() => _PatientDetailsDialogState();
}

class _PatientDetailsDialogState extends State<PatientDetailsDialog> {
  Future<void> _openAddExerciseDialog({ExerciseModel? exerciseToEdit}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddExerciseDialog(
        firestoreService: widget.firestoreService,
        hospitalId: widget.hospitalId,
        patientId: widget.patient.uid,
        doctorId: widget.patient.assignedDoctorId ?? widget.currentUserId,
        exerciseToEdit: exerciseToEdit,
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            exerciseToEdit != null ? 'Exercise updated.' : 'Voice exercise prescribed successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _deleteExercise(String exerciseId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Exercise'),
        content: const Text('Are you sure you want to remove this voice exercise?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.firestoreService.deleteExercise(
        hospitalId: widget.hospitalId,
        patientId: widget.patient.uid,
        exerciseId: exerciseId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    final dialogWidth = media.size.width > 680 ? 680.0 : media.size.width * 0.92;
    final maxDialogHeight = media.size.height * 0.88;

    final assignedDoctor = widget.availableDoctors.cast<UserModel?>().firstWhere(
          (d) => d?.uid == widget.patient.assignedDoctorId,
          orElse: () => null,
        );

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: isCompact ? 22 : 28,
                    backgroundColor: widget.patient.isActive ? colorScheme.primaryContainer : Colors.grey.shade300,
                    child: Icon(
                      Icons.person_rounded,
                      size: isCompact ? 24 : 32,
                      color: widget.patient.isActive ? colorScheme.onPrimaryContainer : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.patient.displayName.isNotEmpty ? widget.patient.displayName : 'Patient Profile',
                          style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${widget.patient.email} • ${widget.patient.phoneNumber ?? "No Phone"}',
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Chip(
                          label: Text(
                            widget.patient.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 10,
                              color: widget.patient.isActive ? Colors.green.shade800 : Colors.red.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          backgroundColor: widget.patient.isActive ? Colors.green.shade50 : Colors.red.shade50,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                  ),
                ],
              ),

              const Divider(height: 16),

              // Scrollable Body Content
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Assigned Doctor & Profile Card
                      Card(
                        color: colorScheme.surfaceContainerHigh,
                        child: Padding(
                          padding: const EdgeInsets.all(14.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Assigned Primary Doctor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      Text(
                                        assignedDoctor?.displayName ?? 'Unassigned',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: assignedDoctor != null ? colorScheme.primary : Colors.orange.shade800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  PopupMenuButton<String?>(
                                    icon: const Icon(Icons.swap_horiz_rounded),
                                    tooltip: 'Change or Assign Doctor',
                                    onSelected: (newDocUid) {
                                      Navigator.of(context).pop();
                                      widget.onAssignDoctor(newDocUid);
                                    },
                                    itemBuilder: (ctx) => [
                                      const PopupMenuItem<String?>(
                                        value: null,
                                        child: Row(
                                          children: [
                                            Icon(Icons.person_remove_rounded, color: Colors.red, size: 18),
                                            SizedBox(width: 8),
                                            Text('Unassign Doctor', style: TextStyle(color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                      ...widget.availableDoctors.map((doc) => PopupMenuItem<String?>(
                                            value: doc.uid,
                                            child: Text('Assign: ${doc.displayName}'),
                                          )),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              _buildRow(context, 'Gender', widget.patient.gender ?? 'Unspecified'),
                              _buildRow(context, 'Residential Address', widget.patient.address ?? 'Not specified'),
                              _buildRow(context, 'Patient Auth UID', widget.patient.uid),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Exercises Section Header & Prescribe Button
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Text(
                            'Prescribed Exercises',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          FilledButton.icon(
                            onPressed: () => _openAddExerciseDialog(),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Prescribe Exercise'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Exercises Stream List
                      StreamBuilder<List<ExerciseModel>>(
                        stream: widget.firestoreService.streamExercisesForPatient(
                          hospitalId: widget.hospitalId,
                          patientId: widget.patient.uid,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.all(24.0),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }

                          final exercises = snapshot.data ?? [];

                          if (exercises.isEmpty) {
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20.0),
                                child: Column(
                                  children: [
                                    const Icon(Icons.fitness_center_outlined, size: 40, color: Colors.grey),
                                    const SizedBox(height: 8),
                                    Text(
                                      'No voice exercises prescribed yet.',
                                      style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: exercises.length,
                            itemBuilder: (context, index) {
                              final exercise = exercises[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  leading: CircleAvatar(
                                    backgroundColor: colorScheme.secondaryContainer,
                                    child: Icon(Icons.record_voice_over_rounded, color: colorScheme.onSecondaryContainer, size: 20),
                                  ),
                                  title: Text(exercise.exerciseName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (exercise.description.isNotEmpty) Text(exercise.description, style: const TextStyle(fontSize: 12)),
                                      Text('Freq: ${exercise.frequency} • Time: ${exercise.reminderTime}', style: theme.textTheme.bodySmall),
                                      if (exercise.instructions.isNotEmpty)
                                        Text(
                                          'Instructions: ${exercise.instructions}',
                                          style: theme.textTheme.bodySmall,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit_note_rounded, size: 20),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _openAddExerciseDialog(exerciseToEdit: exercise),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _deleteExercise(exercise.exerciseId),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(height: 16),

              // Responsive Bottom Action Buttons
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onToggleStatus();
                    },
                    icon: Icon(
                      widget.patient.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                      size: 16,
                    ),
                    label: Text(widget.patient.isActive ? 'Deactivate Patient' : 'Activate Patient'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: widget.patient.isActive ? Colors.red : Colors.green,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onEditPatient();
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Edit Patient Profile'),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

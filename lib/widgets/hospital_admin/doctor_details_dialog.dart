import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

class DoctorDetailsDialog extends StatelessWidget {
  final UserModel doctor;
  final String hospitalId;
  final FirestoreService firestoreService;
  final VoidCallback onEditDoctor;
  final VoidCallback onToggleStatus;
  final Function(UserModel patient) onSelectPatient;

  const DoctorDetailsDialog({
    super.key,
    required this.doctor,
    required this.hospitalId,
    required this.firestoreService,
    required this.onEditDoctor,
    required this.onToggleStatus,
    required this.onSelectPatient,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    final dialogWidth = media.size.width > 620 ? 620.0 : media.size.width * 0.92;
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
              // Doctor Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: isCompact ? 22 : 28,
                    backgroundColor: doctor.isActive ? colorScheme.tertiaryContainer : Colors.grey.shade300,
                    child: Icon(
                      Icons.medical_services_rounded,
                      size: isCompact ? 24 : 32,
                      color: doctor.isActive ? colorScheme.onTertiaryContainer : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doctor.displayName.isNotEmpty ? doctor.displayName : 'Doctor Profile',
                          style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${doctor.specialization ?? "General Practitioner"} • ${doctor.qualification ?? ""}',
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Chip(
                          label: Text(
                            doctor.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 10,
                              color: doctor.isActive ? Colors.green.shade800 : Colors.red.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          backgroundColor: doctor.isActive ? Colors.green.shade50 : Colors.red.shade50,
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

              // Scrollable Body
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Profile Overview Card
                      Card(
                        color: colorScheme.surfaceContainerHigh,
                        child: Padding(
                          padding: const EdgeInsets.all(14.0),
                          child: Column(
                            children: [
                              _buildRow(context, 'Email', doctor.email),
                              _buildRow(context, 'Phone', doctor.phoneNumber ?? 'Not provided'),
                              _buildRow(context, 'Experience', doctor.experience ?? 'Not specified'),
                              _buildRow(context, 'Gender', doctor.gender ?? 'Unspecified'),
                              _buildRow(context, 'Address', doctor.address ?? 'Not specified'),
                              _buildRow(context, 'Doctor Auth UID', doctor.uid),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Assigned Patients Section Header
                      Text(
                        'Assigned Patients',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),

                      const SizedBox(height: 8),

                      // Stream Assigned Patients
                      StreamBuilder<List<UserModel>>(
                        stream: firestoreService.streamPatientsForDoctor(doctor.uid, hospitalId: hospitalId),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.all(24.0),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }

                          final assignedPatients = snapshot.data ?? [];

                          if (assignedPatients.isEmpty) {
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20.0),
                                child: Column(
                                  children: [
                                    const Icon(Icons.person_off_rounded, size: 40, color: Colors.grey),
                                    const SizedBox(height: 8),
                                    Text(
                                      'No patients currently assigned to Dr. ${doctor.displayName}.',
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
                            itemCount: assignedPatients.length,
                            itemBuilder: (context, index) {
                              final patient = assignedPatients[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  leading: const CircleAvatar(child: Icon(Icons.person_rounded, size: 20)),
                                  title: Text(
                                    patient.displayName.isNotEmpty ? patient.displayName : 'Patient',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  subtitle: Text('${patient.email} • ${patient.phoneNumber ?? "No Phone"}', style: theme.textTheme.bodySmall),
                                  trailing: TextButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).pop();
                                      onSelectPatient(patient);
                                    },
                                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                    label: const Text('View Patient'),
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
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

              // Responsive Action Buttons
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onToggleStatus();
                    },
                    icon: Icon(
                      doctor.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                      size: 16,
                    ),
                    label: Text(doctor.isActive ? 'Deactivate Doctor' : 'Activate Doctor'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: doctor.isActive ? Colors.red : Colors.green,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onEditDoctor();
                    },
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Edit Doctor Profile'),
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
            width: 110,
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

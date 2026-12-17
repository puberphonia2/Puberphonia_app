import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

class AssignPatientsScreen extends StatefulWidget {
  final String hospitalId;
  final String currentUserId;
  final FirestoreService firestoreService;

  const AssignPatientsScreen({
    super.key,
    required this.hospitalId,
    required this.currentUserId,
    required this.firestoreService,
  });

  @override
  State<AssignPatientsScreen> createState() => _AssignPatientsScreenState();
}

class _AssignPatientsScreenState extends State<AssignPatientsScreen> {
  String? _selectedPatientId;
  String? _selectedDoctorId;
  bool _isSubmitting = false;

  Future<void> _executeAssignment({
    required UserModel patient,
    required String? newDoctorId,
    required String? oldDoctorId,
    required String actionLabel,
  }) async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      await widget.firestoreService.assignDoctorToPatient(
        hospitalId: widget.hospitalId,
        patientUid: patient.uid,
        newDoctorUid: newDoctorId,
        oldDoctorUid: oldDoctorId,
        assignedByUid: widget.currentUserId,
        patientName: patient.displayName,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$actionLabel for ${patient.displayName} succeeded.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Assignment failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 540;

    return StreamBuilder<List<UserModel>>(
      stream: widget.firestoreService.streamPatientsForHospital(widget.hospitalId),
      builder: (context, patientsSnapshot) {
        if (patientsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final patients = patientsSnapshot.data ?? [];

        return StreamBuilder<List<UserModel>>(
          stream: widget.firestoreService.streamDoctorsForHospital(widget.hospitalId),
          builder: (context, doctorsSnapshot) {
            if (doctorsSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final doctors = doctorsSnapshot.data ?? [];
            final doctorMap = {for (var d in doctors) d.uid: d};

            final selectedPatient = patients.cast<UserModel?>().firstWhere(
                  (p) => p?.uid == _selectedPatientId,
                  orElse: () => patients.isNotEmpty ? patients.first : null,
                );

            final currentDoctorId = selectedPatient?.assignedDoctorId;
            final currentDoctor = currentDoctorId != null ? doctorMap[currentDoctorId] : null;

            return SingleChildScrollView(
              padding: EdgeInsets.all(isCompact ? 12.0 : 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Title Banner
                  Card(
                    color: colorScheme.primaryContainer,
                    child: Padding(
                      padding: EdgeInsets.all(isCompact ? 14.0 : 20.0),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: isCompact ? 22 : 28,
                            backgroundColor: colorScheme.primary,
                            child: Icon(Icons.assignment_ind_rounded, size: isCompact ? 24 : 32, color: colorScheme.onPrimary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Assign Patients to Doctors',
                                  style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Manage patient-doctor clinical relationships within your hospital.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onPrimaryContainer.withAlpha(200),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Interactive Assignment Panel
                  if (patients.isEmpty || doctors.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 48, color: Colors.orange),
                            const SizedBox(height: 12),
                            Text(
                              patients.isEmpty
                                  ? 'No patients registered in this hospital yet.'
                                  : 'No doctors registered in this hospital yet.',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              patients.isEmpty
                                  ? 'Add patients using the Patients tab before assigning doctors.'
                                  : 'Add doctors using the Doctors tab before assigning patients.',
                              style: theme.textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(isCompact ? 14.0 : 20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Patient-Doctor Assignment Selector',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const Divider(height: 20),

                            // Step 1: Select Patient
                            DropdownButtonFormField<String?>(
                              initialValue: selectedPatient?.uid,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '1. Select Patient *',
                                prefixIcon: Icon(Icons.person_rounded),
                              ),
                              items: patients.map((p) {
                                final isAssigned = p.assignedDoctorId != null && p.assignedDoctorId!.isNotEmpty;
                                return DropdownMenuItem<String?>(
                                  value: p.uid,
                                  child: Text(
                                    '${p.displayName.isNotEmpty ? p.displayName : p.email} (${isAssigned ? "Assigned" : "Unassigned"})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedPatientId = val;
                                  _selectedDoctorId = null;
                                });
                              },
                            ),

                            const SizedBox(height: 14),

                            // Current Doctor Banner
                            if (selectedPatient != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: currentDoctor != null
                                      ? colorScheme.secondaryContainer.withAlpha(120)
                                      : Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: currentDoctor != null
                                        ? colorScheme.secondary.withAlpha(100)
                                        : Colors.orange.shade300,
                                  ),
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          currentDoctor != null ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                                          color: currentDoctor != null ? colorScheme.secondary : Colors.orange.shade800,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Current Primary Doctor:',
                                                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
                                              ),
                                              Text(
                                                currentDoctor != null
                                                    ? '${currentDoctor.displayName} (${currentDoctor.email})'
                                                    : 'Unassigned (No doctor assigned)',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                  color: currentDoctor != null ? colorScheme.onSurface : Colors.orange.shade900,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (currentDoctor != null)
                                      OutlinedButton.icon(
                                        onPressed: _isSubmitting
                                            ? null
                                            : () => _executeAssignment(
                                                  patient: selectedPatient,
                                                  newDoctorId: null,
                                                  oldDoctorId: currentDoctorId,
                                                  actionLabel: 'Unassignment',
                                                ),
                                        icon: const Icon(Icons.person_remove_rounded, size: 14),
                                        label: const Text('Unassign'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red,
                                          side: const BorderSide(color: Colors.red),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            // Step 2: Select New Doctor
                            DropdownButtonFormField<String?>(
                              initialValue: _selectedDoctorId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: '2. Select Doctor *',
                                prefixIcon: Icon(Icons.medical_services_rounded),
                              ),
                              items: doctors.map((doc) {
                                return DropdownMenuItem<String?>(
                                  value: doc.uid,
                                  child: Text(
                                    '${doc.displayName.isNotEmpty ? doc.displayName : doc.email} (${doc.specialization ?? "General"})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setState(() {
                                  _selectedDoctorId = val;
                                });
                              },
                            ),

                            const SizedBox(height: 16),

                            // Action Button
                            if (selectedPatient != null && _selectedDoctorId != null)
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.icon(
                                  onPressed: _isSubmitting
                                      ? null
                                      : () => _executeAssignment(
                                            patient: selectedPatient,
                                            newDoctorId: _selectedDoctorId,
                                            oldDoctorId: currentDoctorId,
                                            actionLabel: currentDoctorId == null ? 'Doctor Assignment' : 'Doctor Reassignment',
                                          ),
                                  icon: _isSubmitting
                                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : Icon(currentDoctorId == null ? Icons.check_circle_rounded : Icons.swap_horiz_rounded),
                                  label: Text(
                                    currentDoctorId == null ? 'Assign Doctor' : 'Change Doctor',
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 20),

                  // Hospital Patients Quick Assignment Matrix
                  Text(
                    'Hospital Patients Assignment Roster',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: patients.length,
                    itemBuilder: (context, index) {
                      final patient = patients[index];
                      final assignedDocId = doctors.any((d) => d.uid == patient.assignedDoctorId)
                          ? patient.assignedDoctorId
                          : null;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: isCompact
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: patient.isActive ? colorScheme.primaryContainer : Colors.grey.shade300,
                                          child: Icon(Icons.person_rounded, color: patient.isActive ? colorScheme.onPrimaryContainer : Colors.grey, size: 20),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                patient.displayName.isNotEmpty ? patient.displayName : 'Patient',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              Text(
                                                patient.email,
                                                style: theme.textTheme.bodySmall,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    DropdownButtonFormField<String?>(
                                      initialValue: assignedDocId,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: 'Assigned Doctor',
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Unassigned', style: TextStyle(color: Colors.red)),
                                        ),
                                        ...doctors.map((doc) {
                                          return DropdownMenuItem<String?>(
                                            value: doc.uid,
                                            child: Text(
                                              doc.displayName.isNotEmpty ? doc.displayName : doc.email,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          );
                                        }),
                                      ],
                                      onChanged: _isSubmitting
                                          ? null
                                          : (newDoctorUid) {
                                              if (newDoctorUid != patient.assignedDoctorId) {
                                                _executeAssignment(
                                                  patient: patient,
                                                  newDoctorId: newDoctorUid,
                                                  oldDoctorId: patient.assignedDoctorId,
                                                  actionLabel: 'Doctor Assignment',
                                                );
                                              }
                                            },
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: patient.isActive ? colorScheme.primaryContainer : Colors.grey.shade300,
                                      child: Icon(Icons.person_rounded, color: patient.isActive ? colorScheme.onPrimaryContainer : Colors.grey),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            patient.displayName.isNotEmpty ? patient.displayName : 'Patient',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            patient.email,
                                            style: theme.textTheme.bodySmall,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 3,
                                      child: DropdownButtonFormField<String?>(
                                        initialValue: assignedDocId,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          labelText: 'Assigned Doctor',
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                        items: [
                                          const DropdownMenuItem<String?>(
                                            value: null,
                                            child: Text('Unassigned', style: TextStyle(color: Colors.red)),
                                          ),
                                          ...doctors.map((doc) {
                                            return DropdownMenuItem<String?>(
                                              value: doc.uid,
                                              child: Text(
                                                doc.displayName.isNotEmpty ? doc.displayName : doc.email,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          }),
                                        ],
                                        onChanged: _isSubmitting
                                            ? null
                                            : (newDoctorUid) {
                                                if (newDoctorUid != patient.assignedDoctorId) {
                                                  _executeAssignment(
                                                    patient: patient,
                                                    newDoctorId: newDoctorUid,
                                                    oldDoctorId: patient.assignedDoctorId,
                                                    actionLabel: 'Doctor Assignment',
                                                  );
                                                }
                                              },
                                      ),
                                    ),
                                  ],
                                ),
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
}

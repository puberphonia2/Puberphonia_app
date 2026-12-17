import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/hospital_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../widgets/hospital_admin/add_doctor_dialog.dart';
import '../../widgets/hospital_admin/add_patient_dialog.dart';
import '../../widgets/hospital_admin/doctor_details_dialog.dart';
import '../../widgets/hospital_admin/patient_details_dialog.dart';
import '../../widgets/hospital_admin/assign_patients_screen.dart';

class HospitalAdminHomeScreen extends StatefulWidget {
  final UserModel user;
  final AuthService? authService;
  final FirestoreService? firestoreService;

  const HospitalAdminHomeScreen({
    super.key,
    required this.user,
    this.authService,
    this.firestoreService,
  });

  @override
  State<HospitalAdminHomeScreen> createState() => _HospitalAdminHomeScreenState();
}

class _HospitalAdminHomeScreenState extends State<HospitalAdminHomeScreen> {
  late final AuthService _authService;
  late final FirestoreService _firestoreService;

  int _selectedIndex = 0;
  String _doctorSearchQuery = '';
  String _patientSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _firestoreService = widget.firestoreService ?? FirestoreService();

    if (_hospitalId.isNotEmpty) {
      _firestoreService.reconcileHospitalData(_hospitalId);
    }
  }

  String get _hospitalId => widget.user.hospitalId ?? '';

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
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddDoctorDialog({UserModel? doctorToEdit}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddDoctorDialog(
        firestoreService: _firestoreService,
        hospitalId: _hospitalId,
        hospitalAdminUid: widget.user.uid,
        doctorToEdit: doctorToEdit,
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            doctorToEdit != null
                ? 'Doctor profile updated successfully.'
                : 'Doctor account provisioned successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _openAddPatientDialog({
    UserModel? patientToEdit,
    List<UserModel> availableDoctors = const [],
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddPatientDialog(
        firestoreService: _firestoreService,
        hospitalId: _hospitalId,
        createdByUid: widget.user.uid,
        patientToEdit: patientToEdit,
        availableDoctors: availableDoctors,
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            patientToEdit != null
                ? 'Patient profile updated successfully.'
                : 'Patient account provisioned successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _openDoctorDetails(UserModel doctor) {
    showDialog(
      context: context,
      builder: (context) => DoctorDetailsDialog(
        doctor: doctor,
        hospitalId: _hospitalId,
        firestoreService: _firestoreService,
        onEditDoctor: () => _openAddDoctorDialog(doctorToEdit: doctor),
        onToggleStatus: () => _toggleUserStatus(doctor),
        onSelectPatient: (patient) async {
          final doctors = await _firestoreService.streamDoctorsForHospital(_hospitalId).first;
          _openPatientDetails(patient, doctors);
        },
      ),
    );
  }

  void _openPatientDetails(UserModel patient, List<UserModel> availableDoctors) {
    showDialog(
      context: context,
      builder: (context) => PatientDetailsDialog(
        patient: patient,
        hospitalId: _hospitalId,
        currentUserId: widget.user.uid,
        availableDoctors: availableDoctors,
        firestoreService: _firestoreService,
        onEditPatient: () => _openAddPatientDialog(patientToEdit: patient, availableDoctors: availableDoctors),
        onToggleStatus: () => _toggleUserStatus(patient),
        onAssignDoctor: (newDoctorUid) => _assignDoctor(
          patient: patient,
          newDoctorUid: newDoctorUid,
          oldDoctorUid: patient.assignedDoctorId,
        ),
      ),
    );
  }

  Future<void> _toggleUserStatus(UserModel user) async {
    final newStatus = user.isActive ? 'inactive' : 'active';
    final actionName = user.isActive ? 'deactivate' : 'activate';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${user.isActive ? "Deactivate" : "Activate"} Account'),
        content: Text(
          'Are you sure you want to $actionName ${user.displayName.isNotEmpty ? user.displayName : user.email}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: user.isActive ? Theme.of(context).colorScheme.error : Colors.green,
            ),
            child: Text(user.isActive ? 'Deactivate' : 'Activate'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _firestoreService.setUserStatus(
          user.uid,
          newStatus,
          hospitalId: _hospitalId,
          role: user.role,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Account for ${user.displayName} is now $newStatus.'),
            backgroundColor: newStatus == 'active' ? Colors.green : Colors.orange,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _assignDoctor({
    required UserModel patient,
    required String? newDoctorUid,
    required String? oldDoctorUid,
  }) async {
    try {
      await _firestoreService.assignDoctorToPatient(
        hospitalId: _hospitalId,
        patientUid: patient.uid,
        newDoctorUid: newDoctorUid,
        oldDoctorUid: oldDoctorUid,
        assignedByUid: widget.user.uid,
        patientName: patient.displayName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Doctor assignment updated successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update assignment: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_hospitalId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hospital Admin Dashboard')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 64, color: Colors.amber),
                const SizedBox(height: 16),
                const Text(
                  'No Hospital Assigned',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your Hospital Admin account is not associated with any hospital facility. Please contact the Super Admin.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => _authService.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign Out'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return StreamBuilder<HospitalModel?>(
      stream: _firestoreService.streamHospital(_hospitalId),
      builder: (context, hospitalSnapshot) {
        final hospital = hospitalSnapshot.data;
        final hospitalName = hospital?.name ?? 'Hospital Facility';

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hospital Admin Dashboard',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  '$hospitalName • ${widget.user.displayName.isNotEmpty ? widget.user.displayName : widget.user.email}',
                  style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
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
                _buildOverviewTab(hospital),
                _buildDoctorsTab(),
                _buildPatientsTab(),
                AssignPatientsScreen(
                  hospitalId: _hospitalId,
                  currentUserId: widget.user.uid,
                  firestoreService: _firestoreService,
                ),
                _buildHospitalProfileTab(hospital),
                _buildSettingsTab(),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (int index) {
              setState(() {
                _selectedIndex = index;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Overview',
              ),
              NavigationDestination(
                icon: Icon(Icons.medical_services_outlined),
                selectedIcon: Icon(Icons.medical_services_rounded),
                label: 'Doctors',
              ),
              NavigationDestination(
                icon: Icon(Icons.people_outline_rounded),
                selectedIcon: Icon(Icons.people_alt_rounded),
                label: 'Patients',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_ind_outlined),
                selectedIcon: Icon(Icons.assignment_ind_rounded),
                label: 'Assign',
              ),
              NavigationDestination(
                icon: Icon(Icons.domain_outlined),
                selectedIcon: Icon(Icons.domain_rounded),
                label: 'Profile',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }

  // --- TAB 1: OVERVIEW DASHBOARD ---

  Widget _buildOverviewTab(HospitalModel? hospital) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner Card
          Card(
            color: colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: colorScheme.secondary,
                    child: Icon(
                      Icons.local_hospital_rounded,
                      size: 28,
                      color: colorScheme.onSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hospital?.name ?? 'Facility Overview',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSecondaryContainer,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Hospital Code: ${hospital?.hospitalCode ?? "N/A"} • Status: ${(hospital?.isActive ?? true) ? "Active" : "Inactive"}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSecondaryContainer.withAlpha(200),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Live Statistics Grid
          Text(
            'Hospital Live Statistics',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          StreamBuilder<Map<String, int>>(
            stream: _firestoreService.streamHospitalDashboardStats(_hospitalId),
            builder: (context, statsSnapshot) {
              if (statsSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final stats = statsSnapshot.data ?? {
                'totalDoctors': 0,
                'activeDoctors': 0,
                'totalPatients': 0,
                'activePatients': 0,
                'unassignedPatients': 0,
              };

              final isWide = MediaQuery.of(context).size.width > 600;

              return GridView.count(
                crossAxisCount: isWide ? 4 : 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: isWide ? 1.4 : 1.3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildStatCard(
                    title: 'Total Doctors',
                    value: stats['totalDoctors'].toString(),
                    subtitle: '${stats['activeDoctors']} Active',
                    icon: Icons.medical_services_rounded,
                    color: Colors.indigo,
                    onTap: () => setState(() => _selectedIndex = 1),
                  ),
                  _buildStatCard(
                    title: 'Total Patients',
                    value: stats['totalPatients'].toString(),
                    subtitle: '${stats['activePatients']} Active',
                    icon: Icons.people_alt_rounded,
                    color: Colors.teal,
                    onTap: () => setState(() => _selectedIndex = 2),
                  ),
                  _buildStatCard(
                    title: 'Unassigned Patients',
                    value: stats['unassignedPatients'].toString(),
                    subtitle: 'Requires Doctor',
                    icon: Icons.person_add_disabled_rounded,
                    color: stats['unassignedPatients']! > 0 ? Colors.orange : Colors.green,
                    onTap: () => setState(() => _selectedIndex = 3),
                  ),
                  _buildStatCard(
                    title: 'Facility Status',
                    value: (hospital?.isActive ?? true) ? 'ACTIVE' : 'INACTIVE',
                    subtitle: hospital?.city ?? 'Operational',
                    icon: Icons.domain_verification_rounded,
                    color: (hospital?.isActive ?? true) ? Colors.blue : Colors.red,
                    onTap: () => setState(() => _selectedIndex = 4),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          // Quick Action Cards
          Text(
            'Quick Actions',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openAddDoctorDialog(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
                      child: Column(
                        children: [
                          Icon(Icons.person_add_alt_1_rounded, size: 32, color: colorScheme.primary),
                          const SizedBox(height: 6),
                          const Text('Add Doctor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text('Provision doctor login', style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final doctors = await _firestoreService.streamDoctorsForHospital(_hospitalId).first;
                      _openAddPatientDialog(availableDoctors: doctors);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
                      child: Column(
                        children: [
                          Icon(Icons.person_add_rounded, size: 32, color: colorScheme.secondary),
                          const SizedBox(height: 6),
                          const Text('Add Patient', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text('Provision patient login', style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(icon, color: color, size: 20),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 10, color: Colors.grey),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- TAB 2: DOCTORS MANAGEMENT ---

  Widget _buildDoctorsTab() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    return StreamBuilder<List<UserModel>>(
      stream: _firestoreService.streamDoctorsForHospital(_hospitalId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final doctors = snapshot.data ?? [];
        final filteredDoctors = doctors.where((doc) {
          final query = _doctorSearchQuery.toLowerCase();
          return doc.displayName.toLowerCase().contains(query) ||
              doc.email.toLowerCase().contains(query) ||
              (doc.specialization ?? '').toLowerCase().contains(query);
        }).toList();

        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Search & Add Bar
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: isCompact ? media.size.width * 0.55 : 260,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search doctors...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        isDense: true,
                      ),
                      onChanged: (val) {
                        setState(() {
                          _doctorSearchQuery = val;
                        });
                      },
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openAddDoctorDialog(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Doctor'),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Doctors List
              Expanded(
                child: filteredDoctors.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.medical_services_outlined, size: 64, color: Colors.grey),
                            const SizedBox(height: 16),
                            Text(
                              _doctorSearchQuery.isEmpty
                                  ? 'No doctors registered in this hospital yet.'
                                  : 'No doctors matching "$_doctorSearchQuery".',
                              style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: filteredDoctors.length,
                        itemBuilder: (context, index) {
                          final doctor = filteredDoctors[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: doctor.isActive
                                            ? colorScheme.tertiaryContainer
                                            : Colors.grey.shade300,
                                        child: Icon(
                                          Icons.medical_services_rounded,
                                          color: doctor.isActive
                                              ? colorScheme.onTertiaryContainer
                                              : Colors.grey.shade600,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              alignment: WrapAlignment.spaceBetween,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              spacing: 8,
                                              runSpacing: 4,
                                              children: [
                                                Text(
                                                  doctor.displayName.isNotEmpty ? doctor.displayName : 'Doctor Account',
                                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                  decoration: BoxDecoration(
                                                    color: doctor.isActive ? Colors.green.shade100 : Colors.red.shade100,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    doctor.isActive ? 'ACTIVE' : 'INACTIVE',
                                                    style: TextStyle(
                                                      color: doctor.isActive ? Colors.green.shade900 : Colors.red.shade900,
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${doctor.email}${doctor.phoneNumber != null && doctor.phoneNumber!.isNotEmpty ? " • ${doctor.phoneNumber}" : ""}',
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            if (doctor.specialization != null && doctor.specialization!.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                'Specialization: ${doctor.specialization}${doctor.qualification != null && doctor.qualification!.isNotEmpty ? " • ${doctor.qualification}" : ""}',
                                                style: TextStyle(fontSize: 12, color: colorScheme.primary, fontWeight: FontWeight.w500),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Divider(height: 1),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _openDoctorDetails(doctor),
                                        icon: const Icon(Icons.info_outline_rounded, size: 16),
                                        label: const Text('Details', style: TextStyle(fontSize: 12)),
                                      ),
                                      TextButton.icon(
                                        onPressed: () => _openAddDoctorDialog(doctorToEdit: doctor),
                                        icon: const Icon(Icons.edit_note_rounded, size: 16),
                                        label: const Text('Edit', style: TextStyle(fontSize: 12)),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          doctor.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                                          size: 18,
                                          color: doctor.isActive ? Colors.red : Colors.green,
                                        ),
                                        tooltip: doctor.isActive ? 'Deactivate Doctor' : 'Activate Doctor',
                                        onPressed: () => _toggleUserStatus(doctor),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- TAB 3: PATIENTS MANAGEMENT ---

  Widget _buildPatientsTab() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    return StreamBuilder<List<UserModel>>(
      stream: _firestoreService.streamPatientsForHospital(_hospitalId),
      builder: (context, patientsSnapshot) {
        if (patientsSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final patients = patientsSnapshot.data ?? [];
        final filteredPatients = patients.where((patient) {
          final query = _patientSearchQuery.toLowerCase();
          return patient.displayName.toLowerCase().contains(query) ||
              patient.email.toLowerCase().contains(query);
        }).toList();

        return StreamBuilder<List<UserModel>>(
          stream: _firestoreService.streamDoctorsForHospital(_hospitalId),
          builder: (context, doctorsSnapshot) {
            final doctors = doctorsSnapshot.data ?? [];
            final doctorMap = {for (var d in doctors) d.uid: d};

            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  // Search & Add Bar
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: isCompact ? media.size.width * 0.55 : 260,
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Search patients...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 20),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            setState(() {
                              _patientSearchQuery = val;
                            });
                          },
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _openAddPatientDialog(availableDoctors: doctors),
                        icon: const Icon(Icons.person_add_rounded, size: 18),
                        label: const Text('Add Patient'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Patients List
                  Expanded(
                    child: filteredPatients.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.people_outline_rounded, size: 64, color: Colors.grey),
                                const SizedBox(height: 16),
                                Text(
                                  _patientSearchQuery.isEmpty
                                      ? 'No patients registered in this hospital yet.'
                                      : 'No patients matching "$_patientSearchQuery".',
                                  style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            itemCount: filteredPatients.length,
                            itemBuilder: (context, index) {
                              final patient = filteredPatients[index];
                              final assignedDoc = patient.assignedDoctorId != null
                                  ? doctorMap[patient.assignedDoctorId]
                                  : null;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(14.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            backgroundColor: patient.isActive
                                                ? colorScheme.primaryContainer
                                                : Colors.grey.shade300,
                                            child: Icon(
                                              Icons.person_rounded,
                                              color: patient.isActive
                                                  ? colorScheme.onPrimaryContainer
                                                  : Colors.grey.shade600,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  alignment: WrapAlignment.spaceBetween,
                                                  crossAxisAlignment: WrapCrossAlignment.center,
                                                  spacing: 8,
                                                  runSpacing: 4,
                                                  children: [
                                                    Text(
                                                      patient.displayName.isNotEmpty ? patient.displayName : 'Patient Account',
                                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                                    ),
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: patient.isActive ? Colors.green.shade100 : Colors.red.shade100,
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: Text(
                                                        patient.isActive ? 'ACTIVE' : 'INACTIVE',
                                                        style: TextStyle(
                                                          color: patient.isActive ? Colors.green.shade900 : Colors.red.shade900,
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${patient.email}${patient.phoneNumber != null && patient.phoneNumber!.isNotEmpty ? " • ${patient.phoneNumber}" : ""}',
                                                  style: theme.textTheme.bodySmall,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Assigned Doctor: ${assignedDoc?.displayName ?? "Unassigned"}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: assignedDoc != null ? colorScheme.primary : Colors.orange.shade800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      const Divider(height: 1),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton.icon(
                                            onPressed: () => _openPatientDetails(patient, doctors),
                                            icon: const Icon(Icons.info_outline_rounded, size: 16),
                                            label: const Text('Details', style: TextStyle(fontSize: 12)),
                                          ),
                                          TextButton.icon(
                                            onPressed: () => _openAddPatientDialog(
                                              patientToEdit: patient,
                                              availableDoctors: doctors,
                                            ),
                                            icon: const Icon(Icons.edit_note_rounded, size: 16),
                                            label: const Text('Edit', style: TextStyle(fontSize: 12)),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              patient.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                                              size: 18,
                                              color: patient.isActive ? Colors.red : Colors.green,
                                            ),
                                            tooltip: patient.isActive ? 'Deactivate Patient' : 'Activate Patient',
                                            onPressed: () => _toggleUserStatus(patient),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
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

  // --- TAB 5: HOSPITAL PROFILE ---

  Widget _buildHospitalProfileTab(HospitalModel? hospital) {
    final theme = Theme.of(context);

    if (hospital == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Hospital Facility Profile',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Chip(
                        label: Text(
                          hospital.isActive ? 'Active' : 'Inactive',
                          style: TextStyle(
                            color: hospital.isActive ? Colors.green.shade800 : Colors.red.shade800,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        backgroundColor: hospital.isActive ? Colors.green.shade50 : Colors.red.shade50,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  _buildDetailRow(context, 'Hospital Name', hospital.name),
                  _buildDetailRow(context, 'Hospital Code', hospital.hospitalCode),
                  _buildDetailRow(context, 'Contact Email', hospital.contactEmail ?? 'Not specified'),
                  _buildDetailRow(context, 'Contact Phone', hospital.contactPhone ?? 'Not specified'),
                  _buildDetailRow(context, 'Street Address', hospital.address ?? 'Not specified'),
                  _buildDetailRow(context, 'City', hospital.city ?? 'Not specified'),
                  _buildDetailRow(context, 'State', hospital.state ?? 'Not specified'),
                  _buildDetailRow(context, 'Country', hospital.country ?? 'USA'),
                  _buildDetailRow(context, 'Hospital ID', hospital.id),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hospital Administrator Account',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 24),
                  _buildDetailRow(context, 'Admin Name', widget.user.displayName),
                  _buildDetailRow(context, 'Admin Email', widget.user.email),
                  _buildDetailRow(context, 'Admin Role Key', widget.user.role.key),
                  _buildDetailRow(context, 'Admin UID', widget.user.uid),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB 6: SETTINGS ---

  Widget _buildSettingsTab() {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Database Consistency & Subcollection Synchronization',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 24),
                  Text(
                    'Ensure all top-level user documents are properly synchronized with hospital doctors and patients subcollections.',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () async {
                      await _firestoreService.reconcileHospitalData(_hospitalId);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Hospital database subcollections reconciled successfully.'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    },
                    icon: const Icon(Icons.sync_rounded),
                    label: const Text('Reconcile Subcollections Now'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../models/hospital_model.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';
import 'add_hospital_dialog.dart';

class HospitalListWidget extends StatefulWidget {
  final FirestoreService firestoreService;
  final String superAdminUid;

  const HospitalListWidget({
    super.key,
    required this.firestoreService,
    required this.superAdminUid,
  });

  @override
  State<HospitalListWidget> createState() => _HospitalListWidgetState();
}

class _HospitalListWidgetState extends State<HospitalListWidget> {
  String _searchQuery = '';
  String _statusFilter = 'ALL'; // ALL, ACTIVE, INACTIVE

  void _openAddHospitalDialog({HospitalModel? hospitalToEdit}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AddHospitalDialog(
        firestoreService: widget.firestoreService,
        superAdminUid: widget.superAdminUid,
        hospitalToEdit: hospitalToEdit,
      ),
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hospitalToEdit == null
                ? 'Hospital created successfully!'
                : 'Hospital details updated successfully!',
          ),
          backgroundColor: Colors.green.shade800,
        ),
      );
    }
  }

  void _toggleHospitalStatus(HospitalModel hospital) {
    final isCurrentlyActive = hospital.isActive;
    final targetStatus = isCurrentlyActive ? 'inactive' : 'active';
    final actionName = isCurrentlyActive ? 'Deactivate' : 'Activate';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$actionName Hospital'),
        content: Text(
          'Are you sure you want to $actionName ${hospital.name} (${hospital.hospitalCode})?\n\n'
          '${isCurrentlyActive ? "Deactivating will restrict facility admin access." : "Activating will restore full system access."}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              try {
                await widget.firestoreService.setHospitalStatus(hospital.id, targetStatus);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Hospital ${hospital.name} has been ${targetStatus}d.'),
                    backgroundColor: isCurrentlyActive ? Colors.orange.shade800 : Colors.green.shade800,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: isCurrentlyActive ? Colors.red : Colors.green,
            ),
            child: Text(actionName),
          ),
        ],
      ),
    );
  }

  void _showHospitalDetails(HospitalModel hospital) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(Icons.local_hospital_rounded, size: 32, color: Theme.of(context).colorScheme.onPrimaryContainer),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hospital.name,
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Chip(
                                  label: Text('CODE: ${hospital.hospitalCode}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                ),
                                Chip(
                                  label: Text(
                                    hospital.isActive ? 'ACTIVE' : 'INACTIVE',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      color: hospital.isActive ? Colors.green.shade900 : Colors.red.shade900,
                                    ),
                                  ),
                                  backgroundColor: hospital.isActive ? Colors.green.shade100 : Colors.red.shade100,
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const Divider(height: 24),

                  _buildDetailRow(context, Icons.location_on_outlined, 'Location', [
                    if (hospital.address != null) hospital.address!,
                    if (hospital.city != null) hospital.city!,
                    if (hospital.state != null) hospital.state!,
                    if (hospital.country != null) hospital.country!,
                  ].join(', ')),

                  _buildDetailRow(context, Icons.email_outlined, 'Contact Email', hospital.contactEmail ?? 'Not specified'),
                  _buildDetailRow(context, Icons.phone_outlined, 'Contact Phone', hospital.contactPhone ?? 'Not specified'),
                  if (hospital.adminUid != null) ...[
                    FutureBuilder<UserModel?>(
                      future: widget.firestoreService.getUser(hospital.adminUid!),
                      builder: (context, adminSnap) {
                        final admin = adminSnap.data;
                        if (admin == null) return const SizedBox.shrink();
                        return _buildDetailRow(
                          context,
                          Icons.badge_outlined,
                          'Hospital Admin',
                          '${admin.displayName} (${admin.email})',
                        );
                      },
                    ),
                  ],
                  _buildDetailRow(context, Icons.fingerprint_rounded, 'Hospital Document ID', hospital.id),
                  _buildDetailRow(context, Icons.admin_panel_settings_outlined, 'Provisioned By (Super Admin)', hospital.createdBy ?? 'System'),

                  const SizedBox(height: 16),
                  Text('Associated User Statistics', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),

                  FutureBuilder<Map<String, int>>(
                    future: widget.firestoreService.getHospitalUserCounts(hospital.id),
                    builder: (context, snapshot) {
                      final counts = snapshot.data ?? {'admins': 0, 'doctors': 0, 'patients': 0};
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCountCard(context, 'Admins', '${counts['admins']}', Icons.badge_rounded, Colors.purple),
                          _buildCountCard(context, 'Doctors', '${counts['doctors']}', Icons.medical_services_rounded, Colors.teal),
                          _buildCountCard(context, 'Patients', '${counts['patients']}', Icons.person_rounded, Colors.blue),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(bottomSheetContext).pop();
                          _openAddHospitalDialog(hospitalToEdit: hospital);
                        },
                        icon: const Icon(Icons.edit_rounded, size: 16),
                        label: const Text('Edit Details'),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(bottomSheetContext).pop();
                          _toggleHospitalStatus(hospital);
                        },
                        icon: Icon(hospital.isActive ? Icons.block_rounded : Icons.check_circle_rounded, size: 16),
                        label: Text(hospital.isActive ? 'Deactivate' : 'Activate'),
                        style: FilledButton.styleFrom(
                          backgroundColor: hospital.isActive ? Colors.red : Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(BuildContext context, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          Expanded(
            child: SelectableText(value.isEmpty ? 'N/A' : value, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildCountCard(BuildContext context, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color)),
              Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final media = MediaQuery.of(context);
    final isCompact = media.size.width < 480;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section Header with Add Hospital Button
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hospitals & Facilities',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Manage partner hospitals and facilities',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            FilledButton.icon(
              onPressed: () => _openAddHospitalDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Hospital'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Search and Filter Bar
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              children: [
                SizedBox(
                  width: isCompact ? media.size.width * 0.8 : 260,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search hospital name or code...',
                      prefixIcon: Icon(Icons.search_rounded),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val.trim().toLowerCase();
                      });
                    },
                  ),
                ),
                DropdownButton<String>(
                  value: _statusFilter,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 'ALL', child: Text('All Status')),
                    DropdownMenuItem(value: 'ACTIVE', child: Text('Active Only')),
                    DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive Only')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _statusFilter = val;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Hospital List Stream
        StreamBuilder<List<HospitalModel>>(
          stream: widget.firestoreService.streamHospitals(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              if (snapshot.hasError) {
                return Card(
                  color: colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text('Error loading hospitals: ${snapshot.error}'),
                  ),
                );
              }

              final allHospitals = snapshot.data ?? [];

              final filteredHospitals = allHospitals.where((h) {
                final matchesSearch = h.name.toLowerCase().contains(_searchQuery) ||
                    h.hospitalCode.toLowerCase().contains(_searchQuery) ||
                    (h.city?.toLowerCase().contains(_searchQuery) ?? false);

                if (!matchesSearch) return false;

                if (_statusFilter == 'ACTIVE') return h.isActive;
                if (_statusFilter == 'INACTIVE') return !h.isActive;
                return true;
              }).toList();

              if (filteredHospitals.isEmpty) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.local_hospital_outlined, size: 48, color: colorScheme.outline),
                        const SizedBox(height: 12),
                        Text(
                          allHospitals.isEmpty
                              ? 'No hospitals registered yet.'
                              : 'No hospitals match your search filters.',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          allHospitals.isEmpty
                              ? 'Click "Add Hospital" to register your first healthcare facility.'
                              : 'Try adjusting your search query or status filter.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filteredHospitals.length,
                itemBuilder: (context, index) {
                  final hospital = filteredHospitals[index];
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
                                backgroundColor: colorScheme.secondaryContainer,
                                child: Icon(Icons.business_rounded, color: colorScheme.onSecondaryContainer),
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
                                          hospital.name,
                                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: hospital.isActive ? Colors.green.shade100 : Colors.red.shade100,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            hospital.isActive ? 'ACTIVE' : 'INACTIVE',
                                            style: TextStyle(
                                              color: hospital.isActive ? Colors.green.shade900 : Colors.red.shade900,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 2,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.tag_rounded, size: 14, color: colorScheme.onSurfaceVariant),
                                            const SizedBox(width: 2),
                                            Text(
                                              'CODE: ${hospital.hospitalCode}',
                                              style: TextStyle(fontWeight: FontWeight.w600, color: colorScheme.onSurfaceVariant, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                        if (hospital.city != null && hospital.city!.isNotEmpty)
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.location_city_rounded, size: 14, color: colorScheme.onSurfaceVariant),
                                              const SizedBox(width: 2),
                                              Text(
                                                hospital.city!,
                                                style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),
                          const Divider(height: 1),
                          const SizedBox(height: 10),

                          // Counts row & Action Buttons
                          Row(
                            children: [
                              Expanded(
                                child: FutureBuilder<Map<String, int>>(
                                  future: widget.firestoreService.getHospitalUserCounts(hospital.id),
                                  builder: (context, countsSnap) {
                                    final counts = countsSnap.data ?? {'admins': 0, 'doctors': 0, 'patients': 0};
                                    return Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        _buildBadge('Admins', '${counts['admins']}', Icons.badge_outlined),
                                        _buildBadge('Doctors', '${counts['doctors']}', Icons.medical_services_outlined),
                                        _buildBadge('Patients', '${counts['patients']}', Icons.person_outline),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded),
                                onSelected: (action) {
                                  if (action == 'DETAILS') {
                                    _showHospitalDetails(hospital);
                                  } else if (action == 'EDIT') {
                                    _openAddHospitalDialog(hospitalToEdit: hospital);
                                  } else if (action == 'TOGGLE') {
                                    _toggleHospitalStatus(hospital);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'DETAILS',
                                    child: Row(
                                      children: [
                                        Icon(Icons.info_outline_rounded, size: 18),
                                        SizedBox(width: 8),
                                        Text('View Details'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'EDIT',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined, size: 18),
                                        SizedBox(width: 8),
                                        Text('Edit Hospital'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'TOGGLE',
                                    child: Row(
                                      children: [
                                        Icon(
                                          hospital.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                                          size: 18,
                                          color: hospital.isActive ? Colors.red : Colors.green,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          hospital.isActive ? 'Deactivate' : 'Activate',
                                          style: TextStyle(color: hospital.isActive ? Colors.red : Colors.green),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
      );
  }

  Widget _buildBadge(String label, String value, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.grey.shade700),
        const SizedBox(width: 2),
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

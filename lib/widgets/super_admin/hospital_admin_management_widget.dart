import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/hospital_model.dart';
import '../../services/firestore_service.dart';

class HospitalAdminManagementWidget extends StatefulWidget {
  final FirestoreService firestoreService;
  final String superAdminUid;

  const HospitalAdminManagementWidget({
    super.key,
    required this.firestoreService,
    required this.superAdminUid,
  });

  @override
  State<HospitalAdminManagementWidget> createState() => _HospitalAdminManagementWidgetState();
}

class _HospitalAdminManagementWidgetState extends State<HospitalAdminManagementWidget> {
  String _selectedHospitalIdFilter = 'ALL';

  void _openProvisionAdminDialog(List<HospitalModel> availableHospitals) {
    if (availableHospitals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one Hospital before provisioning a Hospital Admin.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final dialogFormKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final passwordController = TextEditingController();

    String selectedHospitalId = availableHospitals.first.id;
    bool isPasswordVisible = false;
    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (builderContext, setDialogState) {
            return AlertDialog(
              title: const Text('Provision Hospital Admin'),
              content: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: dialogFormKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Provision a new Hospital Administrator account. Credentials will be securely initialized.',
                          style: TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 16),

                        if (dialogError != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              dialogError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onErrorContainer,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Hospital Selection Dropdown
                        DropdownButtonFormField<String>(
                          initialValue: selectedHospitalId,
                          decoration: const InputDecoration(
                            labelText: 'Assigned Hospital *',
                            prefixIcon: Icon(Icons.local_hospital_outlined),
                          ),
                          items: availableHospitals.map((h) {
                            return DropdownMenuItem(
                              value: h.id,
                              child: Text('${h.name} (${h.hospitalCode})'),
                            );
                          }).toList(),
                          onChanged: isSubmitting
                              ? null
                              : (val) {
                                  if (val != null) {
                                    setDialogState(() {
                                      selectedHospitalId = val;
                                    });
                                  }
                                },
                        ),

                        const SizedBox(height: 14),

                        // Full Name
                        TextFormField(
                          controller: nameController,
                          enabled: !isSubmitting,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Full Name *',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter administrator full name.';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        // Email
                        TextFormField(
                          controller: emailController,
                          enabled: !isSubmitting,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email Address *',
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter email address.';
                            }
                            final emailRegex = RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$');
                            if (!emailRegex.hasMatch(val.trim())) {
                              return 'Please enter a valid email address.';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 14),

                        // Phone Number
                        TextFormField(
                          controller: phoneController,
                          enabled: !isSubmitting,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Initial Password
                        TextFormField(
                          controller: passwordController,
                          obscureText: !isPasswordVisible,
                          enabled: !isSubmitting,
                          decoration: InputDecoration(
                            labelText: 'Initial Password *',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(isPasswordVisible ? Icons.visibility_off : Icons.visibility),
                              onPressed: () {
                                setDialogState(() {
                                  isPasswordVisible = !isPasswordVisible;
                                });
                              },
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'Please enter password.';
                            }
                            if (val.length < 6) {
                              return 'Password must be at least 6 characters.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (!dialogFormKey.currentState!.validate()) return;
                          setDialogState(() {
                            isSubmitting = true;
                            dialogError = null;
                          });

                          try {
                            final newAdminUid = await widget.firestoreService.provisionHospitalAdminAccount(
                              email: emailController.text.trim(),
                              password: passwordController.text,
                              displayName: nameController.text.trim(),
                              phoneNumber: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
                              hospitalId: selectedHospitalId,
                              superAdminUid: widget.superAdminUid,
                            );

                            if (!mounted) return;
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }

                            _showProvisionSuccessDialog(
                              email: emailController.text.trim(),
                              password: passwordController.text,
                              uid: newAdminUid,
                            );
                          } catch (e) {
                            setDialogState(() {
                              isSubmitting = false;
                              dialogError = 'Provisioning failed: $e';
                            });
                          }
                        },
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.person_add_rounded),
                  label: const Text('Provision Admin'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showProvisionSuccessDialog({required String email, required String password, required String uid}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 12),
            Text('Account Provisioned'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Hospital Administrator account has been provisioned successfully:'),
            const SizedBox(height: 12),
            SelectableText('Email: $email\nPassword: $password\nUID: $uid'),
            const SizedBox(height: 12),
            const Text(
              'Please securely share these credentials with the Hospital Administrator.',
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _toggleAdminStatus(UserModel admin) {
    final isCurrentlyActive = admin.isActive;
    final targetStatus = isCurrentlyActive ? 'inactive' : 'active';
    final actionName = isCurrentlyActive ? 'Deactivate' : 'Activate';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$actionName Hospital Admin'),
        content: Text('Are you sure you want to $actionName ${admin.displayName} (${admin.email})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              try {
                await widget.firestoreService.setUserStatus(admin.uid, targetStatus);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Admin ${admin.displayName} is now $targetStatus.'),
                    backgroundColor: isCurrentlyActive ? Colors.orange.shade800 : Colors.green.shade800,
                  ),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed to update admin status: $e'), backgroundColor: Colors.red),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<HospitalModel>>(
      stream: widget.firestoreService.streamHospitals(),
      builder: (context, hospitalSnap) {
        final hospitals = hospitalSnap.data ?? [];
        final hospitalMap = {for (var h in hospitals) h.id: h};

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Section Header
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
                      'Hospital Admin Management',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Provision and manage facility administrators',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                FilledButton.icon(
                  onPressed: () => _openProvisionAdminDialog(hospitals),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Provision Admin'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.secondary,
                    foregroundColor: colorScheme.onSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Filter Bar
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    const Icon(Icons.filter_list_rounded, size: 20),
                    const SizedBox(width: 8),
                    const Text('Filter: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    Expanded(
                      child: DropdownButton<String>(
                        value: _selectedHospitalIdFilter,
                        isExpanded: true,
                        underline: const SizedBox(),
                        items: [
                          const DropdownMenuItem(value: 'ALL', child: Text('All Hospitals')),
                          ...hospitals.map((h) => DropdownMenuItem(
                                value: h.id,
                                child: Text('${h.name} (${h.hospitalCode})'),
                              )),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedHospitalIdFilter = val;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Admins List Stream
            StreamBuilder<List<UserModel>>(
              stream: widget.firestoreService.streamHospitalAdmins(
                  hospitalId: _selectedHospitalIdFilter,
                ),
                builder: (context, adminSnap) {
                  if (adminSnap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  if (adminSnap.hasError) {
                    return Card(
                      color: colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text('Error loading administrators: ${adminSnap.error}'),
                      ),
                    );
                  }

                  final admins = adminSnap.data ?? [];

                  if (admins.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.badge_outlined, size: 48, color: colorScheme.outline),
                            const SizedBox(height: 12),
                            Text(
                              'No Hospital Administrators found.',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Click "Provision Admin" to assign an administrator to a hospital.',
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
                    itemCount: admins.length,
                    itemBuilder: (context, index) {
                      final admin = admins[index];
                      final assignedHospital = admin.hospitalId != null ? hospitalMap[admin.hospitalId!] : null;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: colorScheme.secondaryContainer,
                            child: Icon(Icons.badge_rounded, color: colorScheme.onSecondaryContainer),
                          ),
                          title: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                admin.displayName.isNotEmpty ? admin.displayName : 'Hospital Admin',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: admin.isActive ? Colors.green.shade100 : Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  admin.isActive ? 'ACTIVE' : 'INACTIVE',
                                  style: TextStyle(
                                    color: admin.isActive ? Colors.green.shade900 : Colors.red.shade900,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Email: ${admin.email}'),
                              if (admin.phoneNumber != null && admin.phoneNumber!.isNotEmpty)
                                Text('Phone: ${admin.phoneNumber}'),
                              Text(
                                'Hospital: ${assignedHospital != null ? "${assignedHospital.name} (${assignedHospital.hospitalCode})" : (admin.hospitalId ?? "Unassigned")}',
                                style: TextStyle(fontWeight: FontWeight.w600, color: colorScheme.secondary),
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              admin.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                              color: admin.isActive ? Colors.red : Colors.green,
                            ),
                            tooltip: admin.isActive ? 'Deactivate Account' : 'Activate Account',
                            onPressed: () => _toggleAdminStatus(admin),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          );
        },
      );
  }
}

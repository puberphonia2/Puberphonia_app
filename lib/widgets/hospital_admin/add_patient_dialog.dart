import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/firestore_service.dart';

class AddPatientDialog extends StatefulWidget {
  final FirestoreService firestoreService;
  final String hospitalId;
  final String createdByUid;
  final UserModel? patientToEdit;
  final List<UserModel> availableDoctors;

  const AddPatientDialog({
    super.key,
    required this.firestoreService,
    required this.hospitalId,
    required this.createdByUid,
    this.patientToEdit,
    this.availableDoctors = const [],
  });

  @override
  State<AddPatientDialog> createState() => _AddPatientDialogState();
}

class _AddPatientDialogState extends State<AddPatientDialog> {
  final _formKey = GlobalKey<FormState>();

  // Patient Profile Controllers
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;

  // Credential Controllers (creation mode)
  late TextEditingController _emailController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;

  String _selectedGender = 'Unspecified';
  String? _selectedDoctorId;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.patientToEdit != null;

  @override
  void initState() {
    super.initState();
    final p = widget.patientToEdit;
    _nameController = TextEditingController(text: p?.displayName ?? '');
    _phoneController = TextEditingController(text: p?.phoneNumber ?? '');
    _addressController = TextEditingController(text: p?.address ?? '');
    _selectedGender = p?.gender ?? 'Unspecified';
    _selectedDoctorId = p?.assignedDoctorId;

    _emailController = TextEditingController(text: p?.email ?? '');
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_isEditing) {
      if (_passwordController.text != _confirmPasswordController.text) {
        setState(() {
          _errorMessage = 'Patient login password and confirmation password do not match.';
        });
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      if (_isEditing) {
        final patient = widget.patientToEdit!.copyWith(
          displayName: _nameController.text.trim(),
          phoneNumber: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          gender: _selectedGender,
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          assignedDoctorId: _selectedDoctorId,
        );

        await widget.firestoreService.updatePatientProfile(patient);
      } else {
        final newPatientUid = await widget.firestoreService.provisionPatientAccount(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          fullName: _nameController.text.trim(),
          phoneNumber: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          gender: _selectedGender,
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          assignedDoctorId: _selectedDoctorId,
          hospitalId: widget.hospitalId,
          createdByUid: widget.createdByUid,
        );

        debugPrint('Successfully provisioned patient account UID: $newPatientUid');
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

    final dialogWidth = media.size.width > 600 ? 600.0 : media.size.width * 0.92;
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
                    child: Icon(_isEditing ? Icons.edit_note_rounded : Icons.person_add_rounded, color: colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit Patient Profile' : 'Register New Patient',
                          style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _isEditing
                              ? 'Update patient details and doctor assignment'
                              : 'Create patient profile and credentials',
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

              // Form Content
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
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded, color: colorScheme.onErrorContainer),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // SECTION 1: PATIENT PROFILE
                        Text(
                          '1. Patient Profile Details',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                        ),
                        const SizedBox(height: 12),

                        // Full Name & Phone
                        if (isCompact) ...[
                          TextFormField(
                            controller: _nameController,
                            enabled: !_isSubmitting,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Full Name *',
                              hintText: 'John Doe',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Full name is required.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              hintText: '+1 555-0199',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ] else ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _nameController,
                                  enabled: !_isSubmitting,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Full Name *',
                                    hintText: 'John Doe',
                                    prefixIcon: Icon(Icons.person_outline_rounded),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) return 'Full name is required.';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _phoneController,
                                  enabled: !_isSubmitting,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Phone Number',
                                    hintText: '+1 555-0199',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 14),

                        // Gender & Assigned Doctor Row
                        if (isCompact) ...[
                          DropdownButtonFormField<String>(
                            initialValue: _selectedGender,
                            decoration: const InputDecoration(
                              labelText: 'Gender',
                              prefixIcon: Icon(Icons.wc_rounded),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Unspecified', child: Text('Unspecified')),
                              DropdownMenuItem(value: 'Male', child: Text('Male')),
                              DropdownMenuItem(value: 'Female', child: Text('Female')),
                              DropdownMenuItem(value: 'Other', child: Text('Other')),
                            ],
                            onChanged: _isSubmitting
                                ? null
                                : (val) {
                                    if (val != null) setState(() => _selectedGender = val);
                                  },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            initialValue: widget.availableDoctors.any((d) => d.uid == _selectedDoctorId) ? _selectedDoctorId : null,
                            decoration: const InputDecoration(
                              labelText: 'Assigned Doctor',
                              prefixIcon: Icon(Icons.medical_services_outlined),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Unassigned', style: TextStyle(color: Colors.grey)),
                              ),
                              ...widget.availableDoctors.map((doc) {
                                return DropdownMenuItem<String?>(
                                  value: doc.uid,
                                  child: Text(doc.displayName.isNotEmpty ? doc.displayName : doc.email),
                                );
                              }),
                            ],
                            onChanged: _isSubmitting ? null : (val) => setState(() => _selectedDoctorId = val),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _selectedGender,
                                  decoration: const InputDecoration(
                                    labelText: 'Gender',
                                    prefixIcon: Icon(Icons.wc_rounded),
                                  ),
                                  items: const [
                                    DropdownMenuItem(value: 'Unspecified', child: Text('Unspecified')),
                                    DropdownMenuItem(value: 'Male', child: Text('Male')),
                                    DropdownMenuItem(value: 'Female', child: Text('Female')),
                                    DropdownMenuItem(value: 'Other', child: Text('Other')),
                                  ],
                                  onChanged: _isSubmitting
                                      ? null
                                      : (val) {
                                          if (val != null) setState(() => _selectedGender = val);
                                        },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String?>(
                                  initialValue: widget.availableDoctors.any((d) => d.uid == _selectedDoctorId) ? _selectedDoctorId : null,
                                  decoration: const InputDecoration(
                                    labelText: 'Assigned Doctor',
                                    prefixIcon: Icon(Icons.medical_services_outlined),
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text('Unassigned', style: TextStyle(color: Colors.grey)),
                                    ),
                                    ...widget.availableDoctors.map((doc) {
                                      return DropdownMenuItem<String?>(
                                        value: doc.uid,
                                        child: Text(doc.displayName.isNotEmpty ? doc.displayName : doc.email),
                                      );
                                    }),
                                  ],
                                  onChanged: _isSubmitting ? null : (val) => setState(() => _selectedDoctorId = val),
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 14),

                        // Address Field
                        TextFormField(
                          controller: _addressController,
                          enabled: !_isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Residential Address',
                            hintText: '123 Main St, Apt 4',
                            prefixIcon: Icon(Icons.home_outlined),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // SECTION 2: PATIENT LOGIN CREDENTIALS
                        if (!_isEditing) ...[
                          const Divider(height: 24),
                          Text(
                            '2. Patient Login Credentials',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Provide login credentials for the patient in Firebase Auth.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),

                          TextFormField(
                            controller: _emailController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Patient Email Address *',
                              hintText: 'patient@example.com',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Patient email is required.';
                              final emailRegex = RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$');
                              if (!emailRegex.hasMatch(val.trim())) return 'Please enter a valid email address.';
                              return null;
                            },
                          ),

                          const SizedBox(height: 14),

                          if (isCompact) ...[
                            TextFormField(
                              controller: _passwordController,
                              obscureText: !_isPasswordVisible,
                              enabled: !_isSubmitting,
                              decoration: InputDecoration(
                                labelText: 'Temporary Password *',
                                hintText: 'Min 6 characters',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(_isPasswordVisible ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.isEmpty) return 'Password is required.';
                                if (val.length < 6) return 'Min 6 characters required.';
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _confirmPasswordController,
                              obscureText: !_isConfirmPasswordVisible,
                              enabled: !_isSubmitting,
                              decoration: InputDecoration(
                                labelText: 'Confirm Password *',
                                prefixIcon: const Icon(Icons.lock_clock_outlined),
                                suffixIcon: IconButton(
                                  icon: Icon(_isConfirmPasswordVisible ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
                                ),
                              ),
                              validator: (val) {
                                if (val == null || val.isEmpty) return 'Confirm password.';
                                if (val != _passwordController.text) return 'Passwords do not match.';
                                return null;
                              },
                            ),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _passwordController,
                                    obscureText: !_isPasswordVisible,
                                    enabled: !_isSubmitting,
                                    decoration: InputDecoration(
                                      labelText: 'Temporary Password *',
                                      hintText: 'Min 6 characters',
                                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                                      suffixIcon: IconButton(
                                        icon: Icon(_isPasswordVisible ? Icons.visibility_off : Icons.visibility),
                                        onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.isEmpty) return 'Password is required.';
                                      if (val.length < 6) return 'Min 6 characters required.';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _confirmPasswordController,
                                    obscureText: !_isConfirmPasswordVisible,
                                    enabled: !_isSubmitting,
                                    decoration: InputDecoration(
                                      labelText: 'Confirm Password *',
                                      prefixIcon: const Icon(Icons.lock_clock_outlined),
                                      suffixIcon: IconButton(
                                        icon: Icon(_isConfirmPasswordVisible ? Icons.visibility_off : Icons.visibility),
                                        onPressed: () => setState(() => _isConfirmPasswordVisible = !_isConfirmPasswordVisible),
                                      ),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.isEmpty) return 'Confirm password.';
                                      if (val != _passwordController.text) return 'Passwords do not match.';
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              const Divider(height: 16),

              // Actions Row (Wrapped)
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
                    label: Text(_isEditing ? 'Save Changes' : 'Create Patient Account'),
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

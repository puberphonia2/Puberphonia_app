import 'package:flutter/material.dart';
import '../../models/hospital_model.dart';
import '../../services/firestore_service.dart';

class AddHospitalDialog extends StatefulWidget {
  final FirestoreService firestoreService;
  final String superAdminUid;
  final HospitalModel? hospitalToEdit;

  const AddHospitalDialog({
    super.key,
    required this.firestoreService,
    required this.superAdminUid,
    this.hospitalToEdit,
  });

  @override
  State<AddHospitalDialog> createState() => _AddHospitalDialogState();
}

class _AddHospitalDialogState extends State<AddHospitalDialog> {
  final _formKey = GlobalKey<FormState>();

  // Hospital Details Controllers
  late TextEditingController _nameController;
  late TextEditingController _codeController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _countryController;

  // Hospital Admin Credentials Controllers (for creation)
  late TextEditingController _adminNameController;
  late TextEditingController _adminEmailController;
  late TextEditingController _adminPasswordController;
  late TextEditingController _confirmPasswordController;

  bool _isActive = true;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.hospitalToEdit != null;

  @override
  void initState() {
    super.initState();
    final h = widget.hospitalToEdit;
    _nameController = TextEditingController(text: h?.name ?? '');
    _codeController = TextEditingController(text: h?.hospitalCode ?? '');
    _emailController = TextEditingController(text: h?.contactEmail ?? '');
    _phoneController = TextEditingController(text: h?.contactPhone ?? '');
    _addressController = TextEditingController(text: h?.address ?? '');
    _cityController = TextEditingController(text: h?.city ?? '');
    _stateController = TextEditingController(text: h?.state ?? '');
    _countryController = TextEditingController(text: h?.country ?? 'USA');
    _isActive = h?.isActive ?? true;

    _adminNameController = TextEditingController();
    _adminEmailController = TextEditingController();
    _adminPasswordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    _adminNameController.dispose();
    _adminEmailController.dispose();
    _adminPasswordController.dispose();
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

    final code = _codeController.text.trim().toUpperCase();

    if (!_isEditing) {
      if (_adminPasswordController.text != _confirmPasswordController.text) {
        setState(() {
          _errorMessage = 'Admin password and confirmation password do not match.';
        });
        return;
      }
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      if (_isEditing) {
        final hospital = widget.hospitalToEdit!.copyWith(
          name: _nameController.text.trim(),
          hospitalCode: code,
          contactEmail: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
          contactPhone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
          state: _stateController.text.trim().isEmpty ? null : _stateController.text.trim(),
          country: _countryController.text.trim().isEmpty ? null : _countryController.text.trim(),
          status: _isActive ? 'active' : 'inactive',
        );

        await widget.firestoreService.updateHospital(hospital);
      } else {
        final result = await widget.firestoreService.createHospitalWithAdmin(
          name: _nameController.text.trim(),
          hospitalCode: code,
          contactEmail: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
          contactPhone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
          address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
          city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
          state: _stateController.text.trim().isEmpty ? null : _stateController.text.trim(),
          country: _countryController.text.trim().isEmpty ? null : _countryController.text.trim(),
          status: _isActive ? 'active' : 'inactive',
          adminFullName: _adminNameController.text.trim(),
          adminEmail: _adminEmailController.text.trim(),
          adminPassword: _adminPasswordController.text,
          superAdminUid: widget.superAdminUid,
        );

        debugPrint('Successfully created hospital: ${result['hospitalId']} and admin: ${result['adminUid']}');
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
              // Header
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(_isEditing ? Icons.edit_location_alt_rounded : Icons.add_business_rounded, color: colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'Edit Hospital Facility' : 'Register Hospital & Provision Admin',
                          style: (isCompact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _isEditing
                              ? 'Update hospital facility details'
                              : 'Create hospital and initialize admin account',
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

                        // SECTION 1: HOSPITAL DETAILS
                        Text(
                          '1. Hospital Facility Details',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                        ),
                        const SizedBox(height: 12),

                        if (isCompact) ...[
                          TextFormField(
                            controller: _nameController,
                            enabled: !_isSubmitting,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Hospital Name *',
                              hintText: 'General Voice Clinic',
                              prefixIcon: Icon(Icons.business_rounded),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Hospital name is required.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _codeController,
                            enabled: !_isSubmitting,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Hospital Code *',
                              hintText: 'GVC01',
                              prefixIcon: Icon(Icons.tag_rounded),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'Code is required.';
                              if (val.trim().length < 2) return 'Min 2 characters.';
                              return null;
                            },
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
                                    labelText: 'Hospital Name *',
                                    hintText: 'e.g., General Voice Clinic',
                                    prefixIcon: Icon(Icons.business_rounded),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) return 'Hospital name is required.';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _codeController,
                                  enabled: !_isSubmitting,
                                  textCapitalization: TextCapitalization.characters,
                                  decoration: const InputDecoration(
                                    labelText: 'Hospital Code *',
                                    hintText: 'e.g., GVC01',
                                    prefixIcon: Icon(Icons.tag_rounded),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) return 'Code is required.';
                                    if (val.trim().length < 2) return 'Min 2 characters.';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 14),

                        if (isCompact) ...[
                          TextFormField(
                            controller: _emailController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Hospital Email',
                              hintText: 'info@hospital.com',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            enabled: !_isSubmitting,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Contact Phone',
                              hintText: '+1 555-0192',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ] else ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _emailController,
                                  enabled: !_isSubmitting,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: const InputDecoration(
                                    labelText: 'Hospital Email',
                                    hintText: 'info@hospital.com',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _phoneController,
                                  enabled: !_isSubmitting,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Contact Phone',
                                    hintText: '+1 555-0192',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],

                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _addressController,
                          enabled: !_isSubmitting,
                          decoration: const InputDecoration(
                            labelText: 'Street Address',
                            hintText: '123 Medical Center Way',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                        ),

                        const SizedBox(height: 14),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _cityController,
                                enabled: !_isSubmitting,
                                decoration: const InputDecoration(
                                  labelText: 'City',
                                  hintText: 'New York',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _stateController,
                                enabled: !_isSubmitting,
                                decoration: const InputDecoration(
                                  labelText: 'State',
                                  hintText: 'NY',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _countryController,
                                enabled: !_isSubmitting,
                                decoration: const InputDecoration(
                                  labelText: 'Country',
                                  hintText: 'USA',
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 14),

                        Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerHigh,
                          child: SwitchListTile(
                            title: const Text('Hospital Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            subtitle: Text(_isActive ? 'Facility is Active' : 'Facility is Inactive', style: theme.textTheme.bodySmall),
                            value: _isActive,
                            onChanged: _isSubmitting ? null : (val) => setState(() => _isActive = val),
                            activeTrackColor: Colors.green,
                          ),
                        ),

                        const SizedBox(height: 20),

                        if (!_isEditing) ...[
                          const Divider(height: 24),
                          Text(
                            '2. Hospital Admin Credentials',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Provide login credentials for the facility administrator.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),

                          if (isCompact) ...[
                            TextFormField(
                              controller: _adminNameController,
                              enabled: !_isSubmitting,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Admin Full Name *',
                                hintText: 'Dr. Sarah Jenkins',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) return 'Admin full name is required.';
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _adminEmailController,
                              enabled: !_isSubmitting,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Admin Email *',
                                hintText: 'sarah@hospital.com',
                                prefixIcon: Icon(Icons.mark_email_read_outlined),
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) return 'Admin email is required.';
                                return null;
                              },
                            ),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _adminNameController,
                                    enabled: !_isSubmitting,
                                    textCapitalization: TextCapitalization.words,
                                    decoration: const InputDecoration(
                                      labelText: 'Admin Full Name *',
                                      hintText: 'Dr. Sarah Jenkins',
                                      prefixIcon: Icon(Icons.person_outline_rounded),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) return 'Admin full name is required.';
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _adminEmailController,
                                    enabled: !_isSubmitting,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      labelText: 'Admin Email *',
                                      hintText: 'sarah@hospital.com',
                                      prefixIcon: Icon(Icons.mark_email_read_outlined),
                                    ),
                                    validator: (val) {
                                      if (val == null || val.trim().isEmpty) return 'Admin email is required.';
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 14),

                          if (isCompact) ...[
                            TextFormField(
                              controller: _adminPasswordController,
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
                                if (val.length < 6) return 'Min 6 characters.';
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
                                if (val != _adminPasswordController.text) return 'Passwords do not match.';
                                return null;
                              },
                            ),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _adminPasswordController,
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
                                      if (val.length < 6) return 'Min 6 characters.';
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
                                      if (val != _adminPasswordController.text) return 'Passwords do not match.';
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
                    label: Text(_isEditing ? 'Save Changes' : 'Create Hospital & Admin'),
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

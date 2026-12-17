import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import '../core/constants/user_roles.dart';

/// Firebase connection verification and system status screen.
class ConnectionVerificationScreen extends StatefulWidget {
  final FirebaseInitResult? initialResult;

  const ConnectionVerificationScreen({super.key, this.initialResult});

  @override
  State<ConnectionVerificationScreen> createState() => _ConnectionVerificationScreenState();
}

class _ConnectionVerificationScreenState extends State<ConnectionVerificationScreen> {
  late Future<FirebaseInitResult> _initFuture;

  @override
  void initState() {
    super.initState();
    if (widget.initialResult != null) {
      _initFuture = Future.value(widget.initialResult);
    } else {
      _initFuture = FirebaseService.initialize();
    }
  }

  void _retryConnection() {
    setState(() {
      _initFuture = FirebaseService.initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Puberphonia Voice Therapy',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: FutureBuilder<FirebaseInitResult>(
          future: _initFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 24),
                    Text(
                      'Initializing Firebase Services...',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              );
            }

            final result = snapshot.data ??
                const FirebaseInitResult(
                  isSuccess: false,
                  appName: 'Unknown',
                  projectId: 'Unknown',
                  errorMessage: 'No initialization result received.',
                );

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Branding Header
                  Card(
                    color: colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          Icon(
                            Icons.record_voice_over_rounded,
                            size: 56,
                            color: colorScheme.onPrimaryContainer,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Puberphonia Voice Therapy',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colorScheme.onPrimaryContainer,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Application Foundation & Firebase Integration',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onPrimaryContainer.withAlpha(204),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Connection Status Section
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                result.isSuccess ? Icons.check_circle : Icons.error,
                                color: result.isSuccess ? Colors.green : colorScheme.error,
                                size: 28,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  result.isSuccess
                                      ? 'Firebase Connected Successfully'
                                      : 'Firebase Initialization Failed',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: result.isSuccess ? Colors.green.shade800 : colorScheme.error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),

                          _buildStatusItem(
                            context: context,
                            label: 'Firebase Core App',
                            value: result.appName,
                            isOk: result.isSuccess,
                            icon: Icons.cloud_done_rounded,
                          ),
                          _buildStatusItem(
                            context: context,
                            label: 'Project ID',
                            value: result.projectId,
                            isOk: result.projectId.isNotEmpty && result.projectId != 'Unknown',
                            icon: Icons.fingerprint_rounded,
                          ),
                          _buildStatusItem(
                            context: context,
                            label: 'Firebase Authentication',
                            value: result.authResolved ? 'Resolved & Ready' : 'Unavailable',
                            isOk: result.authResolved,
                            icon: Icons.lock_person_rounded,
                          ),
                          _buildStatusItem(
                            context: context,
                            label: 'Cloud Firestore',
                            value: result.firestoreResolved ? 'Resolved & Ready' : 'Unavailable',
                            isOk: result.firestoreResolved,
                            icon: Icons.storage_rounded,
                          ),

                          if (!result.isSuccess && result.errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: SelectableText(
                                'Error Details: ${result.errorMessage}',
                                style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _retryConnection,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Re-verify Firebase Connection'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Role Architecture Section
                  Text(
                    'Application Role Architecture',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),

                  _buildRoleCard(
                    context: context,
                    role: UserRole.superAdmin,
                    icon: Icons.admin_panel_settings_rounded,
                    description: 'System-wide administrative access to manage hospitals and system settings.',
                  ),
                  _buildRoleCard(
                    context: context,
                    role: UserRole.hospitalAdmin,
                    icon: Icons.local_hospital_rounded,
                    description: 'Hospital-level administration to manage hospital staff, doctors, and patients.',
                  ),
                  _buildRoleCard(
                    context: context,
                    role: UserRole.doctor,
                    icon: Icons.medical_services_rounded,
                    description: 'Clinical access to assign exercises, monitor patient progress, and provide feedback.',
                  ),
                  _buildRoleCard(
                    context: context,
                    role: UserRole.patient,
                    icon: Icons.person_rounded,
                    description: 'Patient access to view assigned voice exercises, record therapy sessions, and review history.',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatusItem({
    required BuildContext context,
    required String label,
    required String value,
    required bool isOk,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: isOk ? Colors.green.shade700 : theme.colorScheme.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required BuildContext context,
    required UserRole role,
    required IconData icon,
    required String description,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Icon(icon, color: theme.colorScheme.onSecondaryContainer),
        ),
        title: Text(
          role.label,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(description),
      ),
    );
  }
}

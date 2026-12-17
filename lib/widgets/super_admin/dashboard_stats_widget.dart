import 'package:flutter/material.dart';
import '../../services/firestore_service.dart';

class DashboardStatsWidget extends StatelessWidget {
  final FirestoreService firestoreService;

  const DashboardStatsWidget({
    super.key,
    required this.firestoreService,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<SystemStats>(
      stream: firestoreService.streamSystemStats(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 16),
                    Text('Loading live system statistics...', style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return Card(
            color: colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: colorScheme.onErrorContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Error loading statistics: ${snapshot.error}',
                      style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final stats = snapshot.data ??
            const SystemStats(
              totalHospitals: 0,
              activeHospitals: 0,
              totalHospitalAdmins: 0,
              totalDoctors: 0,
              totalPatients: 0,
            );

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 600;
            return GridView.count(
              crossAxisCount: isWide ? 5 : 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: isWide ? 1.4 : 1.75,
              children: [
                _buildStatCard(
                  context,
                  title: 'Total Hospitals',
                  value: '${stats.totalHospitals}',
                  subtitle: '${stats.activeHospitals} Active',
                  icon: Icons.local_hospital_rounded,
                  color: colorScheme.primary,
                  backgroundColor: colorScheme.primaryContainer,
                  textColor: colorScheme.onPrimaryContainer,
                ),
                _buildStatCard(
                  context,
                  title: 'Active Facilities',
                  value: '${stats.activeHospitals}',
                  subtitle: 'Operational',
                  icon: Icons.domain_rounded,
                  color: Colors.green.shade700,
                  backgroundColor: Colors.green.shade50,
                  textColor: Colors.green.shade900,
                ),
                _buildStatCard(
                  context,
                  title: 'Hospital Admins',
                  value: '${stats.totalHospitalAdmins}',
                  subtitle: 'Facility Admins',
                  icon: Icons.admin_panel_settings_rounded,
                  color: colorScheme.secondary,
                  backgroundColor: colorScheme.secondaryContainer,
                  textColor: colorScheme.onSecondaryContainer,
                ),
                _buildStatCard(
                  context,
                  title: 'Total Doctors',
                  value: '${stats.totalDoctors}',
                  subtitle: 'Clinical Staff',
                  icon: Icons.medical_services_rounded,
                  color: colorScheme.tertiary,
                  backgroundColor: colorScheme.tertiaryContainer,
                  textColor: colorScheme.onTertiaryContainer,
                ),
                _buildStatCard(
                  context,
                  title: 'Total Patients',
                  value: '${stats.totalPatients}',
                  subtitle: 'Voice Users',
                  icon: Icons.people_rounded,
                  color: colorScheme.outline,
                  backgroundColor: colorScheme.surfaceContainerHigh,
                  textColor: colorScheme.onSurface,
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color backgroundColor,
    required Color textColor,
  }) {
    final theme = Theme.of(context);
    return Card(
      color: backgroundColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 20),
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              subtitle,
              style: theme.textTheme.labelSmall?.copyWith(
                color: textColor.withAlpha(180),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

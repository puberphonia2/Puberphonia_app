/// Enum representing the four user roles in the Puberphonia Voice Therapy Application.
/// Uses 'admin' as the Hospital Admin key matching established Firestore user document convention,
/// while remaining backwards-compatible with 'hospitalAdmin' and 'hospital_admin'.
enum UserRole {
  superAdmin('superAdmin', 'Super Admin'),
  hospitalAdmin('admin', 'Hospital Admin'),
  doctor('doctor', 'Doctor'),
  patient('patient', 'Patient');

  final String key;
  final String label;

  const UserRole(this.key, this.label);

  static UserRole fromString(String? key) {
    if (key == null) return UserRole.patient;
    switch (key) {
      case 'superAdmin':
      case 'super_admin':
      case 'superadmin':
        return UserRole.superAdmin;
      case 'admin':
      case 'hospitalAdmin':
      case 'hospital_admin':
      case 'hospitaladmin':
        return UserRole.hospitalAdmin;
      case 'doctor':
        return UserRole.doctor;
      case 'patient':
      default:
        return UserRole.patient;
    }
  }

  bool get isSuperAdmin => this == UserRole.superAdmin;
  bool get isHospitalAdmin => this == UserRole.hospitalAdmin;
  bool get isDoctor => this == UserRole.doctor;
  bool get isPatient => this == UserRole.patient;
}

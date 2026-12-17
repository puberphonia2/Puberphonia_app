import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model representing a Hospital organization in the Puberphonia Voice Therapy application.
class HospitalModel {
  final String id;
  final String name;
  final String hospitalCode;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? contactEmail;
  final String? contactPhone;
  final String status; // 'active' or 'inactive'
  final String? adminUid;
  final List<String> adminUids;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const HospitalModel({
    required this.id,
    required this.name,
    required this.hospitalCode,
    this.address,
    this.city,
    this.state,
    this.country,
    this.contactEmail,
    this.contactPhone,
    this.status = 'active',
    this.adminUid,
    this.adminUids = const [],
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  bool get isActive => status.toLowerCase() == 'active';
  String get hospitalId => id;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'hospitalCode': hospitalCode,
      'address': address,
      'city': city,
      'state': state,
      'country': country,
      'contactEmail': contactEmail,
      'email': contactEmail,
      'contactPhone': contactPhone,
      'contactNumber': contactPhone,
      'status': status,
      'adminUid': adminUid,
      'adminUids': adminUids,
      'createdBy': createdBy,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory HospitalModel.fromMap(Map<String, dynamic> map, String documentId) {
    String statusStr = 'active';
    if (map.containsKey('status')) {
      statusStr = map['status'] as String? ?? 'active';
    } else if (map.containsKey('isActive')) {
      statusStr = (map['isActive'] as bool? ?? true) ? 'active' : 'inactive';
    }

    final adminUidsList = List<String>.from(map['adminUids'] as List? ?? []);
    final primaryAdminUid = map['adminUid'] as String? ?? (adminUidsList.isNotEmpty ? adminUidsList.first : null);

    return HospitalModel(
      id: documentId,
      name: map['name'] as String? ?? '',
      hospitalCode: map['hospitalCode'] as String? ?? documentId.substring(0, 6).toUpperCase(),
      address: map['address'] as String?,
      city: map['city'] as String?,
      state: map['state'] as String?,
      country: map['country'] as String?,
      contactEmail: map['contactEmail'] as String? ?? map['email'] as String?,
      contactPhone: map['contactPhone'] as String? ?? map['contactNumber'] as String?,
      status: statusStr,
      adminUid: primaryAdminUid,
      adminUids: adminUidsList,
      createdBy: map['createdBy'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory HospitalModel.fromDocumentSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return HospitalModel.fromMap(data, doc.id);
  }

  HospitalModel copyWith({
    String? id,
    String? name,
    String? hospitalCode,
    String? address,
    String? city,
    String? state,
    String? country,
    String? contactEmail,
    String? contactPhone,
    String? status,
    String? adminUid,
    List<String>? adminUids,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return HospitalModel(
      id: id ?? this.id,
      name: name ?? this.name,
      hospitalCode: hospitalCode ?? this.hospitalCode,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      country: country ?? this.country,
      contactEmail: contactEmail ?? this.contactEmail,
      contactPhone: contactPhone ?? this.contactPhone,
      status: status ?? this.status,
      adminUid: adminUid ?? this.adminUid,
      adminUids: adminUids ?? this.adminUids,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

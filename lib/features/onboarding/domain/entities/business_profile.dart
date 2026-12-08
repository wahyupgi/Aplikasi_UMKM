/// Entitas profil usaha tunggal pada `business_profiles`.
class BusinessProfile {
  const BusinessProfile({
    required this.id,
    required this.businessName,
    required this.ownerName,
    required this.businessType,
    this.address,
    this.phone,
    this.logoPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String businessName;
  final String ownerName;
  final String businessType;
  final String? address;
  final String? phone;
  final String? logoPath;
  final String createdAt;
  final String updatedAt;

  factory BusinessProfile.fromMap(Map<String, Object?> map) {
    return BusinessProfile(
      id: map['id'] as String,
      businessName: map['business_name'] as String,
      ownerName: map['owner_name'] as String,
      businessType: map['business_type'] as String,
      address: map['address'] as String?,
      phone: map['phone'] as String?,
      logoPath: map['logo_path'] as String?,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'business_name': businessName,
      'owner_name': ownerName,
      'business_type': businessType,
      'address': address,
      'phone': phone,
      'logo_path': logoPath,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

/// DTO pengisian onboarding awal usaha.
class OnboardingSubmission {
  const OnboardingSubmission({
    required this.businessName,
    required this.ownerName,
    required this.businessType,
    this.address,
    this.phone,
    this.logoPath,
    this.initialCapital = 0,
    this.taxEnabled = true,
    this.taxLabel = 'Pajak',
    this.taxRateBps = 1000,
    this.enablePin = false,
    this.pin,
    this.loadDemoData = false,
  });

  final String businessName;
  final String ownerName;
  final String businessType;
  final String? address;
  final String? phone;
  final String? logoPath;
  final int initialCapital;
  final bool taxEnabled;
  final String taxLabel;
  final int taxRateBps;
  final bool enablePin;
  final String? pin;
  final bool loadDemoData;
}

class DonationHistoryModel {
  final String id;
  final String userId;
  final String bloodType;
  final DateTime donationDate;
  final String hospitalName;
  final int unitsDonated;
  final bool isEligible;
  final String? eligibilityReason;
  final DateTime createdAt;

  DonationHistoryModel({
    required this.id,
    required this.userId,
    required this.bloodType,
    required this.donationDate,
    required this.hospitalName,
    required this.unitsDonated,
    required this.isEligible,
    this.eligibilityReason,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'bloodType': bloodType,
      'donationDate': donationDate.toIso8601String(),
      'hospitalName': hospitalName,
      'unitsDonated': unitsDonated,
      'isEligible': isEligible,
      'eligibilityReason': eligibilityReason,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory DonationHistoryModel.fromMap(Map<String, dynamic> map, String id) {
    return DonationHistoryModel(
      id: id,
      userId: map['userId'] ?? '',
      bloodType: map['bloodType'] ?? '',
      donationDate: map['donationDate'] != null
          ? DateTime.parse(map['donationDate'])
          : DateTime.now(),
      hospitalName: map['hospitalName'] ?? '',
      unitsDonated: map['unitsDonated'] ?? 1,
      isEligible: map['isEligible'] ?? false,
      eligibilityReason: map['eligibilityReason'],
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
    );
  }
}


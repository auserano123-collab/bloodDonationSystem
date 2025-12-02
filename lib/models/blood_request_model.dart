import 'volunteer_model.dart';

class BloodRequestModel {
  final String id;
  final String userId;
  final String patientName;
  final String bloodType;
  final int unitsRequired;
  final String hospitalName;
  final String hospitalAddress;
  final String contactNumber;
  final DateTime requiredDate;
  final String? additionalNotes;
  final DateTime createdAt;
  final bool isEligible;
  final String? eligibilityReason;
  final Map<String, VolunteerModel> volunteers; // userId -> VolunteerModel

  BloodRequestModel({
    required this.id,
    required this.userId,
    required this.patientName,
    required this.bloodType,
    required this.unitsRequired,
    required this.hospitalName,
    required this.hospitalAddress,
    required this.contactNumber,
    required this.requiredDate,
    this.additionalNotes,
    required this.createdAt,
    required this.isEligible,
    this.eligibilityReason,
    Map<String, VolunteerModel>? volunteers,
  }) : volunteers = volunteers ?? {};

  // Get count of active volunteers (not yet donated)
  int get activeVolunteerCount => volunteers.values.where((v) => !v.hasDonated).length;

  // Get count of completed donations
  int get completedDonationCount => volunteers.values.where((v) => v.hasDonated).length;

  Map<String, dynamic> toMap() {
    final volunteersMap = <String, dynamic>{};
    volunteers.forEach((key, volunteer) {
      volunteersMap[key] = volunteer.toMap();
    });

    return {
      'id': id,
      'userId': userId,
      'patientName': patientName,
      'bloodType': bloodType,
      'unitsRequired': unitsRequired,
      'hospitalName': hospitalName,
      'hospitalAddress': hospitalAddress,
      'contactNumber': contactNumber,
      'requiredDate': requiredDate.toIso8601String(),
      'additionalNotes': additionalNotes,
      'createdAt': createdAt.toIso8601String(),
      'isEligible': isEligible,
      'eligibilityReason': eligibilityReason,
      'volunteers': volunteersMap,
    };
  }

  factory BloodRequestModel.fromMap(Map<String, dynamic> map, String id) {
    final volunteersMap = <String, VolunteerModel>{};
    if (map['volunteers'] != null) {
      final volunteersData = map['volunteers'] as Map<dynamic, dynamic>;
      volunteersData.forEach((key, value) {
        try {
          volunteersMap[key.toString()] = VolunteerModel.fromMap(
            Map<String, dynamic>.from(value as Map),
          );
        } catch (e) {
          // Skip invalid volunteer entries
        }
      });
    }

    return BloodRequestModel(
      id: id,
      userId: map['userId'] ?? '',
      patientName: map['patientName'] ?? '',
      bloodType: map['bloodType'] ?? '',
      unitsRequired: map['unitsRequired'] ?? 1,
      hospitalName: map['hospitalName'] ?? '',
      hospitalAddress: map['hospitalAddress'] ?? '',
      contactNumber: map['contactNumber'] ?? '',
      requiredDate: map['requiredDate'] != null
          ? DateTime.parse(map['requiredDate'])
          : DateTime.now(),
      additionalNotes: map['additionalNotes'],
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : DateTime.now(),
      isEligible: map['isEligible'] ?? false,
      eligibilityReason: map['eligibilityReason'],
      volunteers: volunteersMap,
    );
  }
}


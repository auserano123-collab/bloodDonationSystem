class VolunteerModel {
  final String userId;
  final String userName;
  final String userBloodType;
  final DateTime appliedAt;
  final bool hasDonated;
  final DateTime? donatedAt;
  final String? donationNotes;

  VolunteerModel({
    required this.userId,
    required this.userName,
    required this.userBloodType,
    required this.appliedAt,
    this.hasDonated = false,
    this.donatedAt,
    this.donationNotes,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userBloodType': userBloodType,
      'appliedAt': appliedAt.toIso8601String(),
      'hasDonated': hasDonated,
      'donatedAt': donatedAt?.toIso8601String(),
      'donationNotes': donationNotes,
    };
  }

  factory VolunteerModel.fromMap(Map<String, dynamic> map) {
    return VolunteerModel(
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      userBloodType: map['userBloodType'] ?? '',
      appliedAt: map['appliedAt'] != null
          ? DateTime.parse(map['appliedAt'])
          : DateTime.now(),
      hasDonated: map['hasDonated'] ?? false,
      donatedAt: map['donatedAt'] != null
          ? DateTime.parse(map['donatedAt'])
          : null,
      donationNotes: map['donationNotes'],
    );
  }

  VolunteerModel copyWith({
    String? userId,
    String? userName,
    String? userBloodType,
    DateTime? appliedAt,
    bool? hasDonated,
    DateTime? donatedAt,
    String? donationNotes,
  }) {
    return VolunteerModel(
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userBloodType: userBloodType ?? this.userBloodType,
      appliedAt: appliedAt ?? this.appliedAt,
      hasDonated: hasDonated ?? this.hasDonated,
      donatedAt: donatedAt ?? this.donatedAt,
      donationNotes: donationNotes ?? this.donationNotes,
    );
  }
}


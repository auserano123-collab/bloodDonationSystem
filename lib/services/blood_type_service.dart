class BloodTypeService {
  // Simple matching: only same blood type can donate
  static bool canDonateTo({
    required String donorBloodType,
    required String recipientBloodType,
  }) {
    return donorBloodType == recipientBloodType;
  }

  // Get list of compatible blood types for a recipient (only same type)
  static List<String> getCompatibleDonors(String recipientBloodType) {
    return [recipientBloodType];
  }

  // Get description of blood type compatibility
  static String getCompatibilityDescription(String bloodType) {
    return 'Can only donate to: $bloodType';
  }
}


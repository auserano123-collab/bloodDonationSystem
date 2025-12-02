import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/blood_request_model.dart';
import '../models/donation_history_model.dart';
import '../models/volunteer_model.dart';
import '../models/user_model.dart';
import 'blood_type_service.dart';

class FirestoreService {
  static const String _databaseURL = 'https://blooddonation-15e81-default-rtdb.firebaseio.com';
  
  DatabaseReference get _database {
    return FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: _databaseURL,
    ).ref();
  }

  // Make _database accessible for browse requests
  DatabaseReference get database => _database;

  // Blood Requests
  Future<String> createBloodRequest(BloodRequestModel request) async {
    try {
      final requestRef = _database.child('blood_requests').push();
      await requestRef.set({
        ...request.toMap(),
        'id': requestRef.key,
      });
      return requestRef.key!;
    } catch (e) {
      throw 'Error creating blood request: $e';
    }
  }

  Stream<List<BloodRequestModel>> getBloodRequests(String userId) {
    return _database
        .child('blood_requests')
        .orderByChild('userId')
        .equalTo(userId)
        .onValue
        .map((event) {
      if (event.snapshot.value == null) {
        return <BloodRequestModel>[];
      }

      final Map<dynamic, dynamic> data =
          event.snapshot.value as Map<dynamic, dynamic>;
      final List<BloodRequestModel> requests = [];

      data.forEach((key, value) {
        try {
          final requestMap = Map<String, dynamic>.from(value as Map);
          requestMap['id'] = key;
          requests.add(BloodRequestModel.fromMap(requestMap, key));
        } catch (e) {
          // Skip invalid entries
        }
      });

      // Sort by createdAt descending
      requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return requests;
    });
  }

  Future<BloodRequestModel?> getBloodRequestById(String requestId) async {
    try {
      final snapshot =
          await _database.child('blood_requests').child(requestId).get();
      if (snapshot.exists) {
        final data = Map<String, dynamic>.from(
            snapshot.value as Map<dynamic, dynamic>);
        return BloodRequestModel.fromMap(data, requestId);
      }
      return null;
    } catch (e) {
      throw 'Error fetching blood request: $e';
    }
  }

  // Donation History
  Future<String> createDonationHistory(DonationHistoryModel donation) async {
    try {
      final historyRef = _database.child('donation_history').push();
      await historyRef.set({
        ...donation.toMap(),
        'id': historyRef.key,
      });
      return historyRef.key!;
    } catch (e) {
      throw 'Error creating donation history: $e';
    }
  }

  Stream<List<DonationHistoryModel>> getDonationHistory(String userId) {
    return _database
        .child('donation_history')
        .orderByChild('userId')
        .equalTo(userId)
        .onValue
        .map((event) {
      if (event.snapshot.value == null) {
        return <DonationHistoryModel>[];
      }

      final Map<dynamic, dynamic> data =
          event.snapshot.value as Map<dynamic, dynamic>;
      final List<DonationHistoryModel> donations = [];

      data.forEach((key, value) {
        try {
          final donationMap = Map<String, dynamic>.from(value as Map);
          donationMap['id'] = key;
          donations.add(DonationHistoryModel.fromMap(donationMap, key));
        } catch (e) {
          // Skip invalid entries
        }
      });

      // Sort by donationDate descending
      donations.sort((a, b) => b.donationDate.compareTo(a.donationDate));
      return donations;
    });
  }

  // Get last donation date for a user (to check 8-week dormant period)
  Future<DateTime?> getLastDonationDate(String userId) async {
    try {
      final snapshot = await _database
          .child('donation_history')
          .orderByChild('userId')
          .equalTo(userId)
          .get();

      if (snapshot.exists && snapshot.value != null) {
        final Map<dynamic, dynamic> data =
            snapshot.value as Map<dynamic, dynamic>;
        final List<DateTime> donationDates = [];

        // Get ALL donations regardless of isEligible flag
        // We need to check when they last donated to enforce 8-week dormant period
        data.forEach((key, value) {
          try {
            final donationMap = Map<String, dynamic>.from(value as Map);
            final dateStr = donationMap['donationDate'] as String;
            if (dateStr != null && dateStr.isNotEmpty) {
              donationDates.add(DateTime.parse(dateStr));
            }
          } catch (e) {
            // Skip invalid entries
          }
        });

        if (donationDates.isNotEmpty) {
          // Sort descending to get most recent donation
          donationDates.sort((a, b) => b.compareTo(a));
          return donationDates.first;
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // Check if user can donate (same blood type + waiting period)
  // This checks the user's lastDonationDate field directly
  Future<Map<String, dynamic>> checkDonationEligibility({
    required String userBloodType,
    required String requiredBloodType,
    required String userId,
    DateTime? lastDonationDate, // Pass from user model
  }) async {
    // Check blood type - only same type can donate
    if (userBloodType != requiredBloodType) {
      return {
        'eligible': false,
        'reason':
            'Your blood type ($userBloodType) does not match required type ($requiredBloodType). Only same blood type can donate.',
      };
    }

    // Check last donation date (8-week dormant period)
    // If lastDonationDate is null, user never donated (eligible)
    if (lastDonationDate != null) {
      final daysSinceLastDonation =
          DateTime.now().difference(lastDonationDate).inDays;
      if (daysSinceLastDonation < 56) {
        final daysRemaining = 56 - daysSinceLastDonation;
        return {
          'eligible': false,
          'reason':
              'You are temporarily ineligible. You must wait $daysRemaining more days before donating again (minimum 56 days / 8 weeks between donations). Last donation: ${lastDonationDate.toString().split(' ')[0]}',
        };
      }
    }

    return {
      'eligible': true,
      'reason': null,
    };
  }

  // Volunteer to donate for a request
  Future<void> volunteerForRequest({
    required String requestId,
    required UserModel user,
  }) async {
    try {
      final volunteer = VolunteerModel(
        userId: user.uid,
        userName: user.fullName ?? user.email,
        userBloodType: user.bloodType ?? '',
        appliedAt: DateTime.now(),
      );

      await _database
          .child('blood_requests')
          .child(requestId)
          .child('volunteers')
          .child(user.uid)
          .set(volunteer.toMap());
    } catch (e) {
      throw 'Error volunteering for request: $e';
    }
  }

  // Check if user has already volunteered
  Future<bool> hasVolunteered({
    required String requestId,
    required String userId,
  }) async {
    try {
      final snapshot = await _database
          .child('blood_requests')
          .child(requestId)
          .child('volunteers')
          .child(userId)
          .get();
      return snapshot.exists;
    } catch (e) {
      return false;
    }
  }

  // Mark volunteer as donated and add to donation history (makes them dormant for 8 weeks)
  Future<void> validateAndMarkVolunteerAsDonated({
    required String requestId,
    required String userId,
    String? donationNotes,
  }) async {
    try {
      // Get request details
      final requestSnapshot =
          await _database.child('blood_requests').child(requestId).get();
      if (!requestSnapshot.exists) {
        throw 'Request not found';
      }

      final requestData =
          Map<String, dynamic>.from(requestSnapshot.value as Map);
      
      // Get volunteer details
      final volunteerSnapshot = await _database
          .child('blood_requests')
          .child(requestId)
          .child('volunteers')
          .child(userId)
          .get();
      
      if (!volunteerSnapshot.exists) {
        throw 'Volunteer not found';
      }

      final volunteerData =
          Map<String, dynamic>.from(volunteerSnapshot.value as Map);
      final now = DateTime.now();

      // Update volunteer status
      await _database
          .child('blood_requests')
          .child(requestId)
          .child('volunteers')
          .child(userId)
          .update({
        'hasDonated': true,
        'donatedAt': now.toIso8601String(),
        'donationNotes': donationNotes,
      });

      // Add to donation history
      final donation = DonationHistoryModel(
        id: '', // Will be set by push
        userId: userId,
        bloodType: volunteerData['userBloodType'] ?? requestData['bloodType'],
        donationDate: now,
        hospitalName: requestData['hospitalName'] ?? '',
        unitsDonated: 1,
        isEligible: true,
        eligibilityReason: null,
        createdAt: now,
      );

      await createDonationHistory(donation);

      // Update user's lastDonationDate to mark them dormant for 8 weeks
      await _database
          .child('users')
          .child(userId)
          .update({
        'lastDonationDate': now.toIso8601String(),
      });
    } catch (e) {
      throw 'Error validating volunteer: $e';
    }
  }

  // Legacy method for backward compatibility
  Future<void> markVolunteerAsDonated({
    required String requestId,
    required String userId,
    String? donationNotes,
  }) async {
    return validateAndMarkVolunteerAsDonated(
      requestId: requestId,
      userId: userId,
      donationNotes: donationNotes,
    );
  }

  // Remove volunteer (if they want to cancel)
  Future<void> removeVolunteer({
    required String requestId,
    required String userId,
  }) async {
    try {
      await _database
          .child('blood_requests')
          .child(requestId)
          .child('volunteers')
          .child(userId)
          .remove();
    } catch (e) {
      throw 'Error removing volunteer: $e';
    }
  }
}

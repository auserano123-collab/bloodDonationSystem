import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../models/blood_request_model.dart';
import '../../models/user_model.dart';
import '../../services/blood_type_service.dart';

class RequestDetailScreen extends StatefulWidget {
  final String requestId;

  const RequestDetailScreen({
    super.key,
    required this.requestId,
  });

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  final firestoreService = FirestoreService();
  bool _isVolunteering = false;
  bool _hasVolunteered = false;
  Map<String, dynamic>? _currentUserEligibility;
  bool _eligibilityChecked = false;

  @override
  void initState() {
    super.initState();
    _checkVolunteerStatus();
  }

  Future<void> _checkVolunteerStatus() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    if (user != null) {
      final hasVolunteered = await firestoreService.hasVolunteered(
        requestId: widget.requestId,
        userId: user.uid,
      );
      setState(() {
        _hasVolunteered = hasVolunteered;
      });
    }
  }

  Future<void> _checkCurrentUserEligibility(String requiredBloodType) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    
    if (user == null || user.bloodType == null || user.bloodType!.isEmpty) {
      setState(() {
        _currentUserEligibility = {
          'eligible': false,
          'reason': 'Please set your blood type in profile to check eligibility',
        };
      });
      return;
    }

    try {
      // Reload user data to get latest lastDonationDate
      await authProvider.loadUserData(user.uid);
      final updatedUser = authProvider.user;
      
      final eligibility = await firestoreService.checkDonationEligibility(
        userBloodType: user.bloodType!,
        requiredBloodType: requiredBloodType,
        userId: user.uid,
        lastDonationDate: updatedUser?.lastDonationDate,
      );
      setState(() {
        _currentUserEligibility = eligibility;
      });
    } catch (e) {
      // If error, don't show eligibility
    }
  }

  Future<void> _handleVolunteer() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in to volunteer'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (user.bloodType == null || user.bloodType!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please set your blood type in profile first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isVolunteering = true;
    });

    try {
      // Check eligibility first - reload user to get latest lastDonationDate
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.loadUserData(user.uid);
      final updatedUser = authProvider.user;
      
      final request = await firestoreService.getBloodRequestById(widget.requestId);
      if (request != null) {
        final eligibilityCheck = await firestoreService.checkDonationEligibility(
          userBloodType: user.bloodType!,
          requiredBloodType: request.bloodType,
          userId: user.uid,
          lastDonationDate: updatedUser?.lastDonationDate,
        );

        if (!eligibilityCheck['eligible'] as bool) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(eligibilityCheck['reason'] as String),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 4),
              ),
            );
          }
          setState(() {
            _isVolunteering = false;
          });
          return;
        }
      }

      await firestoreService.volunteerForRequest(
        requestId: widget.requestId,
        user: user,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Successfully volunteered to donate!'),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {
          _hasVolunteered = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isVolunteering = false;
      });
    }
  }

  Future<void> _handleValidateVolunteer(String volunteerUserId) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Validate Donation'),
        content: const Text(
          'Validate this volunteer\'s donation? This will:\n\n'
          '• Mark the donation as completed\n'
          '• Add to donation history\n'
          '• Make the donor dormant for 8 weeks (56 days)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD32F2F),
              foregroundColor: Colors.white,
            ),
            child: const Text('Validate'),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        await firestoreService.validateAndMarkVolunteerAsDonated(
          requestId: widget.requestId,
          userId: volunteerUserId,
        );
        
        // Refresh user data to update lastDonationDate
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.loadUserData(volunteerUserId);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Volunteer validated! Donor is now dormant for 8 weeks (56 days).'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 4),
            ),
          );
        }
        setState(() {}); // Refresh UI
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final currentUser = authProvider.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Request Details',
          style: TextStyle(
            color: Color(0xFFD32F2F),
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<BloodRequestModel?>(
        stream: firestoreService.database
            .child('blood_requests')
            .child(widget.requestId)
            .onValue
            .map((event) {
          if (!event.snapshot.exists) {
            return null;
          }
          final data = Map<String, dynamic>.from(
              event.snapshot.value as Map<dynamic, dynamic>);
          data['id'] = widget.requestId;
          return BloodRequestModel.fromMap(data, widget.requestId);
        }),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || snapshot.data == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  const Text('Error loading request details'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            );
          }

          final request = snapshot.data!;
          final isRequestOwner = currentUser?.uid == request.userId;
          
          // Check eligibility only once when request is first loaded
          if (!_eligibilityChecked && !isRequestOwner && currentUser != null) {
            _eligibilityChecked = true;
            // Use Future.microtask to avoid calling setState during build
            Future.microtask(() {
              _checkCurrentUserEligibility(request.bloodType);
            });
          }
          
          // Use current user's eligibility if available, otherwise show generic message
          final isEligible = _currentUserEligibility?['eligible'] as bool? ?? false;
          final eligibilityReason = _currentUserEligibility?['reason'] as String?;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Show eligibility card only if user is logged in and not the owner
                if (!isRequestOwner && currentUser != null && _currentUserEligibility != null) ...[
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    color: isEligible ? Colors.green : Colors.orange,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            isEligible ? Icons.check_circle : Icons.warning,
                            size: 64,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isEligible ? 'You Are Eligible' : 'You Are Not Eligible',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (eligibilityReason != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              eligibilityReason,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                const SizedBox(height: 24),
                // Volunteer count card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${request.activeVolunteerCount}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFD32F2F),
                              ),
                            ),
                            const Text(
                              'Volunteers',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            Text(
                              '${request.completedDonationCount}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                            const Text(
                              'Donated',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            Text(
                              '${request.unitsRequired}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue,
                              ),
                            ),
                            const Text(
                              'Required',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // Volunteer button (if not owner and not already volunteered)
                if (!isRequestOwner && !_hasVolunteered && currentUser != null) ...[
                  ElevatedButton.icon(
                    onPressed: (_isVolunteering || !isEligible) ? null : _handleVolunteer,
                    icon: _isVolunteering
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.volunteer_activism),
                    label: Text(_isVolunteering 
                        ? 'Checking...' 
                        : (!isEligible ? 'Not Eligible to Volunteer' : 'Volunteer to Donate')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (!isEligible) 
                          ? Colors.grey 
                          : const Color(0xFFD32F2F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_hasVolunteered && !isRequestOwner) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green),
                        SizedBox(width: 8),
                        Text(
                          'You have volunteered to donate',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                // Request details
                _buildDetailCard(
                  context,
                  'Patient Name',
                  request.patientName,
                  Icons.person,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Blood Type Required',
                  request.bloodType,
                  Icons.bloodtype,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Units Required',
                  request.unitsRequired.toString(),
                  Icons.numbers,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Hospital Name',
                  request.hospitalName,
                  Icons.local_hospital,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Hospital Address',
                  request.hospitalAddress,
                  Icons.location_on,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Contact Number',
                  request.contactNumber,
                  Icons.phone,
                ),
                const SizedBox(height: 16),
                _buildDetailCard(
                  context,
                  'Required Date',
                  DateFormat('yyyy-MM-dd').format(request.requiredDate),
                  Icons.calendar_today,
                ),
                if (request.additionalNotes != null &&
                    request.additionalNotes!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildDetailCard(
                    context,
                    'Additional Notes',
                    request.additionalNotes!,
                    Icons.note,
                  ),
                ],
                // Volunteers list (if owner)
                if (isRequestOwner && request.volunteers.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Volunteers',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...request.volunteers.values.map((volunteer) => Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: volunteer.hasDonated
                                ? Colors.green
                                : const Color(0xFFD32F2F),
                            child: Icon(
                              volunteer.hasDonated
                                  ? Icons.check
                                  : Icons.person,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(volunteer.userName),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Blood Type: ${volunteer.userBloodType}'),
                              Text(
                                'Applied: ${DateFormat('yyyy-MM-dd').format(volunteer.appliedAt)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              if (volunteer.hasDonated)
                                Text(
                                  'Donated: ${volunteer.donatedAt != null ? DateFormat('yyyy-MM-dd').format(volunteer.donatedAt!) : 'N/A'}',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                          trailing: !volunteer.hasDonated
                              ? ElevatedButton.icon(
                                  icon: const Icon(Icons.verified, size: 18),
                                  label: const Text('Validate'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _handleValidateVolunteer(volunteer.userId),
                                )
                              : Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.green[100],
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle, 
                                          color: Colors.green, size: 18),
                                      SizedBox(width: 4),
                                      Text(
                                        'Validated',
                                        style: TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      )),
                ],
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD32F2F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Back to Requests',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailCard(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFFD32F2F)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../dashboard_screen.dart';

/// Service for handling Firebase operations for technician users
class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Helper method to get technician collection reference
  CollectionReference get _techniciansCollection =>
      _firestore.collection('technicians');

  // Helper method to get shared resources collection reference
  CollectionReference get _sharedResourcesCollection =>
      _firestore.collection('shared_resources');

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Get order data by technician and order ID
  /// Get order data for a specific technician and order ID
  Future<Map<String, dynamic>?> getOrderData({
    required String technicianId,
    required String orderId,
  }) async {
    try {
      print(
        'Fetching order data for technician: $technicianId, order: $orderId',
      );

      // First try in instant collection
      final instantSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('instant')
          .doc(orderId)
          .get();

      if (instantSnapshot.exists) {
        print('Order found in instant collection');
        final data = instantSnapshot.data() as Map<String, dynamic>;
        // Use the document ID as the order ID since the internal id might be different
        data['id'] = orderId;
        return data;
      }

      // If not found, try in slot collection
      final slotSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('slot')
          .doc(orderId)
          .get();

      if (slotSnapshot.exists) {
        print('Order found in slot collection');
        final data = slotSnapshot.data() as Map<String, dynamic>;
        // Use the document ID as the order ID since the internal id might be different
        data['id'] = orderId;
        return data;
      }

      // Finally, try in in_progress collection
      final inProgressSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(orderId)
          .get();

      if (inProgressSnapshot.exists) {
        print('Order found in in_progress collection');
        final data = inProgressSnapshot.data() as Map<String, dynamic>;
        // Use the document ID as the order ID since the internal id might be different
        data['id'] = orderId;
        return data;
      }

      // If we get here, the order wasn't found in any collection
      print('Order not found in any collection');
      return null;
    } catch (e) {
      print('Error getting order data: $e');
      return null;
    }
  }

  // Check if an appointment exists
  Future<bool> checkAppointmentExists(
    String technicianId,
    String appointmentId,
  ) async {
    try {
      // Check in in_progress collection first (where reached appointments are stored)
      final inProgressDoc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(appointmentId)
          .get();

      if (inProgressDoc.exists) {
        return true;
      }

      // Also check in slot collection (for booked appointments)
      final slotDoc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('slot')
          .doc(appointmentId)
          .get();

      if (slotDoc.exists) {
        return true;
      }

      // Also check in instant collection
      final instantDoc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('instant')
          .doc(appointmentId)
          .get();

      return instantDoc.exists;
    } catch (e) {
      print('Error checking appointment existence: $e');
      return false;
    }
  }

  // Check if user has completed personal details
  Future<bool> hasCompletedPersonalDetails(String userId) async {
    try {
      final profileDoc = await _techniciansCollection
          .doc(userId)
          .collection('profile')
          .doc('profile')
          .get();

      if (profileDoc.exists) {
        final data = profileDoc.data() as Map<String, dynamic>;
        return data['profileCompleted'] == true;
      }
      return false;
    } catch (e) {
      print('Error checking personal details completion: $e');
      return false;
    }
  }

  // Get current user data from Firestore
  Future<UserModel?> getCurrentUser() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      // Get profile data
      final profileDoc = await _techniciansCollection
          .doc(user.uid)
          .collection('profile')
          .doc('profile')
          .get();

      // Get address data
      final addressDoc = await _techniciansCollection
          .doc(user.uid)
          .collection('address')
          .doc('address')
          .get();

      if (profileDoc.exists) {
        Map<String, dynamic> userData =
            profileDoc.data() as Map<String, dynamic>;

        // Add address data if exists
        if (addressDoc.exists) {
          final addressData = addressDoc.data() as Map<String, dynamic>;
          userData.addAll(addressData);
        }

        return UserModel.fromMap(userData, user.uid);
      }

      // If user document doesn't exist, create a basic user model from auth data
      return UserModel(
        id: user.uid,
        email: user.email ?? '',
        profileCompleted: false,
        createdAt: DateTime.now().toIso8601String(),
        updatedAt: DateTime.now().toIso8601String(),
      );
    } catch (e) {
      print('Error getting current user: $e');
      return null;
    }
  }

  // Save user details with skills and profile image
  Future<void> saveUserDetails(
    String userId,
    String fullName,
    String phone,
    String email,
    String streetAddress,
    String city,
    String state,
    String pincode,
    List<String> skills,
    String? profileImagePath,
  ) async {
    try {
      print('Saving user details for userId: $userId');
      print('Skills: $skills');
      print('Profile image path: $profileImagePath');

      final batch = _firestore.batch();

      // Profile data
      Map<String, dynamic> profileData = {
        'fullName': fullName,
        'phone': phone,
        'email': email,
        'skills': skills,
        'profileImagePath': profileImagePath,
        'profileCompleted': true,
        'updatedAt': DateTime.now().toIso8601String(),
      };

      // Address data
      Map<String, dynamic> addressData = {
        'streetAddress': streetAddress,
        'city': city,
        'state': state,
        'pincode': pincode,
        'updatedAt': DateTime.now().toIso8601String(),
      };

      // Check if this is a new user by checking if profile exists
      final profileDoc = await _techniciansCollection
          .doc(userId)
          .collection('profile')
          .doc('profile')
          .get();

      if (!profileDoc.exists) {
        profileData['createdAt'] = DateTime.now().toIso8601String();
        addressData['createdAt'] = DateTime.now().toIso8601String();
        print('Creating new user documents');
      } else {
        print('Updating existing user documents');
      }

      // Save profile data
      final profileRef = _techniciansCollection
          .doc(userId)
          .collection('profile')
          .doc('profile');
      batch.set(profileRef, profileData, SetOptions(merge: true));

      // Save address data
      final addressRef = _techniciansCollection
          .doc(userId)
          .collection('address')
          .doc('address');
      batch.set(addressRef, addressData, SetOptions(merge: true));

      await batch.commit();

      print('User details saved successfully in new structure');
    } catch (e) {
      print('Error saving user details: $e');
      rethrow;
    }
  }

  // Sign out user
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      print('Error signing out: $e');
      rethrow;
    }
  }

  // ================== CORRECTED APPOINTMENT MANAGEMENT METHODS ==================

  // Get stream for instant appointments (booked status only)
  Stream<QuerySnapshot> getInstantAppointmentsStream(String technicianId) {
    print(
      'FirebaseService: Setting up instant appointments stream for technician: $technicianId',
    );

    // Fetch from alloted_technician structure
    final collectionRef = _sharedResourcesCollection
        .doc('alloted_technician')
        .collection(technicianId)
        .doc('appointment')
        .collection('instant');

    print('FirebaseService: Collection reference: ${collectionRef.path}');

    final stream = collectionRef
        .where('status', isEqualTo: 'booked')
        .snapshots();

    print(
      'FirebaseService: Instant appointments stream path: shared_resources/alloted_technician/$technicianId/appointment/instant',
    );
    print('FirebaseService: Query filter: status = "booked"');

    return stream;
  }

  // Get stream for slot appointments (booked status only)
  Stream<QuerySnapshot> getSlotAppointmentsStream(String technicianId) {
    print(
      'FirebaseService: Setting up slot appointments stream for technician: $technicianId',
    );

    // Fetch from alloted_technician structure
    final collectionRef = _sharedResourcesCollection
        .doc('alloted_technician')
        .collection(technicianId)
        .doc('appointment')
        .collection('slot');

    print('FirebaseService: Collection reference: ${collectionRef.path}');

    final stream = collectionRef
        .where('status', isEqualTo: 'booked')
        .snapshots();

    print(
      'FirebaseService: Slot appointments stream path: shared_resources/alloted_technician/$technicianId/appointment/slot',
    );
    print('FirebaseService: Query filter: status = "booked"');

    return stream;
  }

  // Update appointment status
  Future<void> updateAppointmentStatus(
    String technicianId,
    String appointmentId,
    String appointmentType, // 'instant' or 'slot'
    String status,
  ) async {
    try {
      print('Updating appointment status: $appointmentId to $status');

      if (status == 'accepted') {
        // When accepting, move the appointment to in_progress collection
        final sourceRef = _sharedResourcesCollection
            .doc('alloted_technician')
            .collection(technicianId)
            .doc('appointment')
            .collection(appointmentType)
            .doc(appointmentId);

        final destRef = _sharedResourcesCollection
            .doc('alloted_technician')
            .collection(technicianId)
            .doc('appointment')
            .collection('in_progress')
            .doc(appointmentId);

        // Get the appointment data
        final doc = await sourceRef.get();
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;

          // Update the data for in_progress
          data['status'] = 'in_progress';
          data['acceptedAt'] = DateTime.now().toIso8601String();
          data['updatedAt'] = DateTime.now().toIso8601String();
          data['type'] = appointmentType; // Store the original type

          // Create in in_progress collection
          await destRef.set(data);

          // Delete from original collection
          await sourceRef.delete();

          print('Appointment moved to in_progress collection successfully');
        } else {
          print('Appointment not found in source collection');
        }
      } else {
        // For reject, just update the status in the original collection
        final docRef = _sharedResourcesCollection
            .doc('alloted_technician')
            .collection(technicianId)
            .doc('appointment')
            .collection(appointmentType)
            .doc(appointmentId);

        Map<String, dynamic> updateData = {
          'status': status,
          'updatedAt': DateTime.now().toIso8601String(),
        };

        if (status == 'rejected') {
          updateData['rejectedAt'] = DateTime.now().toIso8601String();
        }

        await docRef.update(updateData);
        print('Appointment status updated successfully');
      }
    } catch (e) {
      print('Error updating appointment status: $e');
      rethrow;
    }
  }

  // Update destination status when technician reaches
  Future<void> updateDestinationStatus(
    String customerId,
    String orderId,
    String destinationStatus, {
    Map<String, dynamic>? additionalData,
  }) async {
    try {
      print('FirebaseService: Updating destination status - Customer: $customerId, Order: $orderId, Status: $destinationStatus');

      final docRef = _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId);

      print('FirebaseService: Customer appointment path: ${docRef.path}');

      // First check if the customer appointment document exists
      final customerDoc = await docRef.get();
      if (!customerDoc.exists) {
        print('FirebaseService: ⚠️ Customer appointment document does not exist, creating it...');

        // Create the document with basic information
        await docRef.set({
          'customerId': customerId,
          'orderId': orderId,
          'destinationStatus': destinationStatus,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          ...?additionalData,
        });

        print('FirebaseService: ✅ Customer appointment document created successfully');
        return;
      }

      Map<String, dynamic> updateData = {
        'destinationStatus': destinationStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Add any additional data
      if (additionalData != null) {
        updateData.addAll(additionalData);
      }

      // Update the existing document
      await docRef.update(updateData);
      print('FirebaseService: ✅ Destination status updated successfully in shared_resources');

    } catch (e) {
      print('FirebaseService: ❌ Error updating destination status: $e');

      // Provide more specific error information
      if (e.toString().contains('permission-denied')) {
        throw Exception('Permission denied: Unable to update customer appointment. Check Firestore security rules.');
      } else if (e.toString().contains('not-found')) {
        throw Exception('Customer appointment not found: $customerId/$orderId');
      } else {
        throw Exception('Failed to update destination status: ${e.toString()}');
      }
    }
  }

  // Update job status (pending, in_progress, completed)
  Future<void> updateJobStatus(
    String customerId,
    String orderId,
    String jobStatus, {
    Map<String, dynamic>? additionalData,
  }) async {
    try {
      print('Updating job status - Customer: $customerId, Order: $orderId, Status: $jobStatus');

      Map<String, dynamic> updateData = {
        'jobStatus': jobStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Add any additional data
      if (additionalData != null) {
        updateData.addAll(additionalData);
      }

      // Update in shared_resources/Customer_appointment/{customerId}/{orderId}
      await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .update(updateData);

      print('✅ Job status updated successfully in shared_resources');
    } catch (e) {
      print('❌ Error updating job status: $e');
      rethrow;
    }
  }

  // Update job completion status with final price calculation
  Future<void> updateJobCompletionStatus(
    String customerId,
    String orderId,
    String status, {
    double? estimatedPrice,
    double? additionalWorkPrice,
    Map<String, dynamic>? moreWorkDoneData,
  }) async {
    try {
      print('Updating job completion status - Customer: $customerId, Order: $orderId, Status: $status');

      // Calculate final price if both prices are provided
      double? finalPrice;
      if (estimatedPrice != null && additionalWorkPrice != null) {
        finalPrice = estimatedPrice + additionalWorkPrice;
      } else if (estimatedPrice != null) {
        finalPrice = estimatedPrice;
      }

      Map<String, dynamic> updateData = {
        'jobStatus': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Add pricing information
      if (estimatedPrice != null) {
        updateData['estimatedPrice'] = estimatedPrice;
      }
      if (additionalWorkPrice != null) {
        updateData['additionalWorkPrice'] = additionalWorkPrice;
      }
      if (finalPrice != null) {
        updateData['finalPrice'] = finalPrice;
      }

      // Add more work done data if provided
      if (moreWorkDoneData != null) {
        updateData['moreWorkDone'] = moreWorkDoneData;
      }

      // Update in shared_resources/Customer_appointment/{customerId}/{orderId}
      await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .update(updateData);

      print('✅ Job completion status updated successfully with final price: $finalPrice');
    } catch (e) {
      print('❌ Error updating job completion status: $e');
      rethrow;
    }
  }

  // Get customer appointment from shared_resources structure
  Future<Map<String, dynamic>?> getCustomerAppointmentFromSharedResources(
    String customerId,
    String orderId,
  ) async {
    try {
      print('Getting customer appointment - Customer: $customerId, Order: $orderId');

      final doc = await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        print('✅ Customer appointment found in shared_resources');
        return data;
      } else {
        print('❌ Customer appointment not found in shared_resources');
        return null;
      }
    } catch (e) {
      print('❌ Error getting customer appointment: $e');
      return null;
    }
  }

  // Update in-progress appointment status (for reached, in_service, completed)
  Future<void> updateInProgressAppointmentStatus(
    String technicianId,
    String appointmentId,
    String status, {
    String? customerId,
    String? orderId,
  }) async {
    try {
      print('FirebaseService: Updating in-progress appointment status: $appointmentId to $status');
      print('FirebaseService: Technician ID: $technicianId');

      final docRef = _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(appointmentId);

      print('FirebaseService: Document path: ${docRef.path}');

      // First verify the appointment exists
      final appointmentDoc = await docRef.get();
      if (!appointmentDoc.exists) {
        print('FirebaseService: ❌ Appointment not found in in_progress collection');
        print('FirebaseService: Checking if appointment exists in other collections...');

        // Check if appointment exists in instant or slot collections and needs to be moved
        final appointmentData = await getAppointmentDetails(technicianId, appointmentId);
        if (appointmentData != null) {
          print('FirebaseService: Found appointment in ${appointmentData['type']} collection, moving to in_progress...');

          // Move the appointment to in_progress collection first
          await _moveAppointmentToInProgress(technicianId, appointmentId, appointmentData);
          print('FirebaseService: ✅ Appointment moved to in_progress collection');
        } else {
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'not-found',
            message: 'Appointment $appointmentId not found in any collection for technician $technicianId',
          );
        }
      }

      // Update the status in the in_progress collection
      final updateData = {
        'status': status,
        'updatedAt': DateTime.now().toIso8601String(),
      };

      if (status == 'reached') {
        updateData['reachedAt'] = DateTime.now().toIso8601String();
      }

      await docRef.update(updateData);
      print('FirebaseService: ✅ Successfully updated appointment status to: $status');

      // Also update customer appointment if customerId and orderId are provided
      if (customerId != null && orderId != null) {
        print('FirebaseService: Updating customer job status...');
        try {
          await updateJobStatus(customerId, orderId, status);
          print('FirebaseService: ✅ Customer job status updated successfully');
        } catch (e) {
          print('FirebaseService: ⚠️ Warning: Failed to update customer job status: $e');
          // Don't rethrow here as the main update succeeded
        }
      }

    } catch (e) {
      print('FirebaseService: ❌ Error updating appointment status: $e');
      rethrow;
    }
  }

  // Helper method to move appointment to in_progress collection
  Future<void> _moveAppointmentToInProgress(
    String technicianId,
    String appointmentId,
    Map<String, dynamic> appointmentData,
  ) async {
    try {
      final inProgressRef = _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(appointmentId);

      // Add the appointment to in_progress collection
      await inProgressRef.set({
        ...appointmentData,
        'status': 'in_progress',
        'movedToInProgressAt': DateTime.now().toIso8601String(),
        'updatedAt': DateTime.now().toIso8601String(),
      });

      print('FirebaseService: ✅ Appointment moved to in_progress collection successfully');
    } catch (e) {
      print('FirebaseService: ❌ Error moving appointment to in_progress: $e');
      rethrow;
    }
  }

  // Get specific appointment details
  Future<Map<String, dynamic>?> getAppointmentDetails(
    String technicianId,
    String appointmentId,
  ) async {
    try {
      // Try to find the appointment in instant collection first
      final instantDoc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('instant')
          .doc(appointmentId)
          .get();

      if (instantDoc.exists) {
        final data = instantDoc.data() as Map<String, dynamic>;
        data['id'] = instantDoc.id;
        data['type'] = 'instant';
        return data;
      }

      // If not found in instant, try slot collection
      final slotDoc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('slot')
          .doc(appointmentId)
          .get();

      if (slotDoc.exists) {
        final data = slotDoc.data() as Map<String, dynamic>;
        data['id'] = slotDoc.id;
        data['type'] = 'slot';
        return data;
      }

      return null;
    } catch (e) {
      print('Error getting appointment details: $e');
      return null;
    }
  }

  // Get specific in-progress appointment for order details
  Future<Map<String, dynamic>?> getInProgressAppointment(
    String technicianId,
    String appointmentId,
  ) async {
    try {
      // Look for the appointment in in_progress collection
      final doc = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(appointmentId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        data['type'] = data['type'] ?? 'instant';
        return data;
      }

      return null;
    } catch (e) {
      print('Error getting in-progress appointment: $e');
      return null;
    }
  }

  // Get customer profile by customerId
  Future<Map<String, dynamic>?> getCustomerProfile(String customerId) async {
    try {
      final doc = await _firestore
          .collection('customers')
          .doc(customerId)
          .get();
      return doc.data();
    } catch (e) {
      print('Error fetching customer profile: $e');
      return null;
    }
  }

  // Get technician profile by technicianId
  Future<Map<String, dynamic>?> getTechnicianProfile(
    String technicianId,
  ) async {
    try {
      print('FirebaseService: Fetching technician profile for: $technicianId');
      
      // Get profile data from the nested structure
      final profileDoc = await _techniciansCollection
          .doc(technicianId)
          .collection('profile')
          .doc('profile')
          .get();

      if (profileDoc.exists) {
        final profileData = profileDoc.data() as Map<String, dynamic>;
        print('FirebaseService: Profile data found: $profileData');
        return {'profile': profileData};
      } else {
        print('FirebaseService: Profile document does not exist');
        return null;
      }
    } catch (e) {
      print('Error fetching technician profile: $e');
      return null;
    }
  }

  // Test method to check if appointments exist (for debugging)
  Future<void> testAppointmentsExist(String technicianId) async {
    try {
      print(
        'FirebaseService: Testing appointments for technician: $technicianId',
      );

      // Test instant appointments
      final instantSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('instant')
          .get();

      print(
        'FirebaseService: Found ${instantSnapshot.docs.length} instant appointments',
      );
      for (var doc in instantSnapshot.docs) {
        final data = doc.data();
        print(
          'FirebaseService: Instant appointment ${doc.id}: status = ${data['status']}, id = ${data['id']}',
        );
      }

      // Test slot appointments
      final slotSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('slot')
          .get();

      print(
        'FirebaseService: Found ${slotSnapshot.docs.length} slot appointments',
      );
      for (var doc in slotSnapshot.docs) {
        final data = doc.data();
        print(
          'FirebaseService: Slot appointment ${doc.id}: status = ${data['status']}, id = ${data['id']}',
        );
      }

      // Test in_progress appointments
      final inProgressSnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .get();

      print(
        'FirebaseService: Found ${inProgressSnapshot.docs.length} in_progress appointments',
      );
      for (var doc in inProgressSnapshot.docs) {
        final data = doc.data();
        print(
          'FirebaseService: In-progress appointment ${doc.id}: status = ${data['status']}, id = ${data['id']}, type = ${data['type']}',
        );
      }
    } catch (e) {
      print('FirebaseService: Error testing appointments: $e');
    }
  }

  // Get customer appointment status from shared_resources structure
  Future<Map<String, dynamic>?> getCustomerAppointmentStatus(
    String customerId,
    String orderId,
  ) async {
    try {
      print('Getting customer appointment status - Customer: $customerId, Order: $orderId');

      // Read from shared_resources/Customer_appointment/{customerId}/{orderId}
      final doc = await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        print('✅ Customer appointment status found in shared_resources');
        return data;
      } else {
        print('❌ Customer appointment status not found in shared_resources');
        return null;
      }
    } catch (e) {
      print('❌ Error getting customer appointment status: $e');
      return null;
    }
  }

  // Save more work done details with images, videos, and description
  Future<void> saveWorkCompletionDetails(
    String customerId,
    String orderId,
    Map<String, dynamic> workDetails,
  ) async {
    try {
      print('Saving more work done details - Customer: $customerId, Order: $orderId');

      // Prepare more work done data structure
      Map<String, dynamic> moreWorkDoneData = {
        'description': workDetails['description'] ?? '',
        'additionalAmount': workDetails['additionalAmount'] ?? 0.0,
        'images': workDetails['images'] ?? [],
        'videos': workDetails['videos'] ?? [],
        'inspectionRequired': workDetails['inspectionRequired'] ?? false,
        'technicianId': workDetails['technicianId'] ?? '',
        'submittedAt': workDetails['submittedAt'] ?? DateTime.now().toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Save additional work details in shared_resources/Customer_appointment/{customerId}/{orderId}
      await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .update({
            'moreWorkDone': moreWorkDoneData,
          });

      print('✅ More work done details saved successfully in shared_resources');
    } catch (e) {
      print('❌ Error saving more work done details: $e');
      rethrow;
    }
  }

  // Get stream for in-progress appointments
  Stream<List<Map<String, dynamic>>> getInProgressAppointmentsStream(
    String technicianId,
  ) {
    print(
      'FirebaseService: Setting up in-progress appointments stream for technician: $technicianId',
    );

    // Query in_progress collection for appointments
    final collectionRef = _sharedResourcesCollection
        .doc('alloted_technician')
        .collection(technicianId)
        .doc('appointment')
        .collection('in_progress');

    print('FirebaseService: Collection reference: ${collectionRef.path}');

    final stream = collectionRef.snapshots();

    print('FirebaseService: Querying in_progress collection');

    return stream.map((snapshot) {
      print(
        'FirebaseService: In-progress stream received ${snapshot.docs.length} documents',
      );

      List<Map<String, dynamic>> appointments = [];

      for (var doc in snapshot.docs) {
        print('FirebaseService: Processing in-progress doc: ${doc.id}');
        final data = doc.data();
        data['id'] = doc.id;
        data['type'] =
            data['type'] ?? 'instant'; // Use stored type or default to instant
        appointments.add(data);
        print('FirebaseService: Added in-progress appointment: ${data['id']}');
      }

      return appointments;
    });
  }

  // Get completed appointments for history
  Future<List<dynamic>> getCompletedAppointments() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('FirebaseService: No authenticated user');
        return [];
      }

      final technicianId = user.uid;
      print('FirebaseService: Getting completed appointments for technician: $technicianId');

      // Get all appointments from in_progress collection and filter completed ones locally
      final querySnapshot = await _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .get();

      print('FirebaseService: Found ${querySnapshot.docs.length} total in-progress appointments');

      List<dynamic> completedAppointments = [];
      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        print('FirebaseService: Checking appointment ${doc.id} with status: ${data['status']}');

        // Filter only completed appointments
        if (data['status'] == 'completed') {
          data['id'] = doc.id;
          final appointmentModel = _createAppointmentFromData(data);
          if (appointmentModel != null) {
            completedAppointments.add(appointmentModel);
            print('FirebaseService: Added completed appointment: ${doc.id}');
          }
        }
      }

      print('FirebaseService: Total completed appointments found: ${completedAppointments.length}');

      // Sort by updatedAt locally (most recent first)
      completedAppointments.sort((a, b) {
        try {
          final aTime = a.updatedAt ?? '';
          final bTime = b.updatedAt ?? '';
          return bTime.compareTo(aTime);
        } catch (e) {
          return 0;
        }
      });

      return completedAppointments;
    } catch (e) {
      print('FirebaseService: Error getting completed appointments: $e');
      return [];
    }
  }

  // Helper method to create appointment model from Firestore data
  dynamic _createAppointmentFromData(Map<String, dynamic> data) {
    try {
      String date = 'N/A';
      String time = 'N/A';

      // Parse date and time from scheduledTime or slotTime
      if (data['scheduledTime'] != null) {
        try {
          final scheduledTime = DateTime.parse(data['scheduledTime']);
          date = '${scheduledTime.day}/${scheduledTime.month}/${scheduledTime.year}';
          time = '${scheduledTime.hour.toString().padLeft(2, '0')}:${scheduledTime.minute.toString().padLeft(2, '0')}';
        } catch (e) {
          print('Error parsing scheduledTime: $e');
          date = data['date'] ?? 'N/A';
          time = data['time'] ?? 'N/A';
        }
      } else if (data['slotTime'] != null) {
        try {
          final slotTime = DateTime.parse(data['slotTime']);
          date = '${slotTime.day}/${slotTime.month}/${slotTime.year}';
          time = '${slotTime.hour.toString().padLeft(2, '0')}:${slotTime.minute.toString().padLeft(2, '0')}';
        } catch (e) {
          print('Error parsing slotTime: $e');
          date = data['date'] ?? 'N/A';
          time = data['time'] ?? 'N/A';
        }
      }

      // Create appointment model (using the same structure as dashboard)
      return AppointmentModel(
        id: data['id'] ?? '',
        customerId: data['customerId'] ?? '',
        service: data['service'] ?? 'Unknown Service',
        customerName: data['customerName'] ?? 'Unknown Customer',
        date: date,
        time: time,
        status: data['status'] ?? 'unknown',
        type: data['type'] ?? 'instant',
        location: data['location'],
        totalFee: (data['total'] ?? data['serviceFee'] ?? 0.0).toDouble(),
        services: (data['services'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ?? [],
        updatedAt: data['updatedAt'],
      );
    } catch (e) {
      print('Error creating appointment model: $e');
      return null;
    }
  }

  // Get more work details for completed appointments
  Future<Map<String, dynamic>?> getMoreWorkDetails(String customerId, String orderId) async {
    try {
      print('FirebaseService: Getting more work details for customer: $customerId, order: $orderId');

      // Check in shared_resources/Customer_appointment/{customerId}/{orderId}
      final customerAppointmentDoc = await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .get();

      if (customerAppointmentDoc.exists) {
        final data = customerAppointmentDoc.data()!;
        print('FirebaseService: Found customer appointment data');

        Map<String, dynamic> moreWorkDetails = {};

        // Check for more work price and description
        if (data['moreWorkPrice'] != null) {
          moreWorkDetails['moreWorkPrice'] = data['moreWorkPrice'];
          print('FirebaseService: More work price found: ${data['moreWorkPrice']}');
        }

        if (data['moreWorkDescription'] != null) {
          moreWorkDetails['moreWorkDescription'] = data['moreWorkDescription'];
          print('FirebaseService: More work description found');
        }

        if (data['finalPrice'] != null) {
          moreWorkDetails['finalPrice'] = data['finalPrice'];
          print('FirebaseService: Final price found: ${data['finalPrice']}');
        }

        return moreWorkDetails.isNotEmpty ? moreWorkDetails : null;
      }

      print('FirebaseService: No customer appointment document found');
      return null;
    } catch (e) {
      print('FirebaseService: Error getting more work details: $e');
      return null;
    }
  }

  // Transfer appointment to another technician when time expires
  Future<void> transferAppointmentToAnotherTechnician(String appointmentId) async {
    try {
      print('FirebaseService: Transferring appointment $appointmentId to another technician');

      // TODO: Implement actual transfer logic
      // This would involve:
      // 1. Remove from current technician's collection
      // 2. Add to available appointments pool
      // 3. Notify other technicians
      // 4. Update appointment status

      print('FirebaseService: Appointment transfer completed (placeholder)');
    } catch (e) {
      print('FirebaseService: Error transferring appointment: $e');
      rethrow;
    }
  }

  // Get payment status from Firebase
  Future<bool> getPaymentStatus(String customerId, String orderId) async {
    try {
      print('FirebaseService: Checking payment status for customer: $customerId, order: $orderId');

      final doc = await _sharedResourcesCollection
          .doc('Customer_appointment')
          .collection(customerId)
          .doc(orderId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final paymentStatus = data['paymentStatus'] ?? false;
        print('FirebaseService: Payment status found: $paymentStatus');
        return paymentStatus;
      } else {
        print('FirebaseService: Customer appointment document not found');
        return false;
      }
    } catch (e) {
      print('FirebaseService: Error checking payment status: $e');
      return false;
    }
  }

  // Move completed job to history
  Future<void> moveJobToHistory(
    String customerId,
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      print('FirebaseService: Moving job to history - Customer: $customerId, Order: $orderId');

      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      final technicianId = user.uid;

      // Create history entry in technician's collection
      final historyRef = _techniciansCollection
          .doc(technicianId)
          .collection('history')
          .doc(orderId);

      // Prepare history data
      Map<String, dynamic> historyData = {
        ...orderData,
        'customerId': customerId,
        'orderId': orderId,
        'completedAt': DateTime.now().toIso8601String(),
        'movedToHistoryAt': DateTime.now().toIso8601String(),
        'status': 'completed',
      };

      // Save to history
      await historyRef.set(historyData);

      // Remove from in_progress collection
      final inProgressRef = _sharedResourcesCollection
          .doc('alloted_technician')
          .collection(technicianId)
          .doc('appointment')
          .collection('in_progress')
          .doc(orderId);

      await inProgressRef.delete();

      print('FirebaseService: ✅ Job moved to history successfully');
    } catch (e) {
      print('FirebaseService: ❌ Error moving job to history: $e');
      rethrow;
    }
  }

  // Get history of completed jobs
  Future<List<dynamic>> getJobHistory() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('FirebaseService: No authenticated user');
        return [];
      }

      final technicianId = user.uid;
      print('FirebaseService: Getting job history for technician: $technicianId');

      final querySnapshot = await _techniciansCollection
          .doc(technicianId)
          .collection('history')
          .orderBy('completedAt', descending: true)
          .get();

      print('FirebaseService: Found ${querySnapshot.docs.length} completed jobs in history');

      List<dynamic> historyJobs = [];
      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;
        final appointmentModel = _createAppointmentFromData(data);
        if (appointmentModel != null) {
          historyJobs.add(appointmentModel);
          print('FirebaseService: Added history job: ${doc.id}');
        }
      }

      return historyJobs;
    } catch (e) {
      print('FirebaseService: Error getting job history: $e');
      return [];
    }
  }
}

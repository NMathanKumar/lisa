import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/service_request_model.dart';
import '../screens/service_request_popup.dart';
import '../screens/notification_details_popup.dart';
import '../screens/sr_details_popup.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Global key for showing popups
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  Future<void> initialize() async {
    try {
      // Request permission for notifications
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      print('User granted permission: ${settings.authorizationStatus}');

      // Get FCM token
      String? token = await _firebaseMessaging.getToken();
      if (token != null) {
        print('FCM Token: $token');
        await _saveTokenToDatabase(token);
      }

      // Listen for token refresh
      _firebaseMessaging.onTokenRefresh.listen(_onTokenRefresh);

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // Handle notification taps when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      // Handle notification taps when app is terminated
      RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationTap(initialMessage);
      }

      print('Notification service initialized successfully');
    } catch (e) {
      print('Error initializing notification service: $e');
    }
  }

  Future<void> _saveTokenToDatabase(String token) async {
    try {
      // Save token to Firestore for later use
      await _firestore.collection('fcm_tokens').doc('default').set({
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error saving token to database: $e');
    }
  }

  Future<void> _onTokenRefresh(String token) async {
    print('FCM Token refreshed: $token');
    await _saveTokenToDatabase(token);
  }

  // Send service request notification to technician
  Future<void> sendServiceRequestNotification({
    required String technicianId,
    required String serviceRequestId,
    required String customerName,
    required String customerPhone,
    required String serviceType,
    required String address,
    required String date,
    required String time,
    required double estimatedFee,
    String? description,
    String? priority,
    List<Map<String, dynamic>>? services,
    bool requiresAction = true, // Default to requiring action (accept/reject)
  }) async {
    try {
      // Get technician's FCM token
      String? technicianToken = await getTechnicianFCMToken(technicianId);

      if (technicianToken != null) {
        // Prepare service details
        String serviceDetails = '';
        if (services != null && services.isNotEmpty) {
          serviceDetails = services.map((service) => service['name'] ?? 'Unknown Service').join(', ');
        }

        // Send notification via Firebase Cloud Function (placeholder)
        await _sendNotificationViaCloudFunction(
          token: technicianToken,
          title: 'New Service Request',
          body: '$serviceType service requested by $customerName',
          data: {
            'serviceRequestId': serviceRequestId,
            'customerName': customerName,
            'customerPhone': customerPhone,
            'serviceType': serviceType,
            'address': address,
            'date': date,
            'time': time,
            'estimatedFee': estimatedFee.toString(),
            'description': description ?? '',
            'priority': priority ?? 'Normal',
            'serviceDetails': serviceDetails,
            'type': 'service_request',
            'requiresAction': requiresAction.toString(),
          },
        );

        // Save notification to database
        await _saveNotificationToDatabase(
          userId: technicianId,
          serviceRequestId: serviceRequestId,
          title: 'New Service Request',
          body: '$serviceType service requested by $customerName',
          data: {
            'serviceRequestId': serviceRequestId,
            'customerName': customerName,
            'serviceType': serviceType,
            'address': address,
            'date': date,
            'time': time,
            'estimatedFee': estimatedFee.toString(),
            'type': 'service_request',
            'requiresAction': requiresAction.toString(),
          },
        );

        print('Service request notification sent successfully');
      } else {
        print('Technician FCM token not found');
      }
    } catch (e) {
      print('Error sending service request notification: $e');
    }
  }

  Future<void> sendJobCompletionNotification({
    required String customerId,
    required String orderId,
    required String technicianName,
    required String serviceType,
    required double finalAmount,
  }) async {
    try {
      // Get customer's FCM token
      String? customerToken = await getCustomerFCMToken(customerId);
      
      if (customerToken != null) {
        // Send notification via Firebase Cloud Function (placeholder)
        await _sendNotificationViaCloudFunction(
          token: customerToken,
          title: 'Job Completed',
          body: '$technicianName has completed your $serviceType service',
          data: {
            'orderId': orderId,
            'technicianName': technicianName,
            'serviceType': serviceType,
            'finalAmount': finalAmount.toString(),
            'type': 'job_completion',
          },
        );

        // Save notification to database
        await _saveNotificationToDatabase(
          userId: customerId,
          serviceRequestId: orderId,
          title: 'Job Completed',
          body: '$technicianName has completed your $serviceType service',
          data: {
            'orderId': orderId,
            'technicianName': technicianName,
            'serviceType': serviceType,
            'finalAmount': finalAmount.toString(),
            'type': 'job_completion',
          },
        );

        print('Job completion notification sent successfully');
      } else {
        print('Customer FCM token not found');
      }
    } catch (e) {
      print('Error sending job completion notification: $e');
    }
  }

  // Send informational notification (without action required)
  Future<void> sendInformationalNotification({
    required String userId,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      // Get user's FCM token
      String? userToken = await getTechnicianFCMToken(userId);
      if (userToken == null) {
        userToken = await getCustomerFCMToken(userId);
      }
      
      if (userToken != null) {
        // Send notification via Firebase Cloud Function
        await _sendNotificationViaCloudFunction(
          token: userToken,
          title: title,
          body: body,
          data: data,
        );

        // Save notification to database
        await _saveNotificationToDatabase(
          userId: userId,
          serviceRequestId: data['serviceRequestId'] ?? '',
          title: title,
          body: body,
          data: data,
        );

        print('Informational notification sent successfully');
      } else {
        print('User FCM token not found');
      }
    } catch (e) {
      print('Error sending informational notification: $e');
    }
  }

  Future<void> _sendNotificationViaCloudFunction({
    required String token,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    // This is a placeholder for Firebase Cloud Function
    // In a real implementation, you would call your Firebase Cloud Function
    // that sends the notification to the user's device
    
    print('Sending notification to token: $token');
    print('Title: $title');
    print('Body: $body');
    print('Data: $data');
    
    // For now, we'll just log the notification
    // In production, implement the actual Firebase Cloud Function call
  }

  Future<void> _saveNotificationToDatabase({
    required String userId,
    required String serviceRequestId,
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    try {
      await _firestore.collection('notifications').add({
        'userId': userId,
        'serviceRequestId': serviceRequestId,
        'title': title,
        'body': body,
        'data': data,
        'timestamp': FieldValue.serverTimestamp(),
        'read': false,
      });
    } catch (e) {
      print('Error saving notification to database: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    print('Got a message whilst in the foreground!');
    print('Message data: ${message.data}');

    if (message.notification != null) {
      print('Message also contained a notification: ${message.notification}');
      
      // Show local notification for service requests
      if (message.data['type'] == 'service_request') {
        // Check if this requires action or is just informational
        bool requiresAction = message.data['requiresAction'] ?? false;
        if (requiresAction) {
          _showServiceRequestPopup(message.data);
        } else {
          _showNotificationDetailsFromData(message.data);
        }
      }
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    print('Notification tapped: ${message.data}');
    _handleNotificationNavigation(message.data);
  }

  void _handleNotificationNavigation(Map<String, dynamic> data) {
    // Handle navigation based on notification type
    String type = data['type'] ?? '';
    
    switch (type) {
      case 'service_request':
        // Check if this is a view-only notification or one requiring action
        bool requiresAction = data['requiresAction'] ?? false;
        if (requiresAction) {
          // Show service request popup with accept/reject buttons
          _showServiceRequestPopup(data);
        } else {
          // Show notification details popup for viewing SR details
          _showNotificationDetailsFromData(data);
        }
        break;
      case 'job_completion':
        // Navigate to order details or job completion screen
        print('Navigate to job completion screen for order: ${data['orderId']}');
        break;
      default:
        print('Unknown notification type: $type');
    }
  }

  // Show notification details popup from notification data (for viewing SR details)
  void _showNotificationDetailsFromData(Map<String, dynamic> data) {
    try {
      // Create service request model from notification data
      final serviceRequest = ServiceRequestModel(
        id: data['serviceRequestId'] ?? '',
        customerId: data['customerId'] ?? '',
        customerName: data['customerName'] ?? 'Customer',
        customerPhone: data['customerPhone'] ?? '',
        serviceType: data['serviceType'] ?? 'Service',
        address: data['address'] ?? '',
        assignedAt: data['assignedAt'] ?? DateTime.now().toIso8601String(),
        date: data['date'] ?? '',
        time: data['time'] ?? '',
        status: 'pending',
        estimatedFee: double.tryParse(data['estimatedFee'] ?? '0') ?? 0.0,
        description: data['description'] ?? data['serviceDetails'] ?? '',
        priority: data['priority'] ?? 'Normal',
        assignedTechnicianId: data['assignedTechnicianId'],
        assignedTechnicianName: data['assignedTechnicianName'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Show notification details popup
      showNotificationDetailsPopup(serviceRequest);
    } catch (e) {
      print('Error showing notification details from data: $e');
    }
  }

  // Show service request popup with accept/reject buttons
  void _showServiceRequestPopup(Map<String, dynamic> data) {
    try {
      // Create service request model from notification data
      final serviceRequest = ServiceRequestModel(
        id: data['serviceRequestId'] ?? '',
        customerId: data['customerId'] ?? '',
        customerName: data['customerName'] ?? 'Customer',
        customerPhone: data['customerPhone'] ?? '',
        serviceType: data['serviceType'] ?? 'Service',
        address: data['address'] ?? '',
        assignedAt: data['assignedAt'] ?? DateTime.now().toIso8601String(),
        date: data['date'] ?? '',
        time: data['time'] ?? '',
        status: 'pending',
        estimatedFee: double.tryParse(data['estimatedFee'] ?? '0') ?? 0.0,
        description: data['description'] ?? data['serviceDetails'] ?? '',
        priority: data['priority'] ?? 'Normal',
        assignedTechnicianId: data['assignedTechnicianId'],
        assignedTechnicianName: data['assignedTechnicianName'],
        serviceDetails: data['services'] != null
            ? List<Map<String, dynamic>>.from(data['services'])
            : null,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Show popup using navigator key
      if (navigatorKey.currentContext != null) {
        showDialog(
          context: navigatorKey.currentContext!,
          barrierDismissible: true,
          builder: (context) => ServiceRequestPopup(
            serviceRequest: serviceRequest,
            onAccept: () {
              Navigator.of(context).pop();
              _handleServiceRequestAccept(serviceRequest.id);
            },
            onReject: () {
              Navigator.of(context).pop();
              _handleServiceRequestReject(serviceRequest.id);
            },
          ),
        );
      }
    } catch (e) {
      print('Error showing service request popup: $e');
    }
  }

  // Show notification details popup (for viewing SR details)
  void showNotificationDetailsPopup(ServiceRequestModel serviceRequest) {
    try {
      if (navigatorKey.currentContext != null) {
        showDialog(
          context: navigatorKey.currentContext!,
          barrierDismissible: true,
          builder: (context) => SRDetailsPopup(
            serviceRequest: serviceRequest,
          ),
        );
      }
    } catch (e) {
      print('Error showing notification details popup: $e');
    }
  }

  // Navigate to service request details
  void _navigateToServiceRequestDetails(ServiceRequestModel serviceRequest) {
    try {
      if (navigatorKey.currentContext != null) {
        // Navigate to the service request details screen
        // This will be implemented based on your navigation structure
        print('Navigate to service request details: ${serviceRequest.id}');
        
        // You can add navigation logic here based on your app structure
        // For example:
        // Navigator.of(navigatorKey.currentContext!).push(
        //   MaterialPageRoute(
        //     builder: (context) => ServiceRequestDetailsScreen(serviceRequest: serviceRequest),
        //   ),
        // );
      }
    } catch (e) {
      print('Error navigating to service request details: $e');
    }
  }

  // Handle service request acceptance
  void _handleServiceRequestAccept(String serviceRequestId) {
    print('Service request accepted: $serviceRequestId');
    // TODO: Implement service request acceptance logic
    // Update status in database, notify customer, etc.
  }

  // Handle service request rejection
  void _handleServiceRequestReject(String serviceRequestId) {
    print('Service request rejected: $serviceRequestId');
    // TODO: Implement service request rejection logic
    // Update status in database, notify customer, etc.
  }

  Future<String?> getCustomerFCMToken(String customerId) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection('customers')
          .doc(customerId)
          .get();
      
      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        return data['fcmToken'];
      }
      return null;
    } catch (e) {
      print('Error getting customer FCM token: $e');
      return null;
    }
  }

  Future<String?> getTechnicianFCMToken(String technicianId) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection('technicians')
          .doc(technicianId)
          .collection('profile')
          .doc('profile')
          .get();
      
      if (doc.exists) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        return data['fcmToken'];
      }
      return null;
    } catch (e) {
      print('Error getting technician FCM token: $e');
      return null;
    }
  }

  Future<void> updateCustomerFCMToken(String customerId, String token) async {
    try {
      await _firestore.collection('customers').doc(customerId).update({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating customer FCM token: $e');
    }
  }

  Future<void> updateTechnicianFCMToken(String technicianId, String token) async {
    try {
      await _firestore.collection('technicians')
          .doc(technicianId)
          .collection('profile')
          .doc('profile')
          .update({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating technician FCM token: $e');
    }
  }
}

// Background message handler
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling a background message: ${message.messageId}');
  print('Message data: ${message.data}');
  
  if (message.notification != null) {
    print('Message notification: ${message.notification}');
  }
} 
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'auth_screen.dart';
import 'profile_drawer.dart';
import 'screens/order_details_screen.dart';
import 'screens/payment_processing_screen.dart';
import 'services/firebase_service.dart';
import 'services/permission_service.dart';
import 'models/service_request_model.dart';
import 'models/user_model.dart';
import 'screens/sr_details_popup.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final FirebaseService _firebaseService = FirebaseService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TabController _tabController;
  String _userName = 'Guest';
  String _userPhone = '';
  List<String> _userSkills = [];
  bool _isLoading = true;
  String? _errorMessage;

  // Location tracking variables
  Timer? _locationUpdateTimer;
  StreamSubscription<Position>? _positionStream;
  String _technicianStatus = 'online';
  Position? _lastKnownPosition;

  // Location update interval (30 seconds)
  static const Duration _updateInterval = Duration(seconds: 30);

  // Data lists for each tab
  List<AppointmentModel> _instantAppointments = [];
  List<AppointmentModel> _slotAppointments = [];
  List<AppointmentModel> _inProgressAppointments = [];

  // Countdown timer management
  Map<String, Timer> _countdownTimers = {};
  Map<String, int> _remainingSeconds = {};
  static const int _defaultCountdownSeconds = 120; // 2 minutes

  // Stream subscriptions for Firestore listeners
  StreamSubscription<QuerySnapshot>? _instantSubscription;
  StreamSubscription<QuerySnapshot>? _slotSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _inProgressSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 3, vsync: this);
    _initializeApp();
    _loadUserProfileData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopLocationTracking();
    _tabController.dispose();
    _cancelSubscriptions();
    _disposeAllCountdownTimers();
    super.dispose();
  }

  void _cancelSubscriptions() {
    _instantSubscription?.cancel();
    _slotSubscription?.cancel();
    _inProgressSubscription?.cancel();
  }

  // ================== COUNTDOWN TIMER METHODS ==================

  void _initializeCountdownTimer(String appointmentId) {
    // Cancel existing timer if any
    _countdownTimers[appointmentId]?.cancel();

    // Set initial countdown time (2 minutes)
    _remainingSeconds[appointmentId] = _defaultCountdownSeconds;

    // Start countdown timer
    _countdownTimers[appointmentId] = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (mounted) {
          setState(() {
            _remainingSeconds[appointmentId] = (_remainingSeconds[appointmentId] ?? 0) - 1;
          });

          // Check if time expired
          if ((_remainingSeconds[appointmentId] ?? 0) <= 0) {
            _handleTimeExpired(appointmentId);
          }
        }
      },
    );
  }

  void _handleTimeExpired(String appointmentId) {
    print('Dashboard: Time expired for appointment: $appointmentId');

    // Cancel the timer
    _countdownTimers[appointmentId]?.cancel();
    _countdownTimers.remove(appointmentId);
    _remainingSeconds.remove(appointmentId);

    // Remove from local lists and transfer to another technician
    _removeExpiredAppointment(appointmentId);
    _transferToAnotherTechnician(appointmentId);
  }

  void _removeExpiredAppointment(String appointmentId) {
    setState(() {
      _instantAppointments.removeWhere((appointment) => appointment.id == appointmentId);
      _slotAppointments.removeWhere((appointment) => appointment.id == appointmentId);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Service request time expired'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  Future<void> _transferToAnotherTechnician(String appointmentId) async {
    try {
      // TODO: Implement transfer logic in FirebaseService
      await _firebaseService.transferAppointmentToAnotherTechnician(appointmentId);
      print('Dashboard: Appointment $appointmentId transferred to another technician');
    } catch (e) {
      print('Dashboard: Error transferring appointment: $e');
    }
  }

  void _disposeAllCountdownTimers() {
    for (var timer in _countdownTimers.values) {
      timer.cancel();
    }
    _countdownTimers.clear();
    _remainingSeconds.clear();
  }

  String _formatCountdownTime(int seconds) {
    int minutes = seconds ~/ 60;
    int remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(1, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  // ================== USER DATA LOADING METHODS ==================

  Future<void> _loadUserProfileData() async {
    try {
      setState(() {
        _isLoadingUserData = true;
      });

      final userData = await _firebaseService.getCurrentUser();

      if (userData != null) {
        setState(() {
          _userData = userData;
          _isLoadingUserData = false;
        });
      } else {
        setState(() {
          _isLoadingUserData = false;
        });
      }
    } catch (e) {
      print('Dashboard: Error loading user data: $e');
      setState(() {
        _isLoadingUserData = false;
      });
    }
  }

  /// Get profile image from different sources (URL, local file, or null)
  ImageProvider? _getProfileImage(String imagePath) {
    if (imagePath.isEmpty) return null;

    try {
      // Handle network images (URLs)
      if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
        return NetworkImage(imagePath);
      }

      // Handle local file paths
      if (imagePath.startsWith('/')) {
        final file = File(imagePath);
        if (file.existsSync()) {
          return FileImage(file);
        }
      }

      // Handle relative paths or other formats
      if (imagePath.contains('/')) {
        final file = File(imagePath);
        if (file.existsSync()) {
          return FileImage(file);
        }
      }

      // If none of the above work, return null to show default icon
      return null;
    } catch (e) {
      print('Dashboard: Error loading profile image: $e');
      return null;
    }
  }

  /// Build profile image widget for AppBar
  Widget _buildAppBarProfileImage() {
    final profileImagePath = _userData?.profileImagePath ?? '';
    final imageProvider = _getProfileImage(profileImagePath);

    if (imageProvider == null) {
      // Show default icon when no image is available
      return const Icon(Icons.person, color: Colors.white);
    }

    // Show circular profile image
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1),
        image: DecorationImage(
          image: imageProvider,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  // ================== DISTANCE CALCULATION METHODS ==================

  // Map to store calculated distances
  final Map<String, String> _distanceCache = {};

  // User profile data
  UserModel? _userData;
  bool _isLoadingUserData = false;

  String _calculateDistance(AppointmentModel appointment) {
    // Return cached distance if available
    if (_distanceCache.containsKey(appointment.id)) {
      return _distanceCache[appointment.id]!;
    }

    // If no cached distance, start calculation and return placeholder
    if (_lastKnownPosition != null) {
      _getDistanceFromFirestore(appointment.id);
      return 'Calculating...';
    }

    // If no location available, return placeholder
    return 'Getting location...';
  }

  // Get distance by fetching coordinates from Firestore
  Future<void> _getDistanceFromFirestore(String appointmentId) async {
    try {
      if (_lastKnownPosition == null) {
        return;
      }

      final user = _auth.currentUser;
      if (user == null) {
        _distanceCache[appointmentId] = 'Location unavailable';
        if (mounted) setState(() {});
        return;
      }

      // Use the same method as order details screen to get order data
      final orderData = await _firebaseService.getOrderData(
        technicianId: user.uid,
        orderId: appointmentId,
      );

      if (orderData == null) {
        _distanceCache[appointmentId] = 'Location unavailable';
        if (mounted) setState(() {});
        return;
      }

      // Use the same coordinate extraction logic as order details screen
      double? customerLat;
      double? customerLng;

      // Check for latitude/longitude fields (same as order details screen)
      var lat = orderData['latitude'];
      var lng = orderData['longitude'];

      if (lat != null && lng != null) {
        if (lat is String) {
          customerLat = double.tryParse(lat);
        } else if (lat is num) {
          customerLat = lat.toDouble();
        }

        if (lng is String) {
          customerLng = double.tryParse(lng);
        } else if (lng is num) {
          customerLng = lng.toDouble();
        }
      }

      // Check for alternative field names (same as order details screen)
      if (customerLat == null || customerLng == null) {
        var customerLatField = orderData['customerLatitude'];
        var customerLngField = orderData['customerLongitude'];

        if (customerLatField != null && customerLngField != null) {
          if (customerLatField is String) {
            customerLat = double.tryParse(customerLatField);
          } else if (customerLatField is num) {
            customerLat = customerLatField.toDouble();
          }

          if (customerLngField is String) {
            customerLng = double.tryParse(customerLngField);
          } else if (customerLngField is num) {
            customerLng = customerLngField.toDouble();
          }
        }
      }

      // If still no coordinates found, cache unavailable
      if (customerLat == null || customerLng == null) {
        print('No coordinates found for appointment: $appointmentId');
        _distanceCache[appointmentId] = 'Location unavailable';
        if (mounted) setState(() {});
        return;
      }

      // Calculate distance using Geolocator
      double distanceInMeters = Geolocator.distanceBetween(
        _lastKnownPosition!.latitude,
        _lastKnownPosition!.longitude,
        customerLat,
        customerLng,
      );

      // Format and cache distance (same format as order details screen)
      String formattedDistance;
      if (distanceInMeters < 1000) {
        formattedDistance = '${distanceInMeters.round()} m away';
      } else {
        formattedDistance = '${(distanceInMeters / 1000).toStringAsFixed(1)} km away';
      }

      _distanceCache[appointmentId] = formattedDistance;
      if (mounted) setState(() {});

    } catch (e) {
      print('Error calculating distance: $e');
      _distanceCache[appointmentId] = 'Location unavailable';
      if (mounted) setState(() {});
    }
  }

  // Recalculate distances for all appointments when location becomes available
  void _recalculateAllDistances() {
    if (_lastKnownPosition == null) return;

    // Clear cache and recalculate for all current appointments
    _distanceCache.clear();

    // Trigger distance calculation for instant appointments
    for (var appointment in _instantAppointments) {
      _getDistanceFromFirestore(appointment.id);
    }

    // Trigger distance calculation for slot appointments
    for (var appointment in _slotAppointments) {
      _getDistanceFromFirestore(appointment.id);
    }

    // Trigger distance calculation for in-progress appointments
    for (var appointment in _inProgressAppointments) {
      _getDistanceFromFirestore(appointment.id);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _technicianStatus = 'online';
        _updateTechnicianStatus('online');
        _startLocationTracking();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        _technicianStatus = 'offline';
        _updateTechnicianStatus('offline');
        break;
      case AppLifecycleState.inactive:
        // Don't change status for brief inactive states
        break;
    }
  }

  Future<void> _initializeApp() async {
    print('Dashboard: Starting app initialization...');
    try {
      await _loadUserData();
      print('Dashboard: User data loaded successfully');
      await _startLocationTracking();
      print('Dashboard: Location tracking started');

      // Test if appointments exist
      final user = _auth.currentUser;
      if (user != null) {
        print('Dashboard: Testing appointments for user: ${user.uid}');
        await _firebaseService.testAppointmentsExist(user.uid);
      }

      print('Dashboard: Setting up Firestore listeners...');
      _setupFirestoreListeners();
      print('Dashboard: Firestore listeners setup completed');
    } catch (e) {
      print('Dashboard: Error in app initialization: $e');
      setState(() {
        _errorMessage = 'Failed to initialize: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  // ================== LOCATION MANAGEMENT METHODS ==================

  /// Start comprehensive location tracking
  Future<void> _startLocationTracking() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        debugPrint('No authenticated user for location tracking');
        return;
      }

      // Check location permissions
      bool hasPermission = await _checkLocationPermission();
      if (!hasPermission) {
        throw Exception('Location permission denied');
      }

      // Get initial position and start tracking
      await _updateLocationAndStartTracking(user.uid);

      debugPrint('Location tracking started for technician: ${user.uid}');
    } catch (e) {
      debugPrint('Error starting location tracking: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location tracking error: ${e.toString()}'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  /// Stop location tracking
  Future<void> _stopLocationTracking() async {
    try {
      _locationUpdateTimer?.cancel();
      _positionStream?.cancel();

      final user = _auth.currentUser;
      if (user != null) {
        await _updateTechnicianStatus('offline');
      }

      debugPrint('Location tracking stopped');
    } catch (e) {
      debugPrint('Error stopping location tracking: $e');
    }
  }

  /// Check and request location permissions
  Future<bool> _checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return false;
    }

    return true;
  }

  /// Update location and start continuous tracking
  Future<void> _updateLocationAndStartTracking(String technicianId) async {
    // Cancel existing tracking
    _locationUpdateTimer?.cancel();
    _positionStream?.cancel();

    // Get initial position with shorter timeout
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 5),
      );

      _lastKnownPosition = position;

      await _updateTechnicianLocationInDatabase(
        technicianId: technicianId,
        latitude: position.latitude,
        longitude: position.longitude,
        status: _technicianStatus,
        accuracy: position.accuracy,
      );

      // Recalculate distances for all appointments
      _recalculateAllDistances();
    } catch (e) {
      debugPrint('Error getting initial position: $e');

      // Try to get last known position from device
      try {
        Position? lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          _lastKnownPosition = lastKnown;
          await _updateTechnicianLocationInDatabase(
            technicianId: technicianId,
            latitude: lastKnown.latitude,
            longitude: lastKnown.longitude,
            status: _technicianStatus,
          );
        }
      } catch (lastKnownError) {
        debugPrint('Error getting last known position: $lastKnownError');
      }
    }

    // Set up periodic location updates
    _locationUpdateTimer = Timer.periodic(_updateInterval, (timer) async {
      await _periodicLocationUpdate(technicianId);
    });
  }

  /// Periodic location update
  Future<void> _periodicLocationUpdate(String technicianId) async {
    try {
      // Use a shorter timeout and lower accuracy for periodic updates
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 5),
      );

      _lastKnownPosition = position;

      await _updateTechnicianLocationInDatabase(
        technicianId: technicianId,
        latitude: position.latitude,
        longitude: position.longitude,
        status: _technicianStatus,
        accuracy: position.accuracy,
      );

      // Recalculate distances for all appointments
      _recalculateAllDistances();

      debugPrint(
        'Location updated: ${position.latitude}, ${position.longitude}',
      );
    } catch (e) {
      debugPrint('Error in periodic location update: $e');

      // If we can't get current location, try to use last known position
      if (_lastKnownPosition != null) {
        try {
          await _updateTechnicianLocationInDatabase(
            technicianId: technicianId,
            latitude: _lastKnownPosition!.latitude,
            longitude: _lastKnownPosition!.longitude,
            status: _technicianStatus,
          );
        } catch (updateError) {
          debugPrint('Error updating with last known position: $updateError');
        }
      } else {
        // If no last known position, try to get it with very low accuracy
        try {
          Position fallbackPosition = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
            timeLimit: const Duration(seconds: 3),
          );
          _lastKnownPosition = fallbackPosition;

          await _updateTechnicianLocationInDatabase(
            technicianId: technicianId,
            latitude: fallbackPosition.latitude,
            longitude: fallbackPosition.longitude,
            status: _technicianStatus,
            accuracy: fallbackPosition.accuracy,
          );
        } catch (fallbackError) {
          debugPrint('Fallback location update also failed: $fallbackError');
        }
      }
    }
  }

  /// Update technician location in Firebase Realtime Database
  Future<void> _updateTechnicianLocationInDatabase({
    required String technicianId,
    required double latitude,
    required double longitude,
    required String status,
    double? accuracy,
    String? address,
    String? city,
    String? state,
    String? pincode,
  }) async {
    try {
      final DatabaseReference ref = _database.ref('technician/$technicianId');

      Map<String, dynamic> locationData = {
        'technicianId': technicianId,
        'latitude': latitude,
        'longitude': longitude,
        'status': status,
        'updatedAt': ServerValue.timestamp,
        'lastActiveAt': ServerValue.timestamp,
      };

      // Add optional fields
      if (accuracy != null) locationData['accuracy'] = accuracy;
      if (address != null) locationData['address'] = address;
      if (city != null) locationData['city'] = city;
      if (state != null) locationData['state'] = state;
      if (pincode != null) locationData['pincode'] = pincode;

      // Add user skills if available
      if (_userSkills.isNotEmpty) {
        locationData['skills'] = _userSkills.join(', ');
      }

      await ref.update(locationData);
      debugPrint('Location updated in database for technician: $technicianId');
    } catch (e) {
      debugPrint('Error updating technician location in database: $e');
      rethrow;
    }
  }

  /// Update only technician status
  Future<void> _updateTechnicianStatus(String status) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      _technicianStatus = status;

      final DatabaseReference ref = _database.ref('technician/${user.uid}');
      await ref.update({
        'status': status,
        'updatedAt': ServerValue.timestamp,
        'lastActiveAt': ServerValue.timestamp,
      });

      debugPrint('Status updated for technician: ${user.uid} to $status');
    } catch (e) {
      debugPrint('Error updating technician status: $e');
    }
  }

  // ================== USER DATA METHODS ==================

  Future<void> _loadUserData() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      print('Loading user data for: ${user.uid}');

      // Load user data using the updated FirebaseService
      final currentUser = await _firebaseService.getCurrentUser();

      if (currentUser == null) {
        throw Exception('User data not found');
      }

      setState(() {
        _userName = currentUser.fullName ?? 'User';
        _userPhone = currentUser.phone ?? '';
        _userSkills = currentUser.skills ?? [];
        _errorMessage = null;
      });

      print('User data loaded successfully: $_userName');
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load user data: ${e.toString()}';
      });
      debugPrint('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ================== FIRESTORE LISTENERS ==================

  void _setupFirestoreListeners() {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('Dashboard: No authenticated user found for Firestore listeners');
        return;
      }

      print(
        'Dashboard: Setting up Firestore listeners for technician: ${user.uid}',
      );

      // Listen to instant appointments (booked status only)
      print('Dashboard: Setting up instant appointments stream...');
      _instantSubscription = _firebaseService
          .getInstantAppointmentsStream(user.uid)
          .listen(
            (snapshot) {
              print(
                'Dashboard: Instant appointments stream received ${snapshot.docs.length} documents',
              );
              print('Dashboard: Snapshot metadata: ${snapshot.metadata}');

              final appointments = <AppointmentModel>[];
              for (var doc in snapshot.docs) {
                try {
                  print('Dashboard: Processing instant appointment: ${doc.id}');
                  final data = doc.data() as Map<String, dynamic>;
                  print('Dashboard: Appointment data: $data');

                  // Check if required fields exist
                  if (data['id'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no id field',
                    );
                  }
                  if (data['customerId'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no customerId field',
                    );
                  }
                  if (data['scheduledTime'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no scheduledTime field',
                    );
                  }

                  final appointment = AppointmentModel.fromFirestore(
                    doc.id,
                    data,
                    'instant',
                  );
                  appointments.add(appointment);
                  print(
                    'Dashboard: Successfully created appointment model: ${appointment.id}',
                  );
                } catch (e) {
                  print(
                    'Dashboard: Error processing instant appointment ${doc.id}: $e',
                  );
                }
              }
              if (mounted) {
                setState(() {
                  _instantAppointments = appointments;
                });

                // Initialize countdown timers for new appointments
                for (var appointment in appointments) {
                  if (!_countdownTimers.containsKey(appointment.id)) {
                    _initializeCountdownTimer(appointment.id);
                  }
                }

                print(
                  'Dashboard: Updated instant appointments list with ${appointments.length} items',
                );
              }
            },
            onError: (error) {
              print('Dashboard: Error in instant appointments stream: $error');
            },
          );

      // Listen to slot appointments (booked status only)
      print('Dashboard: Setting up slot appointments stream...');
      _slotSubscription = _firebaseService
          .getSlotAppointmentsStream(user.uid)
          .listen(
            (snapshot) {
              print(
                'Dashboard: Slot appointments stream received ${snapshot.docs.length} documents',
              );
              print('Dashboard: Snapshot metadata: ${snapshot.metadata}');

              final appointments = <AppointmentModel>[];
              for (var doc in snapshot.docs) {
                try {
                  print('Dashboard: Processing slot appointment: ${doc.id}');
                  final data = doc.data() as Map<String, dynamic>;
                  print('Dashboard: Appointment data: $data');

                  // Check if required fields exist
                  if (data['id'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no id field',
                    );
                  }
                  if (data['customerId'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no customerId field',
                    );
                  }
                  if (data['scheduledTime'] == null) {
                    print(
                      'Dashboard: Warning - appointment ${doc.id} has no scheduledTime field',
                    );
                  }

                  final appointment = AppointmentModel.fromFirestore(
                    doc.id,
                    data,
                    'slot',
                  );
                  appointments.add(appointment);
                  print(
                    'Dashboard: Successfully created appointment model: ${appointment.id}',
                  );
                } catch (e) {
                  print(
                    'Dashboard: Error processing slot appointment ${doc.id}: $e',
                  );
                }
              }
              if (mounted) {
                setState(() {
                  _slotAppointments = appointments;
                });

                // Initialize countdown timers for new appointments
                for (var appointment in appointments) {
                  if (!_countdownTimers.containsKey(appointment.id)) {
                    _initializeCountdownTimer(appointment.id);
                  }
                }

                print(
                  'Dashboard: Updated slot appointments list with ${appointments.length} items',
                );
              }
            },
            onError: (error) {
              print('Dashboard: Error in slot appointments stream: $error');
            },
          );

      // Listen to in-progress appointments
      print('Dashboard: Setting up in-progress appointments stream...');
      _inProgressSubscription = _firebaseService
          .getInProgressAppointmentsStream(user.uid)
          .listen(
            (appointmentsData) {
              print(
                'Dashboard: In-progress appointments stream received ${appointmentsData.length} documents',
              );

              final appointments = <AppointmentModel>[];

              for (var data in appointmentsData) {
                try {
                  print(
                    'Dashboard: Processing in-progress appointment: ${data['id']}',
                  );
                  print('Dashboard: Appointment data: $data');

                  // Skip completed appointments - they should be in history
                  if (data['status'] == 'completed') {
                    print('Dashboard: Skipping completed appointment: ${data['id']}');
                    continue;
                  }

                  // Check if required fields exist
                  if (data['id'] == null) {
                    print(
                      'Dashboard: Warning - in-progress appointment has no id field',
                    );
                  }
                  if (data['customerId'] == null) {
                    print(
                      'Dashboard: Warning - in-progress appointment has no customerId field',
                    );
                  }
                  if (data['scheduledTime'] == null) {
                    print(
                      'Dashboard: Warning - in-progress appointment has no scheduledTime field',
                    );
                  }

                  final appointment = AppointmentModel.fromFirestore(
                    data['id'],
                    data,
                    data['type'] ?? 'instant',
                  );
                  appointments.add(appointment);
                  print(
                    'Dashboard: Successfully created in-progress appointment model: ${appointment.id}',
                  );
                } catch (e) {
                  print(
                    'Dashboard: Error processing in-progress appointment ${data['id']}: $e',
                  );
                }
              }

              if (mounted) {
                setState(() {
                  _inProgressAppointments = appointments;
                });
                print(
                  'Dashboard: Updated in-progress appointments list with ${appointments.length} items',
                );
              }
            },
            onError: (error) {
              print(
                'Dashboard: Error in in-progress appointments stream: $error',
              );
            },
          );

      print('Dashboard: All Firestore listeners set up successfully');
    } catch (e) {
      print('Dashboard: Error setting up Firestore listeners: $e');
    }
  }

  // ================== APPOINTMENT ACTIONS ==================

  Future<void> _handleAppointmentAction(
    String action,
    AppointmentModel appointment,
  ) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      print(
        'Dashboard: Handling appointment action: $action for ${appointment.id}',
      );

      // Update appointment status using FirebaseService
      await _firebaseService.updateAppointmentStatus(
        user.uid,
        appointment.id,
        appointment.type,
        action == 'accept' ? 'accepted' : 'rejected',
      );

      // Update customer appointment status in shared resources
      // TODO: Implement updateCustomerAppointmentStatus method in FirebaseService
      // await _firebaseService.updateCustomerAppointmentStatus(
      //   appointment.customerId,
      //   appointment.id,
      //   {
      //     'status': action == 'accept' ? 'accepted' : 'rejected',
      //     'technicianResponse': action,
      //     'respondedAt': DateTime.now().toIso8601String(),
      //     if (action == 'accept') 'destinationStatus': 'pending',
      //     if (action == 'accept') 'jobStatus': 'pending',
      //   },
      // );

      // Update technician status based on action
      if (action == 'accept') {
        await _updateTechnicianStatus('busy');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Appointment ${action}ed successfully'),
            backgroundColor: action == 'accept' ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Dashboard: Error handling appointment action: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to $action appointment: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _startService(AppointmentModel appointment) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      print('Dashboard: Starting service for appointment: ${appointment.id}');

      // Update appointment status to 'in_service'
      await _firebaseService.updateInProgressAppointmentStatus(
        user.uid,
        appointment.id,
        'in_service',
      );

      // Update customer appointment status
      // TODO: Implement updateCustomerAppointmentStatus method in FirebaseService
      // await _firebaseService.updateCustomerAppointmentStatus(
      //   appointment.customerId,
      //   appointment.id,
      //   {
      //     'jobStatus': 'working',
      //     'serviceStatus': 'Started',
      //     'serviceStartedAt': DateTime.now().toIso8601String(),
      //   },
      // );

      // Update technician status to busy
      await _updateTechnicianStatus('busy');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Service started successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Navigate to OrderDetailsScreen
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OrderDetailsScreen(
              orderId: appointment.id,
              orderType: appointment.type,
            ),
          ),
        );
      }
    } catch (e) {
      print('Dashboard: Error starting service: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to start service: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _signOut() async {
    try {
      // Stop location tracking and update status to offline before signing out
      await _stopLocationTracking();

      await _firebaseService.signOut();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AuthScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Logout failed: ${e.toString()}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: ProfileDrawer(onLogout: _signOut),
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF4DD0E1),
        elevation: 0,
        title: const Text(
          'Thozhan',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: _buildAppBarProfileImage(),
            onPressed: () {
              print('Dashboard: Profile icon tapped');
              Scaffold.of(context).openDrawer();
            },
          ),
        ),
        actions: [
          // Add refresh button for debugging
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () {
              print('Dashboard: Refresh button pressed');
              setState(() {
                _isLoading = true;
              });
              _initializeApp();
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: [
            Tab(text: 'Instant (${_instantAppointments.length})'),
            Tab(text: 'Slot (${_slotAppointments.length})'),
            Tab(text: 'In Progress (${_inProgressAppointments.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                        _errorMessage = null;
                      });
                      _initializeApp();
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAppointmentList(_instantAppointments, 'instant'),
                _buildAppointmentList(_slotAppointments, 'slot'),
                _buildInProgressList(_inProgressAppointments),
              ],
            ),
    );
  }

  Widget _buildAppointmentList(
    List<AppointmentModel> appointments,
    String type,
  ) {
    if (appointments.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'instant' ? Icons.flash_on : Icons.schedule,
              size: 64,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 16),
            Text(
              'No ${type} appointments available',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'New appointments will appear here',
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        final appointment = appointments[index];
        return _buildAppointmentCard(appointment);
      },
    );
  }

  Widget _buildInProgressList(List<AppointmentModel> appointments) {
    if (appointments.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.work_outline, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No services in progress',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Accepted appointments will appear here',
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        final appointment = appointments[index];
        return _buildInProgressAppointmentCard(appointment);
      },
    );
  }

  // Helper method to build common appointment information
  Widget _buildAppointmentInfo(AppointmentModel appointment) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Order ID: ${appointment.id}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Service: ${appointment.service}',
          style: const TextStyle(fontSize: 16, color: Colors.black87),
        ),
        const SizedBox(height: 4),
        Text(
          'Location: ${appointment.location ?? "Not specified"}',
          style: const TextStyle(fontSize: 16, color: Colors.black87),
        ),
        const SizedBox(height: 4),
        Text(
          'Date: ${appointment.date}',
          style: const TextStyle(fontSize: 16, color: Colors.black87),
        ),
        const SizedBox(height: 4),
        Text(
          'Time: ${appointment.time}',
          style: const TextStyle(fontSize: 16, color: Colors.black87),
        ),
      ],
    );
  }

  // Build appointment card for instant/slot appointments
  Widget _buildAppointmentCard(AppointmentModel appointment) {
    final remainingTime = _remainingSeconds[appointment.id] ?? _defaultCountdownSeconds;
    final timeDisplay = _formatCountdownTime(remainingTime);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: Colors.grey.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showNotificationDetailsPopup(appointment),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Header with countdown timer
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      appointment.id.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: remainingTime <= 30 ? Colors.red.shade100 : Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: remainingTime <= 30 ? Colors.red : Colors.orange,
                      ),
                    ),
                    child: Text(
                      'Time Remaining: $timeDisplay',
                      style: TextStyle(
                        color: remainingTime <= 30 ? Colors.red : Colors.orange.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Service details
              Text(
                'Service Type: ${appointment.service}',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 8),

              // Service details from services list
              if (appointment.services.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DD0E1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF4DD0E1).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4DD0E1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.build_circle,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          appointment.services.first['name'] ??
                          appointment.services.first['description'] ??
                          appointment.service,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],

              // Distance calculation
              Text(
                'Distance: ${_calculateDistance(appointment)}',
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.grey,
                ),
              ),

              const SizedBox(height: 8),

              // Estimated Price
              Text(
                'Estimated Price: ₹${appointment.totalFee.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 16),

              // Action buttons
              if (appointment.status == 'accepted')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.green),
                  ),
                  child: const Text(
                    'ACCEPTED',
                    style: TextStyle(
                      color: Colors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (appointment.status != 'accepted')
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // Reject button - smaller and more modern
                    SizedBox(
                      height: 32,
                      child: ElevatedButton(
                        onPressed: remainingTime > 0
                            ? () => _handleAppointmentAction('reject', appointment)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red, width: 1.5),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                          shadowColor: Colors.transparent,
                        ),
                        child: const Text(
                          'Reject',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Accept button - smaller and more modern
                    SizedBox(
                      height: 32,
                      child: ElevatedButton(
                        onPressed: remainingTime > 0
                            ? () => _handleAppointmentAction('accept', appointment)
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 2,
                          shadowColor: Colors.green.withOpacity(0.3),
                        ),
                        child: const Text(
                          'Accept',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // Build in-progress appointment card
  Widget _buildInProgressAppointmentCard(AppointmentModel appointment) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: const Color(0xFF4DD0E1).withOpacity(0.2),
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigateToOrderDetails(appointment),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order ID: ${appointment.id}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Customer: ${appointment.customerName}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Service: ${appointment.service}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Location: ${appointment.location ?? "Not specified"}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Date: ${appointment.date}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                      if (appointment.time.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Time: ${appointment.time}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Text(
                    'IN PROGRESS',
                    style: TextStyle(
                      color: Colors.green.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Services section
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Services:',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...appointment.services.map(
                    (service) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '• ${service['name']}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Show different buttons based on appointment status
            if (appointment.status == 'in_service') ...[
              // Job Completed button for in-service appointments
              Center(
                child: ElevatedButton(
                  onPressed: () => _handleJobCompleted(appointment),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(200, 45),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Job Completed',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ] else ...[
              // Start Service button for other statuses
              Center(
                child: ElevatedButton(
                  onPressed: () => _navigateToOrderDetails(appointment),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(200, 45),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Start Service',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    ),
    );
  }

  // Navigate to order details screen
  void _navigateToOrderDetails(AppointmentModel appointment) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderDetailsScreen(
          orderId: appointment.id,
          orderType: appointment.type,
        ),
      ),
    );
  }

  // Handle job completion and navigate to payment processing
  Future<void> _handleJobCompleted(AppointmentModel appointment) async {
    try {
      print('Dashboard: Handling job completion for appointment: ${appointment.id}');

      // Update job status to completed
      await _firebaseService.updateJobCompletionStatus(
        appointment.customerId,
        appointment.id,
        'completed',
        estimatedPrice: appointment.totalFee,
      );

      // Navigate to payment processing screen
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PaymentProcessingScreen(
              orderId: appointment.id,
              customerId: appointment.customerId,
              totalAmount: appointment.totalFee,
              orderData: {
                'serviceFee': appointment.totalFee * 0.67, // Assuming 67% service fee
                'partsCost': appointment.totalFee * 0.33,  // Assuming 33% parts cost
                'service': appointment.service,
                'customerName': appointment.customerName,
                'date': appointment.date,
                'time': appointment.time,
                'location': appointment.location,
                'services': appointment.services,
              },
            ),
          ),
        );
      }
    } catch (e) {
      print('Dashboard: Error handling job completion: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to complete job: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Show notification details popup when tapping on appointment card
  void _showNotificationDetailsPopup(AppointmentModel appointment) {
    // Convert AppointmentModel to ServiceRequestModel for the popup
    final serviceRequest = ServiceRequestModel(
      id: appointment.id,
      customerId: appointment.customerId,
      customerName: appointment.customerName,
      customerPhone: 'N/A', // AppointmentModel doesn't have phone
      serviceType: appointment.service,
      address: appointment.location ?? 'Not specified',
      assignedAt: DateTime.now().toIso8601String(),
      date: appointment.date,
      time: appointment.time,
      status: appointment.status,
      estimatedFee: appointment.totalFee,
      priority: 'Normal',
      assignedTechnicianId: '',
      assignedTechnicianName: '',
      serviceDetails: appointment.services, // Pass the service details
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => SRDetailsPopup(
        serviceRequest: serviceRequest,
      ),
    );
  }
}

class AppointmentModel {
  final String id;
  final String customerId;
  final String service;
  final String customerName;
  final String date;
  final String time;
  final String status;
  final String? location;
  final String type; // 'instant' or 'slot'
  final List<Map<String, dynamic>> services;
  final double totalFee;
  final String? updatedAt;

  AppointmentModel({
    required this.id,
    required this.customerId,
    required this.service,
    required this.customerName,
    required this.date,
    required this.time,
    required this.status,
    this.location,
    required this.type,
    required this.services,
    required this.totalFee,
    this.updatedAt,
  });

  // Updated factory method for Firestore
  factory AppointmentModel.fromFirestore(
    String id,
    Map<String, dynamic> data,
    String type,
  ) {
    // Parse scheduledTime to get date and time
    String date = '';
    String time = '';

    if (data['scheduledTime'] != null) {
      try {
        DateTime scheduledTime = DateTime.parse(data['scheduledTime']);
        date =
            '${scheduledTime.day}/${scheduledTime.month}/${scheduledTime.year}';
        time =
            '${scheduledTime.hour.toString().padLeft(2, '0')}:${scheduledTime.minute.toString().padLeft(2, '0')}';
      } catch (e) {
        print('Error parsing scheduledTime: $e');
        date = data['date'] ?? 'N/A';
        time = data['time'] ?? 'N/A';
      }
    } else {
      date = data['date'] ?? 'N/A';
      time = data['time'] ?? 'N/A';
    }

    // Extract services list
    List<Map<String, dynamic>> services = [];
    if (data['services'] != null && data['services'] is List) {
      services = List<Map<String, dynamic>>.from(
        data['services'].map((service) => Map<String, dynamic>.from(service)),
      );
    }

    return AppointmentModel(
      id: id,
      customerId: data['customerId'] ?? '',
      service: data['service'] ?? data['serviceType'] ?? 'N/A',
      customerName: data['customerName'] ?? 'Unknown Customer',
      date: date,
      time: time,
      status: data['status'] ?? 'pending',
      location: data['location'],
      type: type,
      services: services,
      totalFee: (data['totalFee'] ?? data['total'] ?? 0).toDouble(),
      updatedAt: data['updatedAt'],
    );
  }
}

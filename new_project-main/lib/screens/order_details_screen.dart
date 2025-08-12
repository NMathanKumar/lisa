import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/firebase_service.dart';
import 'service_bill_screen.dart'; // Import the new screen

class OrderDetailsScreen extends StatefulWidget {
  final String orderId;
  final String orderType;

  const OrderDetailsScreen({
    super.key,
    required this.orderId,
    required this.orderType,
  });

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  bool _isLoading = true;
  bool _isReachedLoading = false;
  String? _errorMessage;

  // Order data
  Map<String, dynamic>? _orderData;

  // Location data
  double? _customerLatitude;
  double? _customerLongitude;
  Position? _currentPosition;

  // Sample coordinates for Chennai area (you can replace with actual customer coordinates)
  final double _defaultCustomerLatitude = 13.0827;
  final double _defaultCustomerLongitude = 80.2707;

  @override
  void initState() {
    super.initState();
    _loadOrderData();
    _getCurrentLocation();
  }

  Future<void> _openMapsNavigation() async {
    if (_customerLatitude == null || _customerLongitude == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Customer location not available')),
        );
      }
      return;
    }

    try {
      print('Opening Google Maps for: $_customerLatitude, $_customerLongitude');
      final url =
          'https://www.google.com/maps/dir/?api=1&destination=$_customerLatitude,$_customerLongitude&travelmode=driving';

      final Uri uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback to basic maps URL
        final fallbackUrl =
            'https://maps.google.com/?q=$_customerLatitude,$_customerLongitude';
        final Uri fallbackUri = Uri.parse(fallbackUrl);
        if (await canLaunchUrl(fallbackUri)) {
          await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
        } else {
          throw Exception('Could not open maps application');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open maps: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _markAsReached() async {
    if (_isReachedLoading) return; // Prevent multiple taps

    try {
      setState(() {
        _isReachedLoading = true;
      });

      final user = _firebaseService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      if (_orderData == null) {
        throw Exception('Order data is not loaded');
      }

      print('OrderDetails: Starting mark as reached process...');
      print('OrderDetails: User ID: ${user.uid}');
      print('OrderDetails: Order ID: ${widget.orderId}');
      print('OrderDetails: Customer ID: ${_orderData!['customerId']}');

      // Step 1: Update appointment status to reached in technician's in_progress collection
      print('OrderDetails: Step 1 - Updating technician appointment status...');
      try {
        await _firebaseService.updateInProgressAppointmentStatus(
          user.uid,
          widget.orderId,
          'reached',
          customerId: _orderData!['customerId'],
          orderId: widget.orderId,
        );
        print('OrderDetails: ✅ Technician appointment status updated successfully');
      } catch (e) {
        print('OrderDetails: ❌ Error updating technician appointment status: $e');
        throw Exception('Failed to update technician appointment status: $e');
      }

      // Step 2: Update destination status in customer appointment
      print('OrderDetails: Step 2 - Updating destination status...');
      try {
        await _firebaseService.updateDestinationStatus(
          _orderData!['customerId'],
          widget.orderId,
          'reached',
          additionalData: {
            'reachedAt': DateTime.now().toIso8601String(),
            'technicianId': user.uid,
          },
        );
        print('OrderDetails: ✅ Destination status updated successfully');
      } catch (e) {
        print('OrderDetails: ❌ Error updating destination status: $e');
        // Don't throw here, as the main status update succeeded
        print('OrderDetails: Continuing despite destination status error...');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Marked as reached successfully'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        // Navigate to service bill screen after a short delay
        await Future.delayed(const Duration(milliseconds: 500));

        if (mounted) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ServiceBillScreen(
                orderId: widget.orderId,
                orderType: widget.orderType,
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('Error marking as reached: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to mark as reached: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isReachedLoading = false;
        });
      }
    }
  }

  Future<void> _loadOrderData() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final user = _firebaseService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      print('Loading order data for ID: ${widget.orderId}');
      // Get order data from the proper collection structure
      final orderData = await _firebaseService.getOrderData(
        technicianId: user.uid,
        orderId: widget.orderId,
      );

      if (orderData == null) {
        throw Exception('Order not found');
      }

      print('Order data loaded successfully: ${orderData.toString()}');

      setState(() {
        _orderData = orderData;
        _setCustomerLocationFromData(orderData);
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to load order data: ${e.toString()}';
      });
      print('Error loading order data: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _setCustomerLocationFromData(Map<String, dynamic> orderData) {
    try {
      var lat = orderData['latitude'];
      var lng = orderData['longitude'];

      if (lat != null && lng != null) {
        double latitude;
        double longitude;

        if (lat is String) {
          latitude = double.tryParse(lat) ?? _defaultCustomerLatitude;
        } else if (lat is num) {
          latitude = lat.toDouble();
        } else {
          latitude = _defaultCustomerLatitude;
        }

        if (lng is String) {
          longitude = double.tryParse(lng) ?? _defaultCustomerLongitude;
        } else if (lng is num) {
          longitude = lng.toDouble();
        } else {
          longitude = _defaultCustomerLongitude;
        }

        _customerLatitude = latitude;
        _customerLongitude = longitude;
        print('Using coordinates: $latitude, $longitude');
        return;
      }

      // Check for alternative field names
      var customerLat = orderData['customerLatitude'];
      var customerLng = orderData['customerLongitude'];

      if (customerLat != null && customerLng != null) {
        double latitude;
        double longitude;

        if (customerLat is String) {
          latitude = double.tryParse(customerLat) ?? _defaultCustomerLatitude;
        } else if (customerLat is num) {
          latitude = customerLat.toDouble();
        } else {
          latitude = _defaultCustomerLatitude;
        }

        if (customerLng is String) {
          longitude = double.tryParse(customerLng) ?? _defaultCustomerLongitude;
        } else if (customerLng is num) {
          longitude = customerLng.toDouble();
        } else {
          longitude = _defaultCustomerLongitude;
        }

        _customerLatitude = latitude;
        _customerLongitude = longitude;
        print('Using customer coordinates: $latitude, $longitude');
        return;
      }
    } catch (e) {
      print('Error parsing coordinates: $e');
    }

    // If coordinates are not available, use default
    print(
      'Warning: No coordinates found in order data. Using default location.',
    );
    _customerLatitude = _defaultCustomerLatitude;
    _customerLongitude = _defaultCustomerLongitude;
  }

  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('Location services are disabled.');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('Location permissions are denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('Location permissions are permanently denied');
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
      });
    } catch (e) {
      print('Error getting current location: $e');
    }
  }

  String _formatDateTime(String dateTimeStr) {
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeStr;
    }
  }

  String _calculateDistance() {
    if (_currentPosition == null ||
        _customerLatitude == null ||
        _customerLongitude == null) {
      return 'Distance unavailable';
    }

    double distanceInMeters = Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      _customerLatitude!,
      _customerLongitude!,
    );

    if (distanceInMeters < 1000) {
      return '${distanceInMeters.round()} m away';
    } else {
      return '${(distanceInMeters / 1000).toStringAsFixed(1)} km away';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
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
                      onPressed: _loadOrderData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Header
                  Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order #${widget.orderId}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Order Details Card
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            'Service Type',
                            _orderData?['service'] ?? 'N/A',
                          ),
                          _buildDetailRow(
                            'Scheduled Time',
                            _orderData?['scheduledTime'] != null
                                ? _formatDateTime(_orderData!['scheduledTime'])
                                : 'N/A',
                          ),
                          _buildDetailRow(
                            'Customer',
                            _orderData?['customerName'] ?? 'N/A',
                          ),
                          _buildDetailRow(
                            'Technician',
                            _orderData?['technician'] ?? 'You',
                          ),
                          _buildDetailRow(
                            'Status',
                            (_orderData?['status'] ?? 'N/A')
                                .toString()
                                .toUpperCase(),
                          ),
                          _buildDetailRow('Distance', _calculateDistance()),
                          if (_orderData?['services'] != null &&
                              (_orderData!['services'] as List).isNotEmpty)
                            _buildDetailRow(
                              'Service Description',
                              (_orderData!['services'] as List)
                                  .map((service) => service['description'])
                                  .join('\n'),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Customer Description Card
                  if (_orderData?['problemDescription'] != null)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Customer Description',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _orderData!['problemDescription'],
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black87,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  // Location Card (Simplified)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Customer Location',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: Colors.red,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _customerLatitude != null &&
                                          _customerLongitude != null
                                      ? 'Lat: ${_customerLatitude!.toStringAsFixed(6)}, Lng: ${_customerLongitude!.toStringAsFixed(6)}'
                                      : 'Location not available',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.my_location,
                                color: Colors.blue,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _currentPosition != null
                                      ? 'Your location: ${_currentPosition!.latitude.toStringAsFixed(6)}, ${_currentPosition!.longitude.toStringAsFixed(6)}'
                                      : 'Getting your location...',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_calculateDistance() !=
                              'Distance unavailable') ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.straighten,
                                  color: Colors.green,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _calculateDistance(),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Action Buttons
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Customer Location Button
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed:
                                (_customerLatitude != null &&
                                    _customerLongitude != null)
                                ? _openMapsNavigation
                                : null,
                            icon: const Icon(Icons.location_on),
                            label: const Text('Customer Location'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF4DD0E1),
                              side: const BorderSide(color: Color(0xFF4DD0E1)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Reached Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isReachedLoading
                                ? null
                                : _markAsReached,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4DD0E1),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            child: _isReachedLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Reached',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

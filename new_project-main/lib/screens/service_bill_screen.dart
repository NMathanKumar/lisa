import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:io';
import '../services/firebase_service.dart';
import '../services/file_upload_service.dart';
import '../services/notification_service.dart';

class ServiceBillScreen extends StatefulWidget {
  final String orderId;
  final String orderType;

  const ServiceBillScreen({
    super.key,
    required this.orderId,
    required this.orderType,
  });

  @override
  State<ServiceBillScreen> createState() => _ServiceBillScreenState();
}

class _ServiceBillScreenState extends State<ServiceBillScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final FileUploadService _fileUploadService = FileUploadService();
  final NotificationService _notificationService = NotificationService();
  
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _hasNetworkConnectivity = true;

  // Order data
  Map<String, dynamic>? _orderData;
  Map<String, dynamic>? _customerData;

  // Service details
  double _serviceFee = 0.0;
  double _partsCost = 0.0;
  double _total = 0.0;

  // Additional work
  bool _moreWorkDone = false;
  bool _inspectionRequired = false;
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  double _additionalAmount = 0.0;

  // Form validation
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isDescriptionValid = true;
  bool _isAmountValid = true;

  // Image and video lists with actual files
  List<File> _selectedImageFiles = [];
  List<File> _selectedVideoFiles = [];
  List<String> _uploadedImageUrls = [];
  List<String> _uploadedVideoUrls = [];

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _loadOrderData();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  // Check network connectivity with real implementation
  Future<void> _checkConnectivity() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      setState(() {
        _hasNetworkConnectivity = connectivityResult != ConnectivityResult.none;
      });
      
      if (!_hasNetworkConnectivity) {
        _showErrorSnackBar('No internet connection. Please check your network.');
      }
    } catch (e) {
      print('Error checking connectivity: $e');
      setState(() {
        _hasNetworkConnectivity = true; // Assume connectivity if check fails
      });
    }
  }

  // Validate and sanitize input
  String _sanitizeInput(String input) {
    return input.trim().replaceAll('<', '').replaceAll('>', '').replaceAll('"', '').replaceAll("'", '');
  }

  // Validate amount input
  bool _validateAmount(String value) {
    if (value.isEmpty) return false;
    final amount = double.tryParse(value);
    return amount != null && amount >= 0 && amount <= 10000; // Max 10,000
  }

  // Validate description input
  bool _validateDescription(String value) {
    final sanitized = _sanitizeInput(value);
    return sanitized.length >= 10 && sanitized.length <= 500; // Min 10, Max 500 chars
  }

  Future<void> _loadOrderData() async {
    if (!_hasNetworkConnectivity) {
      setState(() {
        _errorMessage = 'No internet connection. Please check your network and try again.';
        _isLoading = false;
      });
      return;
    }

    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final user = _firebaseService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Get order data from in_progress collection
      final orderData = await _firebaseService.getInProgressAppointment(
        user.uid,
        widget.orderId,
      );

      if (orderData == null) {
        throw Exception('Order not found or already completed');
      }

      // Verify the order status is 'reached' before allowing service bill
      if (orderData['status'] != 'reached') {
        throw Exception('Order status must be "reached" before accessing service bill');
      }

      // Get customer appointment data for more details
      final customerData = await _firebaseService.getCustomerAppointmentStatus(
        orderData['customerId'],
        widget.orderId,
      );

      setState(() {
        _orderData = orderData;
        _customerData = customerData;

        // Extract service details
        _serviceFee = _parseDouble(orderData['serviceFee'] ?? 0);
        _partsCost = _parseDouble(orderData['partsCost'] ?? 0);
        _total = _parseDouble(orderData['total'] ?? 0);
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

  double _parseDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  void _onMoreWorkToggle(bool value) {
    setState(() {
      _moreWorkDone = value;
      if (!value) {
        _additionalAmount = 0.0;
        _amountController.clear();
        _descriptionController.clear();
        _selectedImageFiles.clear();
        _selectedVideoFiles.clear();
        _uploadedImageUrls.clear();
        _uploadedVideoUrls.clear();
        _inspectionRequired = false;
      }
    });
  }

  void _onInspectionToggle(bool value) {
    setState(() {
      _inspectionRequired = value;
    });
  }

  void _onAmountChanged(String value) {
    setState(() {
      _additionalAmount = double.tryParse(value) ?? 0.0;
      _isAmountValid = _validateAmount(value);
    });
  }

  void _onDescriptionChanged(String value) {
    setState(() {
      _isDescriptionValid = _validateDescription(value);
    });
  }

  double get _finalTotal {
    return _total + _additionalAmount;
  }

  // Show error snackbar
  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // Show success snackbar
  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // Validate form before submission
  bool _validateForm() {
    if (!_moreWorkDone) return true; // No additional work, form is valid

    bool isValid = true;

    // Validate description if additional work is selected
    if (_moreWorkDone && _descriptionController.text.trim().isEmpty) {
      setState(() => _isDescriptionValid = false);
      isValid = false;
    }

    // Validate amount if additional work is selected
    if (_moreWorkDone && _amountController.text.trim().isEmpty) {
      setState(() => _isAmountValid = false);
      isValid = false;
    }

    if (!isValid) {
      _showErrorSnackBar('Please fill in all required fields for additional work.');
    }

    return isValid;
  }

  // Real image picker implementation
  Future<void> _pickImages() async {
    try {
      final File? imageFile = await _fileUploadService.pickImageFromGallery();
      if (imageFile != null) {
        // Validate file
        if (!_fileUploadService.validateFileType(imageFile, true)) {
          _showErrorSnackBar('Please select a valid image file (JPG, PNG)');
          return;
        }
        
        if (!_fileUploadService.validateFileSize(imageFile)) {
          _showErrorSnackBar('File size must be less than 50MB');
          return;
        }

        setState(() {
          _selectedImageFiles.add(imageFile);
        });
        
        _showSuccessSnackBar('Image selected successfully');
      }
    } catch (e) {
      _showErrorSnackBar('Error selecting image: ${e.toString()}');
    }
  }

  // Real video picker implementation
  Future<void> _pickVideos() async {
    try {
      final File? videoFile = await _fileUploadService.pickVideoFromGallery();
      if (videoFile != null) {
        // Validate file
        if (!_fileUploadService.validateFileType(videoFile, false)) {
          _showErrorSnackBar('Please select a valid video file (MP4, MOV, AVI)');
          return;
        }
        
        if (!_fileUploadService.validateFileSize(videoFile)) {
          _showErrorSnackBar('File size must be less than 50MB');
          return;
        }

        setState(() {
          _selectedVideoFiles.add(videoFile);
        });
        
        _showSuccessSnackBar('Video selected successfully');
      }
    } catch (e) {
      _showErrorSnackBar('Error selecting video: ${e.toString()}');
    }
  }

  // Upload files to Firebase Storage
  Future<void> _uploadFiles() async {
    if (_selectedImageFiles.isEmpty && _selectedVideoFiles.isEmpty) return;

    final user = _firebaseService.currentUser;
    if (user == null) return;

    try {
      // Upload images
      for (File imageFile in _selectedImageFiles) {
        final imageUrl = await _fileUploadService.uploadImage(
          imageFile,
          widget.orderId,
          user.uid,
        );
        if (imageUrl != null) {
          _uploadedImageUrls.add(imageUrl);
        }
      }

      // Upload videos
      for (File videoFile in _selectedVideoFiles) {
        final videoUrl = await _fileUploadService.uploadVideo(
          videoFile,
          widget.orderId,
          user.uid,
        );
        if (videoUrl != null) {
          _uploadedVideoUrls.add(videoUrl);
        }
      }

      print('Files uploaded successfully');
    } catch (e) {
      print('Error uploading files: $e');
      _showErrorSnackBar('Error uploading files. Please try again.');
    }
  }

  Future<void> _completeJob() async {
    if (!_hasNetworkConnectivity) {
      _showErrorSnackBar('No internet connection. Please check your network.');
      return;
    }

    if (!_validateForm()) {
      return;
    }

    if (_isSubmitting) return; // Prevent multiple submissions

    try {
      setState(() {
        _isSubmitting = true;
      });

      final user = _firebaseService.currentUser;
      if (user == null) {
        throw Exception('No authenticated user');
      }

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Upload files first if any are selected
      if (_moreWorkDone && (_selectedImageFiles.isNotEmpty || _selectedVideoFiles.isNotEmpty)) {
        await _uploadFiles();
      }

      // Prepare completion data with validation
      Map<String, dynamic> completionData = {
        'serviceFee': _serviceFee,
        'partsCost': _partsCost,
        'baseTotal': _total,
        'finalTotal': _finalTotal,
        'jobStatus': 'Completed',
        'completedAt': DateTime.now().toIso8601String(),
        'technicianId': user.uid,
      };

      // Add additional work details if applicable
      if (_moreWorkDone && _additionalAmount > 0) {
        final sanitizedDescription = _sanitizeInput(_descriptionController.text.trim());
        
        completionData.addAll({
          'additionalWork': {
            'description': sanitizedDescription,
            'amount': _additionalAmount,
            'images': _uploadedImageUrls,
            'videos': _uploadedVideoUrls,
            'inspectionRequired': _inspectionRequired,
            'submittedAt': DateTime.now().toIso8601String(),
          },
          'hasAdditionalWork': true,
        });
      }

      // Update customer appointment status with pricing
      if (_orderData != null) {
        await _firebaseService.updateJobCompletionStatus(
          _orderData!['customerId'],
          widget.orderId,
          'completed',
          estimatedPrice: _total, // Base total (service fee + parts cost)
          additionalWorkPrice: _moreWorkDone ? _additionalAmount : 0.0,
          moreWorkDoneData: _moreWorkDone && _additionalAmount > 0 ? completionData['additionalWork'] : null,
        );

        // Save detailed work completion if additional work exists
        if (_moreWorkDone && _additionalAmount > 0) {
          await _firebaseService.saveWorkCompletionDetails(
            _orderData!['customerId'],
            widget.orderId,
            {
              'description': _sanitizeInput(_descriptionController.text.trim()),
              'additionalAmount': _additionalAmount,
              'images': _uploadedImageUrls,
              'videos': _uploadedVideoUrls,
              'inspectionRequired': _inspectionRequired,
              'technicianId': user.uid,
              'submittedAt': DateTime.now().toIso8601String(),
            },
          );
        }

        // Update in-progress appointment status
        await _firebaseService.updateInProgressAppointmentStatus(
          user.uid,
          widget.orderId,
          'completed',
          customerId: _orderData!['customerId'],
          orderId: widget.orderId,
        );

        // Send notification to customer
        if (_orderData != null) {
          final technicianProfile = await _firebaseService.getTechnicianProfile(user.uid);
          final technicianName = technicianProfile?['profile']?['fullName'] ?? 'Technician';
          final serviceType = _orderData!['service'] ?? 'Service';
          
          await _notificationService.sendJobCompletionNotification(
            customerId: _orderData!['customerId'],
            orderId: widget.orderId,
            technicianName: technicianName,
            serviceType: serviceType,
            finalAmount: _finalTotal,
          );
        }
      }

      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      // Show success message and navigate back
      if (mounted) {
        _showSuccessSnackBar('Job completed successfully');
        
        // Navigate back to previous screen
        Navigator.of(context).pop();
        Navigator.of(context).pop(); // Go back to main screen
      }
    } catch (e) {
      // Close loading dialog
      if (mounted) Navigator.of(context).pop();

      _showErrorSnackBar('Failed to complete job: ${e.toString()}');
      print('Error completing job: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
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
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Service Details Header
                    Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: const EdgeInsets.all(16),
                      child: const Text(
                        'Service Details',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Estimated Fee Card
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
                              'Estimated Fee',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildFeeRow(
                              'Service Fee',
                              '\$${_serviceFee.toStringAsFixed(2)}',
                            ),
                            _buildFeeRow(
                              'Parts Cost',
                              '\$${_partsCost.toStringAsFixed(2)}',
                            ),
                            const Divider(height: 24),
                            _buildFeeRow(
                              'Total',
                              '\$${_total.toStringAsFixed(2)}',
                              isTotal: true,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Additional Work Section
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
                              'If you done more than given',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                            const SizedBox(height: 16),

                            // More Work Done Checkbox
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF4DD0E1),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: CheckboxListTile(
                                title: const Text('More worked Done'),
                                value: _moreWorkDone,
                                onChanged: (value) =>
                                    _onMoreWorkToggle(value ?? false),
                                activeColor: const Color(0xFF4DD0E1),
                              ),
                            ),

                            const SizedBox(height: 8),

                            // Inspection Checkbox
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: const Color(0xFF4DD0E1),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: CheckboxListTile(
                                title: const Text('Inspection'),
                                value: _inspectionRequired,
                                onChanged: _moreWorkDone ? (value) =>
                                    _onInspectionToggle(value ?? false) : null,
                                activeColor: const Color(0xFF4DD0E1),
                              ),
                            ),

                            // Additional work details (shown when checkbox is checked)
                            if (_moreWorkDone) ...[
                              const SizedBox(height: 16),

                              // Image Upload Section
                              const Text(
                                'Attach the image here',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4DD0E1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.add,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text('Worked Images (${_selectedImageFiles.length} selected)'),
                                  onTap: _pickImages,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Video Upload Section
                              const Text(
                                'Attach the video here',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4DD0E1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.add,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text('Worked Video (${_selectedVideoFiles.length} selected)'),
                                  onTap: _pickVideos,
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Description Field
                              TextFormField(
                                controller: _descriptionController,
                                maxLines: 4,
                                onChanged: _onDescriptionChanged,
                                validator: (value) {
                                  if (_moreWorkDone && (value?.trim().isEmpty ?? true)) {
                                    return 'Description is required for additional work';
                                  }
                                  if (_moreWorkDone && value != null && !_validateDescription(value)) {
                                    return 'Description must be between 10 and 500 characters';
                                  }
                                  return null;
                                },
                                decoration: InputDecoration(
                                  hintText: 'Write any description.......',
                                  errorText: !_isDescriptionValid && _moreWorkDone 
                                      ? 'Description must be between 10 and 500 characters'
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF4DD0E1),
                                    ),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Amount Field
                              TextFormField(
                                controller: _amountController,
                                keyboardType: TextInputType.number,
                                onChanged: _onAmountChanged,
                                validator: (value) {
                                  if (_moreWorkDone && (value?.trim().isEmpty ?? true)) {
                                    return 'Amount is required for additional work';
                                  }
                                  if (_moreWorkDone && value != null && !_validateAmount(value)) {
                                    return 'Please enter a valid amount (0-10,000)';
                                  }
                                  return null;
                                },
                                decoration: InputDecoration(
                                  labelText: 'Enter Amount',
                                  prefixIcon: const Icon(Icons.currency_rupee),
                                  suffixText: 'xxxx',
                                  errorText: !_isAmountValid && _moreWorkDone 
                                      ? 'Please enter a valid amount (0-10,000)'
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(
                                      color: Color(0xFF4DD0E1),
                                    ),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: const BorderSide(
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ),

                              if (_additionalAmount > 0) ...[
                                const SizedBox(height: 16),
                                const Divider(),
                                _buildFeeRow(
                                  'Additional Work',
                                  '\$${_additionalAmount.toStringAsFixed(2)}',
                                ),
                                _buildFeeRow(
                                  'Final Total',
                                  '\$${_finalTotal.toStringAsFixed(2)}',
                                  isTotal: true,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        color: Colors.white,
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _completeJob,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Job Completed',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeeRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 16,
              color: isTotal ? Colors.black87 : Colors.grey,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              color: Colors.black87,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}


// ignore_for_file: unnecessary_type_check

import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_1/models/user_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_application_1/services/firebase_service.dart';
import 'package:flutter_application_1/services/permission_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PersonalDetailsScreen extends StatefulWidget {
  const PersonalDetailsScreen({super.key});

  @override
  _PersonalDetailsScreenState createState() => _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends State<PersonalDetailsScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController streetController = TextEditingController();
  final TextEditingController cityController = TextEditingController();
  final TextEditingController stateController = TextEditingController();
  final TextEditingController pincodeController = TextEditingController();

  String? profileImagePath;
  bool isLoading = false;

  // Skills checklist
  Map<String, bool> skills = {
    'AC Repair': false,
    'Washing Machine Repair': false,
    'Electrical Wiring': false,
    'Refrigerator Repair': false,
    'Fan Repair': false,
    'Plumbing': false,
  };

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    emailController.dispose();
    streetController.dispose();
    cityController.dispose();
    stateController.dispose();
    pincodeController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      setState(() {
        isLoading = true;
      });

      final currentUser = await _firebaseService.getCurrentUser();
      if (!mounted || currentUser == null) return;

      // Get current Firebase Auth user for email
      final firebaseUser = FirebaseAuth.instance.currentUser;
      final userEmail = firebaseUser?.email ?? '';

      // Populate form fields with existing user data
      nameController.text = currentUser.fullName ?? '';
      phoneController.text = currentUser.phone ?? '';
      emailController.text = userEmail; // Use Firebase Auth email
      streetController.text = currentUser.streetAddress ?? '';
      cityController.text = currentUser.city ?? '';
      stateController.text = currentUser.state ?? '';
      pincodeController.text = currentUser.pincode ?? '';
      profileImagePath = currentUser.profileImagePath;

      // Set existing skills
      if (currentUser.skills != null && currentUser.skills!.isNotEmpty) {
        setState(() {
          // Reset all skills to false first
          skills.forEach((key, value) {
            skills[key] = false;
          });

          // Set user's skills to true
          for (String userSkill in currentUser.skills!) {
            if (skills.containsKey(userSkill)) {
              skills[userSkill] = true;
            }
          }
        });
      }

      debugPrint('User data loaded successfully');
    } catch (e) {
      debugPrint('Error loading user data: $e');
      _showError('Failed to load user data. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      bool hasPermission = false;

      // Request appropriate permission based on source
      if (source == ImageSource.camera) {
        hasPermission = await _requestCameraPermission();
      } else {
        hasPermission = await _requestStoragePermission();
      }

      if (!hasPermission) {
        return; // Permission dialog already shown
      }

      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );

      if (image != null && mounted) {
        setState(() {
          profileImagePath = image.path;
        });
        debugPrint('Image selected: ${image.path}');
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      _showError('Failed to pick image. Please try again.');
    }
  }

  Future<bool> _requestCameraPermission() async {
    bool hasPermission = await PermissionService.requestCameraPermission(
      context,
    );

    if (!hasPermission && mounted) {
      _showPermissionDialog(
        title: 'Camera Permission Required',
        message:
            'This app needs camera access to take photos for your profile picture.',
        onRetry: () async {
          bool granted = await PermissionService.requestCameraPermission(
            context,
          );
          if (!granted) {
            await openAppSettings();
          }
        },
      );
    }

    return hasPermission;
  }

  Future<bool> _requestStoragePermission() async {
    bool hasPermission = await PermissionService.requestStoragePermission(
      context,
    );

    if (!hasPermission && mounted) {
      _showPermissionDialog(
        title: 'Storage Permission Required',
        message:
            'This app needs storage access to select photos from your gallery.',
        onRetry: () async {
          bool granted = await PermissionService.requestStoragePermission(
            context,
          );
          if (!granted) {
            await openAppSettings();
          }
        },
      );
    }

    return hasPermission;
  }

  void _showPermissionDialog({
    required String title,
    required String message,
    required VoidCallback onRetry,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 18)),
              ),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                onRetry();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Grant Permission'),
            ),
          ],
        );
      },
    );
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Select Photo Source',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.camera_alt, color: Colors.blue),
                  ),
                  title: const Text(
                    'Take Photo',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('Use camera to capture a new photo'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.photo_library, color: Colors.green),
                  ),
                  title: const Text(
                    'Choose from Gallery',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: const Text('Select an existing photo'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _useCurrentLocation() async {
    try {
      setState(() {
        isLoading = true;
      });

      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showLocationServiceDialog();
        return;
      }

      // Request location permission
      bool hasPermission = await _requestLocationPermission();
      if (!hasPermission) {
        return; // Permission dialog already shown
      }

      debugPrint('Getting current location...');

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      debugPrint(
        'Location obtained: ${position.latitude}, ${position.longitude}',
      );

      // Try to get address from coordinates using reverse geocoding
      await _getAddressFromCoordinates(position.latitude, position.longitude);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Location updated successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error getting location: $e');
      _showError('Failed to get current location. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<bool> _requestLocationPermission() async {
    bool hasPermission = await PermissionService.requestLocationPermission(
      context,
    );

    if (!hasPermission && mounted) {
      _showPermissionDialog(
        title: 'Location Permission Required',
        message:
            'This app needs location access to automatically fill your address details.',
        onRetry: () async {
          bool granted = await PermissionService.requestLocationPermission(
            context,
          );
          if (!granted) {
            await openAppSettings();
          }
        },
      );
    }

    return hasPermission;
  }

  void _showLocationServiceDialog() {
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.location_off, color: Colors.red, size: 24),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Location Services Disabled',
                    style: TextStyle(fontSize: 18),
                    overflow: TextOverflow.ellipsis,
                    softWrap: true,
                  ),
                ),
              ],
            ),
            content: const Text(
              'Please enable location services in your device settings to use this feature.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Geolocator.openLocationSettings();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Open Settings'),
              ),
            ],
          );
        },
      );
    }
  }

  Future<void> _getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      debugPrint('Getting address for coordinates: $latitude, $longitude');

      final response = await http
          .get(
            Uri.parse(
              'https://nominatim.openstreetmap.org/reverse?format=json&lat=$latitude&lon=$longitude',
            ),
            headers: {'User-Agent': 'YourAppName/1.0'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final address = data['address'];

        debugPrint('Address data received: $address');

        if (address != null && mounted) {
          setState(() {
            // Extract address components
            streetController.text = _buildStreetAddress(address);
            cityController.text =
                address['city'] ??
                address['town'] ??
                address['village'] ??
                address['suburb'] ??
                '';
            stateController.text = address['state'] ?? '';
            pincodeController.text = address['postcode'] ?? '';
          });
          debugPrint('Address fields updated successfully');
        } else {
          _setCoordinatesAsAddress(latitude, longitude);
        }
      } else {
        debugPrint('Failed to get address: ${response.statusCode}');
        _setCoordinatesAsAddress(latitude, longitude);
      }
    } catch (e) {
      debugPrint('Error getting address from coordinates: $e');
      _setCoordinatesAsAddress(latitude, longitude);
    }
  }

  String _buildStreetAddress(Map<String, dynamic> address) {
    List<String> streetParts = [];

    if (address['house_number'] != null) {
      streetParts.add(address['house_number']);
    }
    if (address['road'] != null) {
      streetParts.add(address['road']);
    }
    if (address['neighbourhood'] != null) {
      streetParts.add(address['neighbourhood']);
    }

    return streetParts.isNotEmpty ? streetParts.join(', ') : 'Current Location';
  }

  void _setCoordinatesAsAddress(double latitude, double longitude) {
    if (mounted) {
      setState(() {
        streetController.text =
            'Lat: ${latitude.toStringAsFixed(6)}, Lon: ${longitude.toStringAsFixed(6)}';
        cityController.text = 'Current Location';
        stateController.text = 'GPS Coordinates';
        pincodeController.text = '';
      });
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  bool _validateForm() {
    if (nameController.text.trim().isEmpty) {
      _showError('Please enter your full name');
      return false;
    }
    if (phoneController.text.trim().isEmpty) {
      _showError('Please enter your phone number');
      return false;
    }
    if (phoneController.text.trim().length != 10) {
      _showError('Phone number must be exactly 10 digits');
      return false;
    }
    if (emailController.text.trim().isEmpty) {
      _showError('Please enter your email');
      return false;
    }
    if (streetController.text.trim().isEmpty) {
      _showError('Please enter your street address');
      return false;
    }
    if (cityController.text.trim().isEmpty) {
      _showError('Please enter your city');
      return false;
    }
    if (stateController.text.trim().isEmpty) {
      _showError('Please enter your state');
      return false;
    }
    if (pincodeController.text.trim().isEmpty) {
      _showError('Please enter your pincode');
      return false;
    }
    if (profileImagePath == null || profileImagePath!.isEmpty) {
      _showError('Please select a profile picture');
      return false;
    }

    // Check if at least one skill is selected
    bool hasSkills = skills.values.any((skill) => skill);
    if (!hasSkills) {
      _showError('Please select at least one skill');
      return false;
    }

    return true;
  }

  Future<void> _savePersonalDetails() async {
    if (!mounted) return;

    // Validate form
    if (!_validateForm()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final currentUser = await _firebaseService.getCurrentUser();
      if (currentUser == null) {
        _showError('User not found. Please login again.');
        return;
      }

      debugPrint('Saving details for user: ${currentUser.id}');

      // Get selected skills
      List<String> selectedSkills = skills.entries
          .where((entry) => entry.value)
          .map((entry) => entry.key)
          .toList();

      debugPrint('Selected skills: $selectedSkills');
      debugPrint('Profile image path: $profileImagePath');

      // Save user details using the updated FirebaseService method
      await _firebaseService.saveUserDetails(
        currentUser.id!,
        nameController.text.trim(),
        phoneController.text.trim(),
        emailController.text.trim(),
        streetController.text.trim(),
        cityController.text.trim(),
        stateController.text.trim(),
        pincodeController.text.trim(),
        selectedSkills,
        profileImagePath,
      );

      debugPrint('Personal details saved successfully');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Personal details saved successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Small delay to show success message
        await Future.delayed(const Duration(milliseconds: 1500));

        // Navigate to dashboard
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/dashboard');
        }
      }
    } catch (e) {
      debugPrint('Error saving personal details: $e');
      _showError('Failed to save personal details: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Personal Details',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Profile Picture Section
                Center(
                  child: Stack(
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                          boxShadow: [
                            BoxShadow(
                              color: Colors.grey.withOpacity(0.3),
                              spreadRadius: 2,
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: profileImagePath != null
                            ? ClipOval(
                                child: Image.file(
                                  File(profileImagePath!),
                                  width: 120,
                                  height: 120,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(
                                Icons.person,
                                size: 60,
                                color: Colors.grey,
                              ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _showImageSourceDialog,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: Colors.blue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 30),

                // Personal Information Section
                const Text(
                  'Personal Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),

                // Full Name
                _buildTextField(
                  controller: nameController,
                  label: 'Full Name',
                  hint: 'Enter your full name',
                  icon: Icons.person,
                ),
                const SizedBox(height: 16),

                // Phone Number
                _buildTextField(
                  controller: phoneController,
                  label: 'Mobile Number',
                  hint: 'Enter your phone number',
                  icon: Icons.phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                ),
                const SizedBox(height: 16),

                // Email ID
                _buildTextField(
                  controller: emailController,
                  label: 'Email ID',
                  hint: 'Enter your email',
                  icon: Icons.email,
                  keyboardType: TextInputType.emailAddress,
                  enabled: false,
                ),
                const SizedBox(height: 30),

                // Skills Section
                const Text(
                  'What are your skills?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Select all the skills you have expertise in. This helps us match you with the right jobs.',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 16),

                // Skills Checklist
                ...skills.keys.map((skill) => _buildSkillCheckbox(skill)),
                const SizedBox(height: 30),

                // Full Address Section
                const Text(
                  'Full Address',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),

                // Street Address
                _buildTextField(
                  controller: streetController,
                  label: 'Street Address',
                  hint: 'Enter your street address',
                  icon: Icons.home,
                ),
                const SizedBox(height: 16),

                // City and State Row
                Row(
                  children: [
                    Expanded(
                      child: _buildTextField(
                        controller: cityController,
                        label: 'City',
                        hint: 'Enter city',
                        icon: Icons.location_city,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildTextField(
                        controller: stateController,
                        label: 'State',
                        hint: 'Enter state',
                        icon: Icons.map,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Pincode
                _buildTextField(
                  controller: pincodeController,
                  label: 'Pincode',
                  hint: 'Enter pincode',
                  icon: Icons.pin_drop,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                ),
                const SizedBox(height: 16),

                // Use Current Location Button
                GestureDetector(
                  onTap: isLoading ? null : _useCurrentLocation,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          color: Colors.blue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Use my current location',
                          style: TextStyle(
                            color: Colors.blue[600],
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        if (isLoading)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.blue,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),

                // Save Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _savePersonalDetails,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 2,
                    ),
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Text(
                            'Save Details',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),

          // Loading overlay
          if (isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool enabled = true,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          enabled: enabled,
          inputFormatters: inputFormatters,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.grey),
            prefixIcon: Icon(icon, color: Colors.grey),
            filled: true,
            fillColor: enabled ? Colors.grey[100] : Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.blue, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSkillCheckbox(String skill) {
    return CheckboxListTile(
      title: Text(
        skill,
        style: const TextStyle(fontSize: 16, color: Colors.black87),
      ),
      value: skills[skill],
      onChanged: (bool? value) {
        setState(() {
          skills[skill] = value ?? false;
        });
      },
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: Colors.blue,
      dense: true,
    );
  }
}

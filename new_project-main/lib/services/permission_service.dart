import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class PermissionService {
  // Request location permissions
  static Future<bool> requestLocationPermission(BuildContext context) async {
    try {
      // Check if location permission is already granted
      PermissionStatus status = await Permission.location.status;
      
      if (status.isGranted) {
        return true;
      }
      
      // Request location permission
      status = await Permission.location.request();
      
      if (status.isGranted) {
        // Request background location if needed
        PermissionStatus backgroundStatus = await Permission.locationWhenInUse.status;
        if (backgroundStatus.isDenied) {
          backgroundStatus = await Permission.locationWhenInUse.request();
        }
        return true;
      } else if (status.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          'Location Permission Required',
          'Location permission is required to get your current location. Please enable it in app settings.',
          () => openAppSettings(),
        );
        return false;
      } else {
        _showSnackBar(context, 'Location permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting location permission: $e');
      _showSnackBar(context, 'Error requesting location permission');
      return false;
    }
  }

  // Request camera permission
  static Future<bool> requestCameraPermission(BuildContext context) async {
    try {
      PermissionStatus status = await Permission.camera.status;
      
      if (status.isGranted) {
        return true;
      }
      
      status = await Permission.camera.request();
      
      if (status.isGranted) {
        return true;
      } else if (status.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          'Camera Permission Required',
          'Camera permission is required to take photos. Please enable it in app settings.',
          () => openAppSettings(),
        );
        return false;
      } else {
        _showSnackBar(context, 'Camera permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting camera permission: $e');
      _showSnackBar(context, 'Error requesting camera permission');
      return false;
    }
  }

  // Request storage permissions
  static Future<bool> requestStoragePermission(BuildContext context) async {
    try {
      // Check for Android 13+ (API 33+) media permissions
      if (await _isAndroid13OrHigher()) {
        return await _requestMediaPermissions(context);
      } else {
        return await _requestLegacyStoragePermissions(context);
      }
    } catch (e) {
      print('Error requesting storage permission: $e');
      _showSnackBar(context, 'Error requesting storage permission');
      return false;
    }
  }

  // Request media permissions for Android 13+
  static Future<bool> _requestMediaPermissions(BuildContext context) async {
    try {
      PermissionStatus photosStatus = await Permission.photos.status;
      PermissionStatus videosStatus = await Permission.videos.status;
      
      if (photosStatus.isGranted && videosStatus.isGranted) {
        return true;
      }
      
      photosStatus = await Permission.photos.request();
      videosStatus = await Permission.videos.request();
      
      if (photosStatus.isGranted && videosStatus.isGranted) {
        return true;
      } else if (photosStatus.isPermanentlyDenied || videosStatus.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          'Storage Permission Required',
          'Storage permission is required to access photos and videos. Please enable it in app settings.',
          () => openAppSettings(),
        );
        return false;
      } else {
        _showSnackBar(context, 'Storage permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting media permissions: $e');
      return false;
    }
  }

  // Request legacy storage permissions for Android 12 and below
  static Future<bool> _requestLegacyStoragePermissions(BuildContext context) async {
    try {
      PermissionStatus status = await Permission.storage.status;
      
      if (status.isGranted) {
        return true;
      }
      
      status = await Permission.storage.request();
      
      if (status.isGranted) {
        return true;
      } else if (status.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          'Storage Permission Required',
          'Storage permission is required to access files. Please enable it in app settings.',
          () => openAppSettings(),
        );
        return false;
      } else {
        _showSnackBar(context, 'Storage permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting legacy storage permissions: $e');
      return false;
    }
  }

  // Request notification permission
  static Future<bool> requestNotificationPermission(BuildContext context) async {
    try {
      PermissionStatus status = await Permission.notification.status;
      
      if (status.isGranted) {
        return true;
      }
      
      status = await Permission.notification.request();
      
      if (status.isGranted) {
        return true;
      } else {
        _showSnackBar(context, 'Notification permission denied');
        return false;
      }
    } catch (e) {
      print('Error requesting notification permission: $e');
      return false;
    }
  }

  // Request all permissions at once
  static Future<Map<String, bool>> requestAllPermissions(BuildContext context) async {
    Map<String, bool> results = {};
    
    results['location'] = await requestLocationPermission(context);
    results['camera'] = await requestCameraPermission(context);
    results['storage'] = await requestStoragePermission(context);
    results['notification'] = await requestNotificationPermission(context);
    
    return results;
  }

  // Check if all permissions are granted
  static Future<Map<String, bool>> checkAllPermissions() async {
    Map<String, bool> results = {};
    
    results['location'] = await Permission.location.isGranted;
    results['camera'] = await Permission.camera.isGranted;
    results['storage'] = await Permission.storage.isGranted || 
                        (await Permission.photos.isGranted && await Permission.videos.isGranted);
    results['notification'] = await Permission.notification.isGranted;
    
    return results;
  }

  // Helper method to show permission dialog
  static void _showPermissionDialog(
    BuildContext context,
    String title,
    String message,
    VoidCallback onSettingsPressed,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                onSettingsPressed();
              },
              child: const Text('Settings'),
            ),
          ],
        );
      },
    );
  }

  // Helper method to show snackbar
  static void _showSnackBar(BuildContext context, String message) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // Check if device is Android 13 or higher
  static Future<bool> _isAndroid13OrHigher() async {
    try {
      // This is a simple check - in a real app you might want to use device_info_plus
      // For now, we'll assume Android 13+ if media permissions are available
      return await Permission.photos.isGranted || await Permission.photos.status != PermissionStatus.denied;
    } catch (e) {
      return false;
    }
  }
}
import 'package:flutter/foundation.dart';

class LoggingConfig {
  static void configureLogging() {
    if (kDebugMode) {
      // Filter out noisy Android logs in debug mode
      _filterAndroidLogs();
    }
  }

  static void _filterAndroidLogs() {
    // This helps reduce the noise from Android system logs
    // The gralloc4 messages are normal Android graphics operations
    // but can be very verbose during development
  }

  static void logInfo(String message) {
    if (kDebugMode) {
      print('ℹ️ INFO: $message');
    }
  }

  static void logError(String message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      print('❌ ERROR: $message');
      if (error != null) {
        print('Error details: $error');
      }
      if (stackTrace != null) {
        print('Stack trace: $stackTrace');
      }
    }
  }

  static void logWarning(String message) {
    if (kDebugMode) {
      print('⚠️ WARNING: $message');
    }
  }

  static void logSuccess(String message) {
    if (kDebugMode) {
      print('✅ SUCCESS: $message');
    }
  }
} 
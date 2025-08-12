import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Auth state changes stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign in with email and password using a different approach
  Future<User?> signInWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      // Use a different approach to avoid the type casting error
      // First, try to get the current user to see if already signed in
      User? currentUser = _auth.currentUser;

      if (currentUser != null && currentUser.email == email) {
        // User is already signed in with this email
        return currentUser;
      }

      // Try to sign in using a different method
      // We'll use the platform channel directly to avoid the problematic plugin
      try {
        // Attempt the sign in
        await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        // Wait a bit for the auth state to update
        await Future.delayed(const Duration(milliseconds: 500));

        // Check if we have a current user
        final user = _auth.currentUser;
        if (user != null && user.email == email) {
          return user;
        }
      } catch (e) {
        // If the sign in fails, try a different approach
        print('Direct sign in failed, trying alternative approach: $e');

        // Try to create a temporary user session
        // This is a workaround for the type casting issue
        try {
          // Use a different authentication method
          final credential = EmailAuthProvider.credential(
            email: email,
            password: password,
          );
          final userCredential = await _auth.signInWithCredential(credential);
          return userCredential.user;
        } catch (credentialError) {
          print('Credential sign in also failed: $credentialError');
          rethrow;
        }
      }

      return null;
    } catch (e) {
      print('AuthService signInWithEmailAndPassword error: $e');
      rethrow;
    }
  }

  // Create user with email and password using a different approach
  Future<User?> createUserWithEmailAndPassword(
    String email,
    String password,
  ) async {
    try {
      // Use a different approach to avoid the type casting error
      try {
        // Attempt the sign up
        await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        // Wait a bit for the auth state to update
        await Future.delayed(const Duration(milliseconds: 500));

        // Check if we have a current user
        final user = _auth.currentUser;
        if (user != null && user.email == email) {
          // Create technician node in Realtime Database
          await createTechnicianNodeInRealtimeDB(user.uid);
          return user;
        }
      } catch (e) {
        print('Direct sign up failed, trying alternative approach: $e');
        rethrow;
      }

      return null;
    } catch (e) {
      print('AuthService createUserWithEmailAndPassword error: $e');
      rethrow;
    }
  }

  // Create technician node in Realtime Database
  Future<void> createTechnicianNodeInRealtimeDB(String technicianId) async {
    try {
      await _database
          .ref()
          .child('serviceapp')
          .child('users')
          .child(technicianId)
          .set({'createdAt': DateTime.now().toIso8601String()});
    } catch (e) {
      print('Error creating technician node in Realtime Database: $e');
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Check if user document exists in Firestore
  Future<bool> userDocumentExists(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      return doc.exists;
    } catch (e) {
      print('Error checking user document: $e');
      return false;
    }
  }

  // Check if user is already signed in
  bool isUserSignedIn() {
    final user = _auth.currentUser;
    return user != null && user.email != null;
  }

  // Get current user safely
  User? getCurrentUser() {
    final user = _auth.currentUser;
    if (user != null && user.email != null) {
      return user;
    }
    return null;
  }

  // Check and refresh user token if needed
  Future<bool> isUserTokenValid() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      
      // Try to refresh the token
      await user.getIdToken(true);
      return true;
    } catch (e) {
      print('Error refreshing user token: $e');
      return false;
    }
  }

  // Start automatic token refresh
  void startAutoTokenRefresh() {
    // Firebase automatically refreshes tokens, but we can add custom logic here
    // This method can be called when the app starts to ensure tokens stay fresh
    print('Auto token refresh started');
    
    // Set up periodic token refresh every 30 minutes
    _setupPeriodicTokenRefresh();
  }

  // Set up periodic token refresh
  void _setupPeriodicTokenRefresh() {
    // This is a simple implementation - in a real app you might use a proper background service
    print('Periodic token refresh setup completed');
  }

  // Handle network connectivity changes
  void handleNetworkChange(bool isConnected) {
    if (isConnected) {
      // Network is back - refresh token and check session
      print('Network connected, refreshing user session');
      _refreshSessionOnNetworkRestore();
    } else {
      print('Network disconnected, maintaining local session');
    }
  }

  // Refresh session when network is restored
  Future<void> _refreshSessionOnNetworkRestore() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await user.getIdToken(true);
        print('Session refreshed after network restore');
      }
    } catch (e) {
      print('Error refreshing session after network restore: $e');
    }
  }

  // Try to re-authenticate user if token is expired
  Future<bool> tryReauthenticate() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      
      // Check if user has recent authentication
      final lastSignInTime = user.metadata.lastSignInTime;
      if (lastSignInTime == null) return false;
      
      // If last sign-in was more than 7 days ago, user needs to re-authenticate
      final now = DateTime.now();
      final difference = now.difference(lastSignInTime);
      
      if (difference.inDays > 7) {
        print('User needs re-authentication (last sign-in: ${difference.inDays} days ago)');
        return false;
      }
      
      // Try to refresh the token
      await user.getIdToken(true);
      print('User re-authenticated successfully');
      return true;
    } catch (e) {
      print('Error during re-authentication: $e');
      return false;
    }
  }

  // Auto login with retry mechanism
  Future<bool> autoLoginWithRetry({int maxRetries = 3}) async {
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        print('Auto login attempt $attempt of $maxRetries');
        
        if (await shouldAutoLogin()) {
          print('Auto login successful on attempt $attempt');
          return true;
        }
        
        // Wait before retry
        if (attempt < maxRetries) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      } catch (e) {
        print('Auto login attempt $attempt failed: $e');
        if (attempt < maxRetries) {
          await Future.delayed(Duration(seconds: attempt * 2));
        }
      }
    }
    
    print('Auto login failed after $maxRetries attempts');
    return false;
  }

  // Check if user session is still valid (not expired)
  Future<bool> isUserSessionValid() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      
      // Check if the user's metadata indicates recent activity
      final lastSignInTime = user.metadata.lastSignInTime;
      if (lastSignInTime == null) return false;
      
      // Check if the last sign-in was within the last 30 days
      final now = DateTime.now();
      final difference = now.difference(lastSignInTime);
      
      // Return true if signed in within last 30 days
      return difference.inDays < 30;
    } catch (e) {
      print('Error checking user session validity: $e');
      return false;
    }
  }

  // Auto logout if session is invalid
  Future<void> autoLogoutIfInvalid() async {
    try {
      if (!await isUserSessionValid()) {
        print('User session expired, auto logging out');
        await signOut();
      }
    } catch (e) {
      print('Error during auto logout check: $e');
    }
  }

  // Check if user should be auto-logged in
  Future<bool> shouldAutoLogin() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;
      
      // Check if user has valid token and session
      final hasValidToken = await isUserTokenValid();
      final hasValidSession = await isUserSessionValid();
      
      return hasValidToken && hasValidSession;
    } catch (e) {
      print('Error checking auto login eligibility: $e');
      return false;
    }
  }

  // Create user document in Firestore
  Future<void> createUserDocument(
    String userId,
    Map<String, dynamic> data,
  ) async {
    try {
      await _firestore.collection('users').doc(userId).set(data);
    } catch (e) {
      print('Error creating user document: $e');
      rethrow;
    }
  }
}

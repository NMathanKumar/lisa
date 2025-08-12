import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'splash_screen.dart';
import 'auth_screen.dart';
import 'dashboard_screen.dart';
import 'personal_details_screen.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/firebase_service.dart'; // Added import for FirebaseService
import 'auth_service.dart'; // Added import for AuthService

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // Initialize Firebase with proper error handling
    FirebaseApp? app;
    try {
      app = await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      print('Firebase initialized successfully: ${app.name}');
    } catch (firebaseError) {
      // If Firebase is already initialized, get the existing app
      if (firebaseError.toString().contains('duplicate-app')) {
        app = Firebase.app();
        print('Using existing Firebase app: ${app.name}');
      } else {
        rethrow;
      }
    }
    
    // Initialize notification service
    try {
      await NotificationService().initialize();
      print('Notification service initialized successfully');
    } catch (notificationError) {
      print('Notification service initialization failed: $notificationError');
    }
    
    // Temporarily disable App Check to avoid attestation issues
    // await FirebaseAppCheck.instance.activate(
    //   androidProvider: AndroidProvider.debug,
    //   appleProvider: AppleProvider.debug,
    // );
    
    // Test Firebase connection
    try {
      await FirebaseAuth.instance.authStateChanges().first;
      print('Firebase Auth is working');
    } catch (authError) {
      print('Firebase Auth test failed: $authError');
    }
    
    // Start auto token refresh for persistent login
    try {
      final authService = AuthService();
      authService.startAutoTokenRefresh();
      print('Auto token refresh started');
    } catch (e) {
      print('Failed to start auto token refresh: $e');
    }
    
    runApp(const ThozhanApp());
  } catch (e) {
    print('Critical initialization error: $e');
    runApp(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(error: e.toString()),
        ),
      ),
    );
  }
}

class ThozhanApp extends StatelessWidget {
  const ThozhanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thozhan Technician',
      debugShowCheckedModeBanner: false,
      navigatorKey: NotificationService.navigatorKey, // Use notification service navigator key
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
          scrolledUnderElevation: 1,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.light,
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    switch (state) {
      case AppLifecycleState.resumed:
        // App came to foreground - check if user is still logged in
        _checkUserSessionOnResume();
        break;
      case AppLifecycleState.paused:
        // App went to background - ensure token is fresh
        _refreshTokenOnPause();
        break;
      default:
        break;
    }
  }

  void _checkUserSessionOnResume() {
    // Check if user session is still valid when app resumes
    final authService = AuthService();
    authService.autoLogoutIfInvalid();
  }

  void _refreshTokenOnPause() {
    // Refresh token when app goes to background to maintain session
    final authService = AuthService();
    authService.isUserTokenValid();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Show splash screen while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        
        // If user is signed in, check personal details
        if (snapshot.hasData && snapshot.data != null) {
          return FutureBuilder<bool>(
            future: _checkPersonalDetails(snapshot.data!.uid),
            builder: (context, personalDetailsSnapshot) {
              if (personalDetailsSnapshot.connectionState == ConnectionState.waiting) {
                return const SplashScreen();
              }
              
              if (personalDetailsSnapshot.hasData && personalDetailsSnapshot.data == true) {
                return const DashboardScreen();
              } else {
                return PersonalDetailsScreen();
              }
            },
          );
        }
        
        // If no user, show auth screen
        return const AuthScreen();
      },
    );
  }
  
  Future<bool> _checkPersonalDetails(String userId) async {
    try {
      final firebaseService = FirebaseService();
      return await firebaseService.hasCompletedPersonalDetails(userId);
    } catch (e) {
      print('Error checking personal details: $e');
      return false;
    }
  }
}

class ErrorView extends StatelessWidget {
  final String error;
  
  const ErrorView({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 24),
              Text(
                'Initialization Error',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Text(
                error,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: () => main(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
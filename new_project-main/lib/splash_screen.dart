import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_screen.dart';
import 'dashboard_screen.dart';
import 'personal_details_screen.dart';
import 'services/firebase_service.dart';
import 'auth_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthState();
  }

  final FirebaseService _firebaseService = FirebaseService();

  _checkAuthState() async {
    try {
      // Reduced delay for faster auto-login
      await Future.delayed(const Duration(seconds: 1));

      // Check if widget is still mounted before proceeding
      if (!mounted) {
        print('SplashScreen: Widget unmounted, stopping auth check');
        return;
      }

      print('SplashScreen: Checking auth state...');
      
      // Wait for Firebase Auth to be ready
      await FirebaseAuth.instance.authStateChanges().first;
      
      // Use the improved auth service method
      final authService = AuthService();
      
      // Check if user should be auto-logged in with retry mechanism
      if (await authService.autoLoginWithRetry()) {
        User? user = authService.getCurrentUser();
        
        if (!mounted) {
          print('SplashScreen: Widget unmounted after auth check');
          return;
        }

        if (user != null) {
          print(
            'SplashScreen: User auto-logged in (${user.uid}), checking personal details...',
          );
          try {
            // Check if user has completed personal details
            final hasCompleted = await _firebaseService
                .hasCompletedPersonalDetails(user.uid);

            print('SplashScreen: Personal details completed: $hasCompleted');

            if (hasCompleted) {
              print(
                'SplashScreen: Personal details completed, navigating to dashboard',
              );
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const DashboardScreen(),
                  ),
                );
              }
            } else {
              print(
                'SplashScreen: Personal details not completed, navigating to personal details',
              );
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const PersonalDetailsScreen(),
                  ),
                );
              }
            }
          } catch (e) {
            print('SplashScreen: Error checking personal details: $e');
            // If there's an error checking personal details, go to personal details screen
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => const PersonalDetailsScreen(),
                ),
              );
            }
          }
        } else {
          print('SplashScreen: Auto-login failed, navigating to auth screen');
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const AuthScreen()),
            );
          }
        }
      } else {
        print('SplashScreen: No valid user session, navigating to auth screen');
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const AuthScreen()),
          );
        }
      }
    } catch (e) {
      print('SplashScreen: Error during auth check: $e');
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const AuthScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            const Text(
              'Thozhan',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4A90E2),
              ),
            ),
            const SizedBox(height: 40),
            const Text(
              'Connect with clients and manage your home\nservice jobs efficiently.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.black87),
            ),
            const Spacer(),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              child: ElevatedButton(
                onPressed: () {
                  if (mounted) {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AuthScreen(),
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4DD0E1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: const Text(
                  'Get Started',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}

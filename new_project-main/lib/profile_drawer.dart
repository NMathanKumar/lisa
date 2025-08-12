import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'personal_details_screen.dart';
import 'services/firebase_service.dart';
import 'models/user_model.dart';
import 'screens/history_screen.dart';

class ProfileDrawer extends StatefulWidget {
  final VoidCallback onLogout;

  const ProfileDrawer({super.key, required this.onLogout});

  @override
  State<ProfileDrawer> createState() => _ProfileDrawerState();
}

class _ProfileDrawerState extends State<ProfileDrawer> {
  final FirebaseService _firebaseService = FirebaseService();
  UserModel? _userData;
  bool _isLoading = true;
  String? _errorMessage;
  bool _imageLoading = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      print('ProfileDrawer: Loading user data for: ${user.uid}');
      
      // Use getCurrentUser method which properly fetches from nested structure
      final userData = await _firebaseService.getCurrentUser();
      
      if (userData == null) {
        throw Exception('User data not found');
      }

      setState(() {
        _userData = userData;
        _isLoading = false;
      });

      print('ProfileDrawer: User data loaded successfully');
      print('ProfileDrawer: Name: ${userData.fullName}, Phone: ${userData.phone}');
      print('ProfileDrawer: Profile Image Path: ${userData.profileImagePath}');
      
    } catch (e) {
      print('ProfileDrawer: Error loading user data: $e');
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshData() async {
    await _loadUserData();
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
      print('ProfileDrawer: Could not load image from path: $imagePath');
      return null;
    } catch (e) {
      print('ProfileDrawer: Error loading profile image: $e');
      return null;
    }
  }

  /// Build profile image widget with loading and error states
  Widget _buildProfileImage(String imagePath) {
    final imageProvider = _getProfileImage(imagePath);
    
    if (imageProvider == null) {
      // Show default icon when no image is available
      return CircleAvatar(
        radius: 50,
        backgroundColor: Colors.white,
        child: const Icon(
          Icons.person,
          size: 50,
          color: Color(0xFF4DD0E1),
        ),
      );
    }

    // Show image with loading and error handling
    return CircleAvatar(
      radius: 50,
      backgroundColor: Colors.white,
      backgroundImage: imageProvider,
      onBackgroundImageError: (exception, stackTrace) {
        print('ProfileDrawer: Error loading profile image: $exception');
        // The CircleAvatar will automatically fall back to showing the child widget
      },
      child: imageProvider is NetworkImage
          ? FutureBuilder(
              future: _precacheImage(imageProvider, context),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF4DD0E1)),
                        strokeWidth: 2,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            )
          : null,
    );
  }

  /// Precache network image to show loading state
  Future<void> _precacheImage(ImageProvider imageProvider, BuildContext context) async {
    try {
      await precacheImage(imageProvider, context);
    } catch (e) {
      print('ProfileDrawer: Error precaching image: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Container(
        color: const Color(0xFFF5F5F5),
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF4DD0E1)),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Loading profile...',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                )
              : _errorMessage != null
                  ? _buildErrorState()
                  : _buildProfileContent(),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red[300],
            ),
            const SizedBox(height: 16),
            Text(
              'Error loading profile',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _refreshData,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4DD0E1),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent() {
    final name = _userData?.fullName ?? 'Name';
    final phone = _userData?.phone ?? '9XXXXXXXX';
    final email = _userData?.email ?? '';
    final profileImagePath = _userData?.profileImagePath ?? '';

    return Column(
      children: [
        // Profile Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Color(0xFF4DD0E1),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              // Profile Image
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: _buildProfileImage(profileImagePath),
              ),
              const SizedBox(height: 16),
              
              // Name
              Text(
                name,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              
              // Phone
              if (phone.isNotEmpty && phone != '9XXXXXXXX') ...[
                const SizedBox(height: 4),
                Text(
                  phone,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                    letterSpacing: 1,
                  ),
                ),
              ],
              
              // Email
              if (email.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white60,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Profile Actions
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4DD0E1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.edit,
                    color: Color(0xFF4DD0E1),
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Edit Profile',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                subtitle: const Text(
                  'Update your personal information',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  print('ProfileDrawer: Edit profile tapped');
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PersonalDetailsScreen(),
                    ),
                  );
                  // Refresh data when returning from edit
                  await _refreshData();
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Menu Items
        _buildMenuItem(
          icon: Icons.account_balance_wallet,
          title: 'Wallet',
          subtitle: 'Manage your earnings',
          onTap: () {
            // TODO: Implement wallet functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Wallet feature coming soon')),
            );
          },
        ),

        _buildMenuItem(
          icon: Icons.history,
          title: 'History',
          subtitle: 'View completed jobs',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const HistoryScreen(),
              ),
            );
          },
        ),

        _buildMenuItem(
          icon: Icons.settings,
          title: 'Settings',
          subtitle: 'App preferences',
          onTap: () {
            // TODO: Implement settings functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Settings feature coming soon')),
            );
          },
        ),
        
        _buildMenuItem(
          icon: Icons.info_outline,
          title: 'Help Center',
          subtitle: 'Get support',
          onTap: () {
            // TODO: Implement help center functionality
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Help center feature coming soon')),
            );
          },
        ),

        const Spacer(),

        // Logout Button
        Container(
          margin: const EdgeInsets.all(16),
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to logout?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onLogout();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.logout),
            label: const Text(
              'Log Out',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF4DD0E1).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: const Color(0xFF4DD0E1),
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smartmari/screens/analytics_screen.dart';
import 'package:smartmari/screens/settings_screen.dart';
import 'package:smartmari/screens/wallets_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final User? user = FirebaseAuth.instance.currentUser;
  bool _isLoading = false;
  File? _selectedImage;
  late final Future<Map<String, dynamic>> _statsFuture;

  // Kept in sync by the StreamBuilder so AppBar actions can access it
  Map<String, dynamic>? _currentUserData;

  @override
  void initState() {
    super.initState();
    _statsFuture = _loadStats();
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (image != null) {
        setState(() => _selectedImage = File(image.path));
        await _uploadProfileImage();
      }
    } catch (e) {
      _showErrorDialog('Failed to pick image: $e');
    }
  }

  Future<void> _uploadProfileImage() async {
    if (_selectedImage == null || user == null) return;
    setState(() => _isLoading = true);
    try {
      final ref = FirebaseStorage.instance
          .ref()
          .child('user_images')
          .child('${user!.uid}.jpg');
      await ref.putFile(_selectedImage!);
      final url = await ref.getDownloadURL();
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({'image_url': url});
      setState(() {
        _selectedImage = null;
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated!')),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showErrorDialog('Failed to upload image: $e');
    }
  }

  Future<void> _showEditProfileDialog() async {
    final usernameController = TextEditingController(
      text: _currentUserData?['username'] ?? '',
    );
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Profile'),
        content: TextField(
          controller: usernameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Username',
            prefixIcon: Icon(Icons.person_outline),
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result == true && user != null) {
      final newName = usernameController.text.trim();
      if (newName.isEmpty) return;
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .update({'username': newName});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated')),
          );
        }
      } catch (e) {
        _showErrorDialog('Failed to update profile: $e');
      }
    }
  }

  Future<Map<String, dynamic>> _loadStats() async {
    if (user == null) return {};
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    final results = await Future.wait([
      FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('transactions')
          .where('type', isEqualTo: 'expense')
          .get(),
      FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .collection('income_sources')
          .get(),
    ]);

    final txDocs = results[0].docs;
    final walletCount = results[1].docs.length;

    double monthSpent = 0;
    for (final doc in txDocs) {
      final data = doc.data();
      final ts = data['created_at'];
      if (ts is Timestamp) {
        final date = ts.toDate();
        if (!date.isBefore(monthStart)) {
          monthSpent += (data['amount'] ?? data['value'] ?? 0).toDouble();
        }
      }
    }

    return {
      'txCount': txDocs.length,
      'monthSpent': monthSpent,
      'walletCount': walletCount,
    };
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (shouldSignOut == true) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: _showEditProfileDialog,
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final userData = (snapshot.hasData && snapshot.data!.exists)
              ? snapshot.data!.data() as Map<String, dynamic>
              : <String, dynamic>{
                  'username': user?.displayName ?? 'User',
                  'email': user?.email ?? '',
                  'image_url': user?.photoURL ?? '',
                };
          _currentUserData = userData;
          return _buildProfileContent(userData);
        },
      ),
    );
  }

  Widget _buildProfileContent(Map<String, dynamic> userData) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildProfileHeader(userData),
          const SizedBox(height: 24),
          _buildStatsSection(),
          const SizedBox(height: 24),
          _buildMenuSection(),
          const SizedBox(height: 24),
          _buildSignOutButton(),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(Map<String, dynamic> userData) {
    final rawImageUrl = (userData['image_url'] as String?) ?? '';
    final imageUrl = rawImageUrl.isNotEmpty ? rawImageUrl : user?.photoURL;
    final username = userData['username'] ?? 'Unknown User';
    final email = userData['email'] ?? user?.email ?? 'No email';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.secondary,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 50,
                backgroundColor: Colors.white,
                backgroundImage: _selectedImage != null
                    ? FileImage(_selectedImage!)
                    : (imageUrl != null ? NetworkImage(imageUrl) : null)
                          as ImageProvider?,
                child: (imageUrl == null && _selectedImage == null)
                    ? Icon(
                        Icons.person,
                        size: 50,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
              ),
              if (_isLoading)
                const Positioned.fill(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            username,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            email,
            style: const TextStyle(fontSize: 16, color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_user, size: 16, color: Colors.white),
                SizedBox(width: 4),
                Text(
                  'Verified User',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _statsFuture,
      builder: (context, snapshot) {
        final stats = snapshot.data ?? {};
        final txCount = (stats['txCount'] ?? 0) as int;
        final monthSpent = (stats['monthSpent'] ?? 0.0) as double;
        final walletCount = (stats['walletCount'] ?? 0) as int;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: snapshot.connectionState == ConnectionState.waiting
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem(
                      'Transactions',
                      txCount.toString(),
                      Icons.receipt_long,
                    ),
                    _buildStatItem(
                      'This Month',
                      '\$${monthSpent.toStringAsFixed(0)}',
                      Icons.trending_down,
                      Colors.red,
                    ),
                    _buildStatItem(
                      'Wallets',
                      walletCount.toString(),
                      Icons.account_balance_wallet,
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, [Color? color]) {
    return Column(
      children: [
        Icon(
          icon,
          color: color ?? Theme.of(context).colorScheme.primary,
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color ?? Theme.of(context).colorScheme.primary,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildMenuSection() {
    final menuItems = [
      MenuItem(
        icon: Icons.account_balance_wallet,
        title: 'Wallets',
        subtitle: 'Manage income sources',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const WalletsScreen()),
        ),
      ),
      MenuItem(
        icon: Icons.show_chart,
        title: 'Analytics',
        subtitle: 'Visual spending insights',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
        ),
      ),
      MenuItem(
        icon: Icons.settings,
        title: 'Settings',
        subtitle: 'Currency, notifications and preferences',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SettingsScreen()),
        ),
      ),
      MenuItem(
        icon: Icons.help_outline,
        title: 'Help & Support',
        subtitle: 'Get help and contact support',
        onTap: _showHelpDialog,
      ),
      MenuItem(
        icon: Icons.info_outline,
        title: 'About',
        subtitle: 'App version and information',
        onTap: _showAboutDialog,
      ),
    ];

    return Column(
      children: menuItems.map(_buildMenuItem).toList(),
    );
  }

  Widget _buildMenuItem(MenuItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            item.icon,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
        ),
        title: Text(
          item.title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Text(
          item.subtitle,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: Colors.grey.shade400,
        ),
        onTap: item.onTap,
      ),
    );
  }

  Widget _buildSignOutButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _signOut,
        icon: const Icon(Icons.logout),
        label: const Text('Sign Out'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.help_outline),
            SizedBox(width: 8),
            Text('Help & Support'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Frequently Asked Questions',
                style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            Text('How do I add an expense?'),
            Text(
              'Tap the + button in the navigation bar, pick a category, amount and wallet.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            SizedBox(height: 10),
            Text('How do I top up a wallet?'),
            Text(
              'Go to Wallets, find the wallet card and tap the "Top Up" button.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            SizedBox(height: 10),
            Text('How do I set a savings goal?'),
            Text(
              'Open the Budget tab and enter your monthly savings target at the top.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            SizedBox(height: 10),
            Text('How do I change my currency?'),
            Text(
              'Go to Profile → Settings → Currency and pick your preferred currency.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            SizedBox(height: 16),
            Text('Contact: support@smartmari.app',
                style: TextStyle(color: Colors.blue, fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showAboutDialog(
      context: context,
      applicationName: 'SmartMari',
      applicationVersion: '1.0.0',
      applicationIcon: Icon(
        Icons.eco,
        color: Theme.of(context).colorScheme.primary,
        size: 48,
      ),
      children: const [
        Text(
          'AI-powered expense tracking and intelligent budgeting platform designed to improve financial habits.',
        ),
        SizedBox(height: 16),
        Text(
          'Built with Flutter using modern mobile technologies. Developed by Pius Tafadzwa Nyika.',
        ),
      ],
    );
  }
}

class MenuItem {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  MenuItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}

import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../utils/shared_prefs.dart';
import '../pages/home_page.dart';
import '../pages/profile_page.dart';
import '../pages/scan_in_page.dart';
import '../pages/history_page.dart';
import 'confirm_dialog.dart';

class AppDrawer extends StatelessWidget {
  final String currentRoute;

  const AppDrawer({super.key, required this.currentRoute});

  @override
  Widget build(BuildContext context) {
    final user = SharedPrefs.getUser();

    return Drawer(
      child: Column(
        children: [
          // Header
          _buildHeader(context, user),

          // Menu Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildMenuItem(
                  context,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  title: 'Beranda',
                  route: '/home',
                  isActive: currentRoute == '/home',
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  title: 'Profile Operator',
                  route: '/profile',
                  isActive: currentRoute == '/profile',
                ),
                const Divider(),
                _buildSectionTitle('WSS Inventory'),
                _buildMenuItem(
                  context,
                  icon: Icons.qr_code_scanner_outlined,
                  activeIcon: Icons.qr_code_scanner,
                  title: 'Scan IFP WSS',
                  route: '/scan-in',
                  isActive: currentRoute == '/scan-in',
                ),
                _buildMenuItem(
                  context,
                  icon: Icons.history_outlined,
                  activeIcon: Icons.history,
                  title: 'History Stock',
                  route: '/history',
                  isActive: currentRoute == '/history',
                ),
              ],
            ),
          ),

          // Footer - Logout
          const Divider(height: 1),
          _buildLogoutButton(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, UserModel? user) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 20,
        bottom: 20,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.blue.shade700, Colors.blue.shade500],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar
          CircleAvatar(
            radius: 35,
            backgroundColor: Colors.white,
            child: Text(
              user?.initials ?? '??',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Name
          Text(
            user?.displayName ?? 'Guest',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          // NIK
          Text(
            'NIK: ${user?.nik ?? '-'}',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 14,
            ),
          ),
          // Department
          Text(
            user?.department ?? '-',
            style: TextStyle(
              color: Colors.white.withOpacity(0.8),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required IconData activeIcon,
    required String title,
    required String route,
    required bool isActive,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isActive ? Colors.blue.shade50 : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(
          isActive ? activeIcon : icon,
          color: isActive ? Colors.blue.shade700 : Colors.grey.shade700,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isActive ? Colors.blue.shade700 : Colors.grey.shade800,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: isActive
            ? () => Navigator.pop(context)
            : () => _navigateTo(context, route),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => _handleLogout(context),
          icon: const Icon(Icons.logout, color: Colors.red),
          label: const Text('Logout', style: TextStyle(color: Colors.red)),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            side: const BorderSide(color: Colors.red),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }

  void _navigateTo(BuildContext context, String route) {
    Navigator.pop(context); // Close drawer

    Widget page;
    switch (route) {
      case '/home':
        page = const HomePage();
        break;
      case '/profile':
        page = const ProfilePage();
        break;
      case '/scan-in':
        page = const ScanInPage();
        break;
      case '/history':
        page = const HistoryPage();
        break;
      default:
        page = const HomePage();
    }

    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
  }

  void _handleLogout(BuildContext context) async {
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Logout',
      message: 'Apakah Anda yakin ingin logout?',
      confirmText: 'Ya, Logout',
      confirmColor: Colors.red,
    );

    if (confirm == true) {
      // Clear user data
      await SharedPrefs.clearUser();

      if (context.mounted) {
        // Navigate ke profile
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/profile',
          (route) => false,
        );
      }
    }
  }
}

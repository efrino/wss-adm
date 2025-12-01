import 'package:flutter/material.dart';
import '../components/app_drawer.dart';
import '../components/loading_dialog.dart';
import '../components/error_dialog.dart';
import '../components/success_dialog.dart';
import '../services/user_service.dart';
import '../utils/shared_prefs.dart';
import '../models/user_model.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _nikController = TextEditingController();
  UserModel? _user;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedUser();
  }

  void _loadSavedUser() {
    final savedUser = SharedPrefs.getUser();
    if (savedUser != null) {
      setState(() {
        _user = savedUser;
        _nikController.text = savedUser.nik;
      });
    }
  }

  Future<void> _searchNik() async {
    final nik = _nikController.text.trim();
    if (nik.isEmpty) {
      ErrorDialog.show(context, message: 'NIK tidak boleh kosong');
      return;
    }

    // Validasi format NIK (contoh: E.9948, S.1234)
    if (nik.length < 2) {
      ErrorDialog.show(context, message: 'Format NIK tidak valid');
      return;
    }

    setState(() => _isLoading = true);
    LoadingDialog.show(context, message: 'Mencari data...');

    final response = await UserService.getNikData(nik);

    if (!mounted) return;
    LoadingDialog.hide(context);
    setState(() => _isLoading = false);

    if (response.success && response.data != null) {
      setState(() => _user = response.data);

      // Save to SharedPrefs
      await SharedPrefs.saveUser(response.data!);

      if (mounted) {
        SuccessDialog.show(
          context,
          title: 'Data Ditemukan',
          message: 'Selamat datang, ${response.data!.displayName}!',
        );
      }
    } else {
      ErrorDialog.show(context, message: response.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile Operator'), elevation: 0),
      drawer: const AppDrawer(currentRoute: '/profile'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Search NIK Card
            _buildSearchCard(),
            const SizedBox(height: 20),

            // Profile Card
            if (_user != null) _buildProfileCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.search, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                const Text(
                  'Cari Operator',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Masukkan NIK/Badge untuk mengambil data operator',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),

            // NIK Input - TEXT (bukan numerik)
            TextField(
              controller: _nikController,
              keyboardType: TextInputType.text,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'NIK / Badge',
                hintText: 'Contoh: E.9948',
                prefixIcon: const Icon(Icons.badge),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
                suffixIcon: _nikController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _nikController.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (value) => setState(() {}),
              onSubmitted: (_) => _searchNik(),
            ),
            const SizedBox(height: 16),

            // Search Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _searchNik,
                icon: const Icon(Icons.search),
                label: const Text('Cari Data'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          // Header with gradient
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.blue.shade600, Colors.blue.shade400],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Column(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 45,
                  backgroundColor: Colors.white,
                  child: Text(
                    _user!.initials,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Name
                Text(
                  _user!.displayName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                // NIK Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'NIK: ${_user!.nik}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Detail Info
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _buildInfoRow(
                  icon: Icons.business,
                  label: 'Department',
                  value: _user!.department,
                ),
                const Divider(height: 24),
                _buildInfoRow(
                  icon: Icons.work,
                  label: 'Jabatan',
                  value: _user!.jobTitle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.blue.shade700, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nikController.dispose();
    super.dispose();
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _authService = AuthService();
  UserModel? _user;
  Map<String, int>? _stats;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final uid = _authService.currentUserId;
    if (uid != null) {
      final userData = await _authService.getUserData(uid);
      if (userData != null) {
        final stats = await _authService.getDashboardStats(uid, userData.role);
        if (mounted) {
          setState(() {
            _user = userData;
            _stats = stats;
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
          : CustomScrollView(
              slivers: [
                _buildSliverAppBar(),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader("JOURNEY MILESTONES"),
                        _buildStatsGrid(),
                        const SizedBox(height: 48),
                        _buildSectionHeader("QUICK ACCESS"),
                        _buildNavigationList(),
                        const SizedBox(height: 60),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 250,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset("assets/images/tour_bg.png", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(
              left: 24, bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🚀  TRAVELER PROFILE', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  const SizedBox(height: 8),
                  Text('Hello, ${_user?.name.split(" ")[0] ?? "Explorer"}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/profile'),
          icon: const Icon(Icons.person_outline_rounded, color: Colors.white),
        ),
        IconButton(onPressed: _loadData, icon: const Icon(Icons.sync_rounded, color: AppColors.primaryOrange)),
      ],
    );
  }

  Widget _buildStatsGrid() {
    if (_stats == null || _stats!.isEmpty) return const SizedBox();
    final keys = _stats!.keys.toList();
    final values = _stats!.values.toList();

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 1.2),
      itemCount: keys.length,
      itemBuilder: (context, index) => _buildStatCard(keys[index], values[index].toString(), _getIconForStat(keys[index])),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: AppColors.primaryOrange, size: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
              Text(title.toUpperCase(), style: const TextStyle(fontSize: 8, color: Colors.white38, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationList() {
    return Column(
      children: [
        _navItem("Plan New Custom Trip", Icons.explore_rounded, () => Navigator.pushNamed(context, '/request_tour')),
        const SizedBox(height: 12),
        _navItem("My Booking History", Icons.history_edu_rounded, () => Navigator.pushNamed(context, '/bookings')),
        if (_user?.role == 'Admin') ...[
          const SizedBox(height: 12),
          _navItem("Admin Management Panel", Icons.admin_panel_settings_rounded, () => Navigator.pushNamed(context, '/admin')),
        ],
      ],
    );
  }

  Widget _navItem(String title, IconData icon, VoidCallback onTap) {
    return Container(
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Icon(icon, color: AppColors.primaryOrange, size: 22),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white24),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          Text(title.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
          const SizedBox(width: 16),
          const Expanded(child: Divider(color: Colors.white10)),
        ],
      ),
    );
  }

  IconData _getIconForStat(String title) {
    if (title.contains("Users")) return Icons.people_rounded;
    if (title.contains("Requests")) return Icons.pending_actions_rounded;
    if (title.contains("Packages")) return Icons.inventory_2_rounded;
    if (title.contains("Bookings")) return Icons.verified_user_rounded;
    if (title.contains("Trips")) return Icons.map_rounded;
    return Icons.analytics_rounded;
  }
}

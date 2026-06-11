import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';
import '../models/tour_request_model.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final UserModel user;
  const AdminUserDetailScreen({super.key, required this.user});

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  final _authService = AuthService();
  List<TourRequestModel> _requests = [];
  List<TourPackageModel> _bookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUserActivity();
  }

  Future<void> _fetchUserActivity() async {
    setState(() => _isLoading = true);
    final requests = await _authService.getUserRequests(widget.user.uid);
    final bookings = await _authService.getUserConfirmedPackages(widget.user.uid);
    if (mounted) {
      setState(() {
        _requests = requests;
        _bookings = bookings;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: _isLoading
                ? const Center(child: Padding(padding: EdgeInsets.all(100), child: CircularProgressIndicator(color: AppColors.primaryOrange)))
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildProfileOverview(),
                        const SizedBox(height: 48),
                        _buildSectionHeader("Active Requests"),
                        _requests.isEmpty ? _buildEmptyState("No active requests.") : Column(children: _requests.map((r) => _buildActivityCard(Icons.history_edu_rounded, r.destination, r.status, AppColors.primaryOrange)).toList()),
                        const SizedBox(height: 48),
                        _buildSectionHeader("Booking History"),
                        _bookings.isEmpty ? _buildEmptyState("No trips booked.") : Column(children: _bookings.map((b) => _buildActivityCard(Icons.verified_user_rounded, b.destination, "₹${b.price.toInt()}", AppColors.success)).toList()),
                        const SizedBox(height: 100),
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
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   const SizedBox(height: 40),
                   Container(
                    width: 90, height: 90,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle, border: Border.all(color: AppColors.primaryOrange, width: 2)),
                    alignment: Alignment.center,
                    child: Text(widget.user.name[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.user.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                  Text(widget.user.email, style: const TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileOverview() {
    return Row(
      children: [
        _statItem("REQUESTS", _requests.length.toString()),
        const SizedBox(width: 16),
        _statItem("BOOKINGS", _bookings.length.toString()),
        const SizedBox(width: 16),
        _statItem("RANK", "GOLD"),
      ],
    );
  }

  Widget _statItem(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
        child: Column(
          children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(color: AppColors.primaryOrange, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityCard(IconData icon, String title, String subtitle, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Icon(icon, color: color, size: 20),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white10),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Text(title.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
          const SizedBox(width: 16),
          const Expanded(child: Divider(color: Colors.white10)),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Text(msg, style: const TextStyle(color: Colors.white12, fontSize: 12, fontStyle: FontStyle.italic));
  }
}

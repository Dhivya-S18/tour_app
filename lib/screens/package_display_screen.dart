import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'payment_screen.dart';

class PackageDisplayScreen extends StatefulWidget {
  const PackageDisplayScreen({super.key});

  @override
  State<PackageDisplayScreen> createState() => _PackageDisplayScreenState();
}

class _PackageDisplayScreenState extends State<PackageDisplayScreen> {
  final _authService = AuthService();
  List<TourPackageModel> _packages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPackages();
  }

  Future<void> _fetchPackages() async {
    setState(() => _isLoading = true);
    final uid = _authService.currentUserId;
    if (uid != null) {
      final results = await _authService.getUserPackages(uid);
      if (mounted) {
        setState(() {
          _packages = results;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleAccept(TourPackageModel package) async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => PaymentScreen(
          package: package,
          members: 1,
          transport: package.transport,
          dateRange: DateTimeRange(start: DateTime.now(), end: DateTime.now().add(const Duration(days: 3))),
        ),
      ),
    );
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
                : _packages.isEmpty 
                  ? _buildEmptyState()
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                      itemCount: _packages.length,
                      itemBuilder: (context, index) => _buildOfferCard(_packages[index]),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 200,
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
            const Positioned(
              left: 24, bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   Text('🎁  EXCLUSIVE OFFERS', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Tour Proposals', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        IconButton(onPressed: _fetchPackages, icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryOrange)),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 100, horizontal: 40),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
              child: const Icon(Icons.hourglass_empty_rounded, size: 50, color: Colors.white24),
            ),
            const SizedBox(height: 24),
            const Text("NO OFFERS YET", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 2)),
            const SizedBox(height: 8),
            const Text("Once our Admin crafts a package for your request, it will appear here for you to finalize.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white24, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildOfferCard(TourPackageModel pkg) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(32), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("PRE-APPROVED", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 8, letterSpacing: 2)),
                    Text(pkg.destination.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  ],
                ),
                Text("₹${pkg.price.toInt()}", style: const TextStyle(color: AppColors.primaryOrange, fontSize: 24, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProposalDetail(Icons.person_pin_rounded, "Assigned Guide", pkg.guideName),
                _buildProposalDetail(Icons.hotel_rounded, "Accommodation", pkg.hotel),
                _buildProposalDetail(Icons.directions_bus_rounded, "Transport", pkg.transport),
                _buildProposalDetail(Icons.restaurant_rounded, "Culinary Plan", pkg.foodOptions),
                const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Divider(color: Color(0x0DFFFFFF))),
                if (pkg.offers.isNotEmpty) ...[
                  const Text("SPECIAL INCLUSIONS", style: TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text(pkg.offers, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5)),
                  const SizedBox(height: 32),
                ],
                Row(
                  children: [
                    Expanded(child: DesignUtils.premiumButton(label: "BOOK NOW", onPressed: () => _handleAccept(pkg))),
                    const SizedBox(width: 12),
                    Container(
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                      child: IconButton(onPressed: () => setState(() => _packages.remove(pkg)), icon: const Icon(Icons.close_rounded, color: Colors.white24)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProposalDetail(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primaryOrange, size: 16),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: const TextStyle(color: Colors.white24, fontSize: 8, fontWeight: FontWeight.w900)),
              Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}

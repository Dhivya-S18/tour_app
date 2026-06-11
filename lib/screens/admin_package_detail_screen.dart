import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/tour_package_model.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'admin_package_screen.dart';

class AdminPackageDetailScreen extends StatefulWidget {
  final TourPackageModel package;
  const AdminPackageDetailScreen({super.key, required this.package});

  @override
  State<AdminPackageDetailScreen> createState() => _AdminPackageDetailScreenState();
}

class _AdminPackageDetailScreenState extends State<AdminPackageDetailScreen> {
  final _authService = AuthService();
  late TourPackageModel _currentPackage;

  @override
  void initState() {
    super.initState();
    _currentPackage = widget.package;
  }

  void _deletePackage() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
          title: const Text("Delete Package?", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          content: const Text("This action cannot be undone.", style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Cancel", style: TextStyle(color: Colors.white38))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Delete", style: TextStyle(color: AppColors.error))),
          ],
        ),
      ),
    );
    if (confirm == true) {
      await _authService.deletePackage(_currentPackage.id);
      if (mounted) Navigator.pop(context, true);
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPriceCard(),
                  const SizedBox(height: 32),
                  _buildSectionHeader("Overview"),
                  Text(_currentPackage.description, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.6)),
                  const SizedBox(height: 32),
                  _buildQuickStats(),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Services"),
                  _buildServiceGrid(),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Itinerary"),
                  _buildListCard(_currentPackage.itinerary, Icons.event_available_rounded),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Places to Visit"),
                  _buildListCard(_currentPackage.importantPlaces, Icons.location_on_rounded),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Expanded(
              child: DesignUtils.premiumButton(
                label: "EDIT PACKAGE",
                onPressed: () async {
                  final updated = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => AdminPackageScreen(packageToEdit: _currentPackage))
                  );
                  if (updated == true) {
                    final fresh = await _authService.getPackageById(_currentPackage.id);
                    if (fresh != null) setState(() => _currentPackage = fresh);
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.error.withValues(alpha: 0.2))),
              child: IconButton(onPressed: _deletePackage, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(_currentPackage.imageUrl.isNotEmpty ? _currentPackage.imageUrl : "https://images.unsplash.com/photo-1469854523086-cc02fe5d8800?q=80&w=600", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(
              left: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.primaryOrange, borderRadius: BorderRadius.circular(8)),
                    child: Text(_currentPackage.category.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  ),
                  const SizedBox(height: 12),
                  Text(_currentPackage.destination, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900, height: 1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("BASE PRICE", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1)),
              Text("₹${_currentPackage.price.toInt()}", style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
            ],
          ),
          if (_currentPackage.isOffer)
             Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Text("${_currentPackage.discountPercentage.toInt()}% OFF", style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w900, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickStats() {
    return Row(
      children: [
        _statItem(Icons.calendar_today_rounded, "${_currentPackage.days} Days"),
        const SizedBox(width: 12),
        _statItem(Icons.verified_user_rounded, "Assigned"),
      ],
    );
  }

  Widget _statItem(IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primaryOrange, size: 18),
            const SizedBox(width: 12),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceGrid() {
    return Column(
      children: [
        _serviceRow(Icons.directions_bus_rounded, "Transport", _currentPackage.transport),
        const SizedBox(height: 16),
        _serviceRow(Icons.hotel_rounded, "Stay", _currentPackage.hotel),
        const SizedBox(height: 16),
        _serviceRow(Icons.restaurant_rounded, "Dining", _currentPackage.foodOptions),
        const SizedBox(height: 16),
        _serviceRow(Icons.badge_rounded, "Guides", _currentPackage.guideNames.join(", ")),
      ],
    );
  }

  Widget _serviceRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          Icon(icon, color: Colors.white38, size: 20),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListCard(List<String> items, IconData icon) {
    return Column(
      children: items.map((item) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
        child: Row(
          children: [
            Icon(icon, color: Colors.white24, size: 16),
            const SizedBox(width: 16),
            Expanded(child: Text(item, style: const TextStyle(color: Colors.white70, fontSize: 13))),
          ],
        ),
      )).toList(),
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
}

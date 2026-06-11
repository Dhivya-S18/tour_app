import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'admin_package_screen.dart';
import 'admin_package_detail_screen.dart';

class AdminPackageManagementScreen extends StatefulWidget {
  const AdminPackageManagementScreen({super.key});

  @override
  State<AdminPackageManagementScreen> createState() => _AdminPackageManagementScreenState();
}

class _AdminPackageManagementScreenState extends State<AdminPackageManagementScreen> {
  final _authService = AuthService();
  List<TourPackageModel> _packages = [];
  List<TourPackageModel> _filteredPackages = [];
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchPackages();
  }

  Future<void> _fetchPackages() async {
    setState(() => _isLoading = true);
    final results = await _authService.searchPackages("");
    if (mounted) {
      setState(() {
        _packages = results;
        _filteredPackages = results;
        _isLoading = false;
      });
      _applyFilter();
    }
  }

  void _applyFilter() {
    setState(() {
      _filteredPackages = _packages
          .where((p) => p.destination.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AppColors.bgDark,
        body: Column(
          children: [
            _buildHeader(),
            _buildTabBar(),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
                  : TabBarView(
                      children: [
                        _buildPackageList('All'),
                        _buildPackageList('College'),
                        _buildPackageList('Family'),
                        _buildPackageList('Leisure'),
                      ],
                    ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final success = await Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminPackageScreen()));
            if (success == true) _fetchPackages();
          },
          label: const Text("ADD PACKAGE", style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          icon: const Icon(Icons.add_rounded),
          backgroundColor: AppColors.primaryOrange,
          foregroundColor: Colors.white,
          elevation: 8,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 28),
      decoration: const BoxDecoration(
        color: AppColors.darkNavy,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('📦  Tour Catalog', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                  Text('Manage your global destinations', style: TextStyle(color: Colors.white38, fontSize: 13)),
                ],
              ),
              IconButton(
                onPressed: _fetchPackages, 
                icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.05)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          DesignUtils.customTextField(
            controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
            hint: "Search destinations...",
            icon: Icons.search_rounded,
            onToggleVisibility: () {}, // Not used here
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: const TabBar(
        isScrollable: true,
        dividerColor: Colors.transparent,
        indicatorColor: AppColors.primaryOrange,
        labelColor: AppColors.primaryOrange,
        unselectedLabelColor: Colors.white38,
        labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        indicatorPadding: EdgeInsets.symmetric(horizontal: 16),
        tabs: [
          Tab(text: "ALL"),
          Tab(text: "COLLEGE"),
          Tab(text: "FAMILY"),
          Tab(text: "LEISURE"),
        ],
      ),
    );
  }

  Widget _buildPackageList(String category) {
    final list = category == 'All' 
        ? _filteredPackages 
        : _filteredPackages.where((p) => p.category == category).toList();

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.white.withValues(alpha: 0.05)),
            const SizedBox(height: 16),
            Text("No packages found in $category", style: const TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      itemCount: list.length,
      itemBuilder: (context, index) => _buildPackageCard(list[index]),
    );
  }

  Widget _buildPackageCard(TourPackageModel pkg) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: InkWell(
        onTap: () async {
          final updated = await Navigator.push(context, MaterialPageRoute(builder: (c) => AdminPackageDetailScreen(package: pkg)));
          if (updated == true) _fetchPackages();
        },
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  pkg.imageUrl, 
                  width: 90, 
                  height: 90, 
                  fit: BoxFit.cover, 
                  errorBuilder: (_,__,___) => Container(width: 90, height: 90, color: Colors.white.withValues(alpha: 0.05)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pkg.destination, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text("₹${pkg.price.toInt()} • ${pkg.category}", style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _actionIcon(Icons.edit_note_rounded, AppColors.primaryOrange, () async {
                          final ok = await Navigator.push(context, MaterialPageRoute(builder: (c) => AdminPackageScreen(packageToEdit: pkg)));
                          if (ok == true) _fetchPackages();
                        }, "Edit"),
                        const SizedBox(width: 12),
                        _actionIcon(Icons.copy_rounded, const Color(0xFF6366F1), () async {
                          final ok = await Navigator.push(context, MaterialPageRoute(builder: (c) => AdminPackageScreen(packageToEdit: pkg, isDuplicating: true)));
                          if (ok == true) _fetchPackages();
                        }, "Duplicate"),
                        const SizedBox(width: 12),
                        _actionIcon(Icons.delete_outline_rounded, AppColors.error, () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (c) => BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                              child: AlertDialog(
                                backgroundColor: AppColors.darkNavy,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
                                title: const Text("Delete Package", style: TextStyle(color: Colors.white)),
                                content: const Text("Are you sure you want to remove this package permanently?", style: TextStyle(color: Colors.white70)),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Cancel", style: TextStyle(color: Colors.white38))),
                                  TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Delete", style: TextStyle(color: AppColors.error))),
                                ],
                              ),
                            ),
                          );
                          if (confirm == true) {
                            await _authService.deletePackage(pkg.id);
                            _fetchPackages();
                          }
                        }, "Delete"),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionIcon(IconData icon, Color color, VoidCallback onTap, String tooltip) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}

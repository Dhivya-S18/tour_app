import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'package_detail_screen.dart';

class PackageListScreen extends StatefulWidget {
  final String category;
  const PackageListScreen({super.key, required this.category});

  @override
  State<PackageListScreen> createState() => _PackageListScreenState();
}

class _PackageListScreenState extends State<PackageListScreen> {
  final _authService = AuthService();
  List<TourPackageModel> _packages = [];
  List<TourPackageModel> _filteredPackages = [];
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _loadPackages();
  }

  Future<void> _loadPackages() async {
    final list = await _authService.getPackagesByCategory(widget.category);
    if (mounted) {
      setState(() {
        _packages = list;
        _filteredPackages = list;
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
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          _buildSliverAppBar(),
        ],
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: DesignUtils.customTextField(
                controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
                hint: "Search destinations in ${widget.category}...",
                icon: Icons.search_rounded,
                onChanged: (v) { _searchQuery = v; _applyFilter(); },
              ),
            ),
            Expanded(
              child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
                : RefreshIndicator(
                    onRefresh: _loadPackages,
                    color: AppColors.primaryOrange,
                    backgroundColor: AppColors.darkNavy,
                    child: _filteredPackages.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                            itemCount: _filteredPackages.length,
                            itemBuilder: (context, index) => _buildPackageCard(_filteredPackages[index]),
                          ),
                  ),
            ),
          ],
        ),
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
            Image.network(_categoryImage(widget.category), fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(
              left: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${widget.category.toUpperCase()} COLLECTION', style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  const SizedBox(height: 8),
                  Text('Curated Destintions', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _categoryImage(String cat) {
    if (cat == 'College') return 'https://images.unsplash.com/photo-1523050853011-8c4437bcc08d?q=80&w=1000';
    if (cat == 'Family') return 'https://images.unsplash.com/photo-1511895426328-dc8714191300?q=80&w=1000';
    return 'https://images.unsplash.com/photo-1493246507139-91e8bef99c02?q=80&w=1000';
  }

  Widget _buildEmptyState() {
    return const Center(child: Text("No packages found.", style: TextStyle(color: Colors.white24)));
  }

  Widget _buildPackageCard(TourPackageModel package) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white10)),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => PackageDetailScreen(package: package))),
        borderRadius: BorderRadius.circular(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  child: Image.network(
                    package.imageUrl.isNotEmpty ? package.imageUrl : 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1?q=80&w=600',
                    height: 200, width: double.infinity, fit: BoxFit.cover,
                  ),
                ),
                if (package.isOffer)
                  Positioned(
                    top: 16,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: AppColors.primaryOrange, borderRadius: BorderRadius.circular(10)),
                      child: Text("${package.discountPercentage.toInt()}% OFF", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10)),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(package.destination, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white))),
                      Text("₹${package.price.toInt()}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.primaryOrange)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.hotel_rounded, size: 14, color: Colors.white24),
                      const SizedBox(width: 8),
                      Text(package.hotel, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      const Spacer(),
                      Text("${package.days} Days", style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

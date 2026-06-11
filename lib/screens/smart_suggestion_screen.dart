import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'package_detail_screen.dart';

class SmartSuggestionScreen extends StatefulWidget {
  const SmartSuggestionScreen({super.key});

  @override
  State<SmartSuggestionScreen> createState() => _SmartSuggestionScreenState();
}

class _SmartSuggestionScreenState extends State<SmartSuggestionScreen> {
  final AuthService _authService = AuthService();
  String? _selectedCategory;
  List<TourPackageModel> _cachedPackages = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadAllForSuggestions();
  }

  Future<void> _loadAllForSuggestions() async {
    setState(() => _isLoading = true);
    final all = await _authService.searchPackages("");
    if (mounted) {
      setState(() {
        _cachedPackages = all;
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
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    child: _selectedCategory == null 
                        ? _buildCategorySelection() 
                        : _buildDynamicSuggestionList(),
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
      leading: _selectedCategory != null 
          ? IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded), onPressed: () => setState(() => _selectedCategory = null))
          : null,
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
                   Text('🪄  AI DISCOVERY', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Find Your Vibe', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySelection() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Tailored for you", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 8),
          const Text("Select a trip style and we'll suggest destinations.", style: TextStyle(fontSize: 14, color: Colors.white38)),
          const SizedBox(height: 32),
          _buildCategoryItem("College", "Academic & Cultural Tours", Icons.school_rounded),
          const SizedBox(height: 16),
          _buildCategoryItem("Family", "Relaxing & Bonding Trips", Icons.family_restroom_rounded),
          const SizedBox(height: 16),
          _buildCategoryItem("Leisure", "Luxury & Adventure Escapes", Icons.beach_access_rounded),
        ],
      ),
    );
  }

  Widget _buildCategoryItem(String title, String subtitle, IconData icon) {
    return Container(
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: InkWell(
        onTap: () => setState(() => _selectedCategory = title),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            children: [
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.primaryOrange.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(icon, color: AppColors.primaryOrange, size: 28)),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDynamicSuggestionList() {
    final filtered = _cachedPackages.where((p) => p.category == _selectedCategory).toList();
    if (filtered.isEmpty) return const Center(child: Padding(padding: EdgeInsets.all(100), child: Text("Exploring options...", style: TextStyle(color: Colors.white24))));

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final item = filtered[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 24),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(28), border: Border.all(color: Colors.white10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                child: Image.network(item.imageUrl.isNotEmpty ? item.imageUrl : "https://images.unsplash.com/photo-1469854523086-cc02fe5d8800?q=80&w=600", height: 180, width: double.infinity, fit: BoxFit.cover),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.destination, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.white38)),
                    const SizedBox(height: 24),
                    DesignUtils.premiumButton(label: "EXPLORE NOW", onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => PackageDetailScreen(package: item)))),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'package_list_screen.dart';
import 'package_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  UserModel? _userData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUserData();
  }

  Future<void> _fetchUserData() async {
    final uid = _authService.currentUserId;
    if (uid != null) {
      final data = await _authService.getUserData(uid);
      if (mounted) {
        setState(() {
          _userData = data;
        });
        _checkIfDataExplorationNeeded();
      }
    }
  }

  Future<void> _checkIfDataExplorationNeeded() async {
    final packages = await _authService.searchPackages("");
    if (packages.isEmpty && mounted) {
      _showSeedDialog();
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSeedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          bool isSeeding = false;
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: AlertDialog(
              backgroundColor: AppColors.darkNavy,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: BorderSide(color: Colors.white10)),
              title: const Text("Initialize Experiences", style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
              content: isSeeding 
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppColors.primaryOrange),
                      const SizedBox(height: 24),
                      const Text("Preparing 60+ curated packages...", textAlign: TextAlign.center, style: TextStyle(color: Colors.white70))
                    ],
                  )
                : const Text("Initialize our curated library of sky-high and ocean-deep travel experiences to start your journey.", style: TextStyle(color: Colors.white70)),
              actions: isSeeding ? [] : [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("Later", style: TextStyle(color: Colors.white54))),
                DesignUtils.premiumButton(
                  label: "Get Started",
                  height: 44,
                  onPressed: () async {
                    setDialogState(() => isSeeding = true);
                    final success = await _authService.seedInitialPackages();
                    if (context.mounted) {
                      Navigator.pop(context);
                      if (success) {
                        _checkIfDataExplorationNeeded();
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Seeding failed. Please check connection."), backgroundColor: AppColors.error)
                        );
                        setState(() => _isLoading = false);
                      }
                    }
                  }, 
                ),
              ],
            ),
          );
        }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
          : CustomScrollView(
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   _buildWelcomeHeader(),
                   const SizedBox(height: 48),
                   DesignUtils.sectionTitle("Categories"),
                   const SizedBox(height: 20),
                   _buildCategoriesRow(),
                   const SizedBox(height: 48),
                   DesignUtils.sectionTitle("Limited Time Offers 🔥"),
                   const SizedBox(height: 20),
                   _buildOffersSection(),
                   const SizedBox(height: 48),
                   DesignUtils.sectionTitle("Manage Trips"),
                   const SizedBox(height: 20),
                   _buildQuickLinksGrid(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 320,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/notifications'),
          icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
        ),
        IconButton(
          onPressed: () => Navigator.pushNamed(context, '/profile'),
          icon: const Icon(Icons.person_outline_rounded, color: Colors.white),
        ),
        IconButton(
          onPressed: () async {
            await _authService.signOut();
            if (mounted) Navigator.pushReplacementNamed(context, '/login');
          },
          icon: const Icon(Icons.logout_rounded, color: Colors.white),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: false,
        titlePadding: const EdgeInsets.only(left: 24, bottom: 20),
        title: const Text("SMART TOUR", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24, letterSpacing: 2)),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              "assets/images/tour_bg.png",
              fit: BoxFit.cover,
            ),
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, AppColors.bgDark],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Welcome, ${_userData?.name ?? 'Traveler'}", style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 6),
            const Text("Discover your next adventure.", style: TextStyle(color: Colors.white38, fontSize: 14)),
          ],
        ),
        DesignUtils.glassCard(
          padding: const EdgeInsets.all(4),
          borderRadius: 30,
          child: GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/profile'),
            child: const CircleAvatar(
              backgroundColor: AppColors.primaryOrange,
              child: Icon(Icons.person_rounded, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoriesRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _categoryCard("College", Icons.school_rounded, const Color(0xFF6366F1)),
        _categoryCard("Family", Icons.family_restroom_rounded, const Color(0xFFEC4899)),
        _categoryCard("Leisure", Icons.wb_sunny_rounded, const Color(0xFF10B981)),
      ],
    );
  }

  Widget _categoryCard(String name, IconData icon, Color color) {
    return Expanded(
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => PackageListScreen(category: name))),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 6),
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12), 
                decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle), 
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(height: 12),
              Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOffersSection() {
    return FutureBuilder<List<TourPackageModel>>(
      future: _authService.getOfferPackages(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const Text("No active offers. Check back soon!", style: TextStyle(color: Colors.white30));
        }
        return SizedBox(
          height: 280,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: snapshot.data!.length,
            itemBuilder: (context, index) => _offerCard(snapshot.data![index]),
          ),
        );
      },
    );
  }

  Widget _offerCard(TourPackageModel pkg) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => PackageDetailScreen(package: pkg))),
      child: Container(
        width: 240,
        margin: const EdgeInsets.only(right: 20, bottom: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: Colors.white10),
          image: DecorationImage(
            image: NetworkImage(pkg.imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: AppColors.primaryOrange, borderRadius: BorderRadius.circular(10)),
                child: Text("${pkg.discountPercentage.toInt()}% OFF", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 12),
              Text(pkg.destination, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 4),
              Text("Starting at ₹${pkg.price.toInt()}", style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickLinksGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _quickLinkCard("My Trips", Icons.map_rounded, AppColors.primaryOrange, () => Navigator.pushNamed(context, '/bookings')),
        _quickLinkCard("Profile", Icons.person_rounded, const Color(0xFF6366F1), () => Navigator.pushNamed(context, '/profile')),
        _quickLinkCard("Custom Tour", Icons.add_location_alt_rounded, const Color(0xFF10B981), () => Navigator.pushNamed(context, '/request_tour')),
        _quickLinkCard("Board", Icons.dashboard_rounded, const Color(0xFFF59E0B), () => Navigator.pushNamed(context, '/dashboard')),
      ],
    );
  }

  Widget _quickLinkCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle), child: Icon(icon, color: color, size: 24)),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

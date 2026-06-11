import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'admin_package_management_screen.dart';
import 'admin_guide_management_screen.dart';
import 'admin_bookings_screen.dart';
import 'admin_payments_screen.dart';
import 'admin_requests_screen.dart';
import 'admin_booking_detail_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  int _currentIndex = 0;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      _AdminDashboardTab(onTabChange: (index) => setState(() => _currentIndex = index)),
      const AdminRequestsScreen(),
      const AdminPackageManagementScreen(),
      const AdminGuideManagementScreen(),
      const AdminBookingsScreen(),
      const AdminPaymentsScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
          color: AppColors.darkNavy,
        ),
        child: Theme(
          data: ThemeData.dark().copyWith(
            navigationBarTheme: NavigationBarThemeData(
              indicatorColor: AppColors.primaryOrange.withValues(alpha: 0.2),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold, fontSize: 12);
                }
                return const TextStyle(color: Colors.white54, fontSize: 12);
              }),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (i) => setState(() => _currentIndex = i),
            backgroundColor: AppColors.darkNavy,
            elevation: 0,
            indicatorColor: AppColors.primaryOrange.withValues(alpha: 0.2),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.dashboard_rounded, color: AppColors.primaryOrange),
                label: 'Stats',
              ),
              NavigationDestination(
                icon: Icon(Icons.mark_email_unread_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.mark_email_unread_rounded, color: AppColors.primaryOrange),
                label: 'Requests',
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.inventory_2_rounded, color: AppColors.primaryOrange),
                label: 'Packs',
              ),
              NavigationDestination(
                icon: Icon(Icons.badge_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.badge_rounded, color: AppColors.primaryOrange),
                label: 'Guides',
              ),
              NavigationDestination(
                icon: Icon(Icons.list_alt_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.list_alt_rounded, color: AppColors.primaryOrange),
                label: 'Bookings',
              ),
              NavigationDestination(
                icon: Icon(Icons.payments_outlined, color: Colors.white54),
                selectedIcon: Icon(Icons.payments_rounded, color: AppColors.primaryOrange),
                label: 'Revenue',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Dashboard Tab ────────────────────────────────────────────────────────────
class _AdminDashboardTab extends StatefulWidget {
  final Function(int) onTabChange;
  const _AdminDashboardTab({required this.onTabChange});
  @override
  State<_AdminDashboardTab> createState() => _AdminDashboardTabState();
}

class _AdminDashboardTabState extends State<_AdminDashboardTab> {
  final _auth = AuthService();
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _recentBookings = [];
  Map<String, String> _userNames = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final uid = _auth.currentUserId ?? '';
    final s = await _auth.getAdminStats(uid);
    final b = await _auth.getAllBookings(); 
    final u = await _auth.getUserNamesMap();
    if (mounted) {
      setState(() {
        _stats = s;
        _userNames = u;
        _recentBookings = b.take(5).toList();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primaryOrange,
        child: CustomScrollView(
          slivers: [
            _buildHeroBanner(),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DesignUtils.sectionTitle("Analytics Overview"),
                    const SizedBox(height: 6),
                    const Text('Live management summary', style: TextStyle(fontSize: 13, color: Colors.white24)),
                    const SizedBox(height: 24),
                    _loading
                      ? const Center(heightFactor: 3, child: CircularProgressIndicator(color: AppColors.primaryOrange))
                      : _buildStatsGrid(),
                    const SizedBox(height: 48),
                    DesignUtils.sectionTitle("Quick Actions"),
                    const SizedBox(height: 20),
                    _buildQuickActions(),
                    const SizedBox(height: 48),
                    DesignUtils.sectionTitle("Recent Activity"),
                    const SizedBox(height: 20),
                    _loading 
                      ? const SizedBox.shrink() 
                      : _buildRecentActivityList(),
                    const SizedBox(height: 32),
                    _buildAdminNote(),
                    const SizedBox(height: 60),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  SliverAppBar _buildHeroBanner() {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      actions: [
        IconButton(
          onPressed: () {
            showDialog(
              context: context,
              builder: (c) => BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: AlertDialog(
                  backgroundColor: AppColors.darkNavy,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
                  title: const Text("Sync Diagnostics", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Travelers Resolved: ${_userNames.length}", style: const TextStyle(color: Colors.white70)),
                      Text("Recent Bookings: ${_recentBookings.length}", style: const TextStyle(color: Colors.white70)),
                      const Divider(height: 24, color: Colors.white10),
                      const Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: AppColors.success, size: 16),
                          SizedBox(width: 8),
                          Text("REST Bridge Active", style: TextStyle(color: AppColors.success, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text("Close", style: TextStyle(color: Colors.white54)))],
                ),
              ),
            );
          },
          icon: const Icon(Icons.info_outline_rounded, color: Colors.white),
        ),
        IconButton(
          onPressed: () async {
            await _auth.signOut();
            if (mounted) Navigator.pushReplacementNamed(context, '/login');
          },
          icon: const Icon(Icons.logout_rounded, color: Colors.white),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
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
            const Positioned(
              left: 24,
              bottom: 30,
              right: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ADMIN PANEL', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text(
                    'Management Center',
                    style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900, height: 1.1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid() {
    final cards = [
      _StatDef('Packages', '${_stats['packages'] ?? 0}', Icons.inventory_2_rounded,
          AppColors.primaryOrange, 2),
      _StatDef('Guides', '${_stats['guides'] ?? 0}', Icons.badge_rounded,
          const Color(0xFF6366F1), 3),
      _StatDef('Bookings', '${_stats['bookings'] ?? 0}', Icons.list_alt_rounded,
          const Color(0xFF10B981), 4),
      _StatDef('Revenue', '₹${((_stats['revenue'] ?? 0) as num).toStringAsFixed(0)}',
          Icons.currency_rupee_rounded, const Color(0xFFF59E0B), 5),
    ];
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.4,
      children: cards.map(_buildStatCard).toList(),
    );
  }

  Widget _buildStatCard(_StatDef def) {
    return GestureDetector(
      onTap: () => widget.onTabChange(def.targetIndex),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white10),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: def.accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
              child: Icon(def.icon, color: def.accent, size: 20),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(def.value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
                Text(def.label, style: const TextStyle(fontSize: 11, color: Colors.white38, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        _QuickTile(
          icon: Icons.auto_fix_high_rounded,
          label: 'Seed\nPackages',
          color: AppColors.primaryOrange,
          onTap: () async {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seeding library…')));
            final ok = await _auth.seedInitialPackages();
            if (mounted) {
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(ok ? 'Library Seeded! ✅' : 'Seeding failed ❌'),
                backgroundColor: ok ? AppColors.success : AppColors.error,
              ));
              _load();
            }
          },
        ),
        const SizedBox(width: 12),
        _QuickTile(
          icon: Icons.notifications_active_rounded,
          label: 'Alerts',
          color: const Color(0xFF6366F1),
          onTap: () => Navigator.pushNamed(context, '/notifications'),
        ),
        const SizedBox(width: 12),
        _QuickTile(
          icon: Icons.manage_accounts_rounded,
          label: 'Users',
          color: const Color(0xFF10B981),
          onTap: () => Navigator.pushNamed(context, '/users'),
        ),
      ],
    );
  }

  Widget _buildRecentActivityList() {
    if (_recentBookings.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
        child: const Text('No recent activities.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white24, fontSize: 13)),
      );
    }
    return Column(
      children: _recentBookings.map((b) => _buildActivityItem(b)).toList(),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> b) {
    final status = b['status'] as String? ?? 'Pending';
    String dateStr = '—';
    try {
      dateStr = DateFormat('dd MMM').format(DateTime.parse(b['startDate'] ?? ''));
    } catch (_) {}

    return GestureDetector(
      onTap: () async {
        final updated = await Navigator.push(
          context,
          MaterialPageRoute(builder: (c) => AdminBookingDetailScreen(booking: b)),
        );
        if (updated == true) _load();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.primaryOrange.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: const Icon(Icons.shopping_cart_rounded, color: AppColors.primaryOrange, size: 18),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_userNames[b['userId']] ?? 'Traveler', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white), overflow: TextOverflow.ellipsis),
                  Text('$dateStr • ${b['packageId'] ?? ''}', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: status == 'Confirmed' ? AppColors.success.withValues(alpha: 0.1) : AppColors.pending.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(status, style: TextStyle(color: status == 'Confirmed' ? AppColors.success : AppColors.pending, fontWeight: FontWeight.bold, fontSize: 10)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminNote() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryOrange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primaryOrange.withValues(alpha: 0.2)),
      ),
      child: const Row(
        children: [
          Icon(Icons.bolt_rounded, color: AppColors.primaryOrange, size: 28),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Real-Time Sync Active ⚡', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                SizedBox(height: 4),
                Text(
                  'Refresh to sync the latest bookings and payments from the REST bridge.',
                  style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDef {
  final String label, value;
  final IconData icon;
  final Color accent;
  final int targetIndex;
  const _StatDef(this.label, this.value, this.icon, this.accent, this.targetIndex);
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _QuickTile({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 10),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

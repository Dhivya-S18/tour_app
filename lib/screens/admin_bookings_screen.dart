import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'admin_booking_detail_screen.dart';

class AdminBookingsScreen extends StatefulWidget {
  const AdminBookingsScreen({super.key});
  @override
  State<AdminBookingsScreen> createState() => _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends State<AdminBookingsScreen> {
  final _auth = AuthService();
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _filtered = [];
  Map<String, String> _userNames = {};
  bool _loading = true;
  String _searchQuery = '';
  String _statusFilter = 'All';

  final _statuses = ['All', 'Confirmed', 'Pending', 'Completed', 'Cancelled'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await _auth.getAllBookings();
    final names = await _auth.getUserNamesMap();
    if (mounted) {
      setState(() {
        _bookings = data;
        _userNames = names;
        _filtered = data;
        _loading = false;
      });
      _applyFilters();
    }
  }

  void _applyFilters() {
    setState(() {
      _filtered = _bookings.where((b) {
        final uid = (b['userId'] ?? '').toString();
        final userName = (_userNames[uid] ?? '').toLowerCase();
        final matchSearch = _searchQuery.isEmpty ||
            userName.contains(_searchQuery.toLowerCase()) ||
            uid.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (b['packageId'] ?? '').toString().toLowerCase().contains(_searchQuery.toLowerCase());
        final matchStatus = _statusFilter == 'All' || (b['status'] ?? '') == _statusFilter;
        return matchSearch && matchStatus;
      }).toList();
    });
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'Confirmed': return AppColors.success;
      case 'Pending': return AppColors.pending;
      case 'Completed': return const Color(0xFF6366F1);
      case 'Cancelled': return AppColors.error;
      default: return Colors.white24;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(child: _buildFilters()),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)))
          else if (_filtered.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.list_alt_rounded, size: 64, color: Colors.white.withValues(alpha: 0.05)),
                    const SizedBox(height: 16),
                    const Text('No bookings found', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              sliver: SliverList(delegate: SliverChildBuilderDelegate(
                (context, i) => _buildCard(_filtered[i]),
                childCount: _filtered.length,
              )),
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
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          onPressed: _load, 
          icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
          style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.05)),
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset("assets/images/tour_bg.png", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            const Positioned(
              left: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('📋  RESERVATION LOG', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Booking Records', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      color: AppColors.bgDark,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        children: [
          DesignUtils.customTextField(
            controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
            hint: "Search user or package...",
            icon: Icons.search_rounded,
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _statuses.map((s) {
                final selected = _statusFilter == s;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () { setState(() { _statusFilter = s; _applyFilters(); }); },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primaryOrange : Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: selected ? AppColors.primaryOrange : Colors.white10),
                      ),
                      child: Text(s, style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold,
                        color: selected ? Colors.white : Colors.white38,
                      )),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> b) {
    final status = b['status'] as String? ?? 'Pending';
    String startStr = '—', endStr = '—';
    try {
      startStr = DateFormat('dd MMM').format(DateTime.parse(b['startDate'] ?? ''));
      endStr = DateFormat('dd MMM').format(DateTime.parse(b['endDate'] ?? ''));
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: InkWell(
        onTap: () async {
          final updated = await Navigator.push(
            context,
            MaterialPageRoute(builder: (c) => AdminBookingDetailScreen(booking: b)),
          );
          if (updated == true) _load();
        },
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                   Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                       Text(_userNames[b['userId']] ?? 'Traveler',
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                       const SizedBox(height: 4),
                       Text("PKG: ${b['packageId'] ?? '—'}", style: const TextStyle(fontSize: 11, color: Colors.white38)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                    child: Text(status.toUpperCase(), style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w900, fontSize: 10)),
                  ),
                ],
              ),
              const Divider(height: 32, color: Colors.white10),
              Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, size: 14, color: Colors.white24),
                  const SizedBox(width: 8),
                  Text('$startStr - $endStr', style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  const Icon(Icons.people_outline_rounded, size: 14, color: Colors.white24),
                  const SizedBox(width: 4),
                  Text('${b['members'] ?? 1} Travelers', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

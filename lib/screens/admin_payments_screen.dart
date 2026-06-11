import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});
  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  final _auth = AuthService();
  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  String _searchQuery = '';
  String _statusFilter = 'All';
  double _totalRevenue = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await _auth.getAllPayments();
    if (mounted) {
      final revenue = data.fold<double>(0.0, (sum, p) {
        if ((p['paymentStatus'] ?? '') == 'Success') {
          return sum + ((p['amount'] ?? 0) as num).toDouble();
        }
        return sum;
      });
      setState(() {
        _payments = data;
        _filtered = data;
        _totalRevenue = revenue;
        _loading = false;
      });
      _applyFilters();
    }
  }

  void _applyFilters() {
    setState(() {
      _filtered = _payments.where((p) {
        final matchSearch = _searchQuery.isEmpty ||
            (p['userId'] ?? '').toString().toLowerCase().contains(_searchQuery.toLowerCase()) ||
            (p['packageId'] ?? '').toString().toLowerCase().contains(_searchQuery.toLowerCase());
        final matchStatus = _statusFilter == 'All' || (p['paymentStatus'] ?? '') == _statusFilter;
        return matchSearch && matchStatus;
      }).toList();
    });
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'Success': return AppColors.success;
      case 'Failed': return AppColors.error;
      case 'Pending': return AppColors.pending;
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
                    Icon(Icons.payments_rounded, size: 64, color: Colors.white.withValues(alpha: 0.05)),
                    const SizedBox(height: 16),
                    const Text('No transactions found', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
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
      expandedHeight: 240,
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
            Positioned(
              left: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('💰  FINANCIALS', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  const SizedBox(height: 8),
                  const Text('Revenue Tracking', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.account_balance_wallet_rounded, color: AppColors.success, size: 18),
                        const SizedBox(width: 10),
                        Text(
                          'TOTAL: ₹${_totalRevenue.toStringAsFixed(0)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                      ],
                    ),
                  ),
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
            hint: "Search by user or package...",
            icon: Icons.search_rounded,
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'Success', 'Pending', 'Failed'].map((s) {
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

  Widget _buildCard(Map<String, dynamic> p) {
    final status = p['paymentStatus'] as String? ?? 'Pending';
    final amount = (p['amount'] ?? 0) as num;
    String timeStr = '—';
    try {
      timeStr = DateFormat('dd MMM, hh:mm a').format(DateTime.parse(p['timestamp'] ?? ''));
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: Icon(status == 'Success' ? Icons.check_rounded : Icons.priority_high_rounded, color: _statusColor(status), size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p['userId'] ?? 'Traveler', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14), overflow: TextOverflow.ellipsis),
                      Text(p['packageId'] ?? '—', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    ],
                  ),
                ),
                Text('₹${amount.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: _statusColor(status))),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                 Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                  child: Text(status.toUpperCase(), style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w900, fontSize: 9)),
                ),
                Text(timeStr, style: const TextStyle(color: Colors.white24, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

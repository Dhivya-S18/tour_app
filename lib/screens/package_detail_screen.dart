import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/tour_package_model.dart';
import '../models/tour_request_model.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class PackageDetailScreen extends StatefulWidget {
  final TourPackageModel package;
  final bool isGuest;
  const PackageDetailScreen({super.key, required this.package, this.isGuest = false});

  @override
  State<PackageDetailScreen> createState() => _PackageDetailScreenState();
}

class _PackageDetailScreenState extends State<PackageDetailScreen> {
  final _authService = AuthService();
  DateTime _startDate = DateTime.now().add(const Duration(days: 7));
  int _members = 1;
  int _durationDays = 3;
  bool _isSubmitting = false;
  String _selectedTransport = 'Non-AC';

  @override
  void initState() {
    super.initState();
    _durationDays = widget.package.days;
    _selectedTransport = widget.package.transport;
  }

  Future<void> _submitRequest() async {
    setState(() => _isSubmitting = true);
    final uid = _authService.currentUserId ?? 'guest';
    
    // Check JWT before protected action
    final token = _authService.currentJWT;
    if (!_authService.validateSimulatedJWT(token)) {
       setState(() => _isSubmitting = false);
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Session expired. Please login again."), backgroundColor: AppColors.error));
       Navigator.pushReplacementNamed(context, '/login');
       return;
    }

    final userProfile = await _authService.getUserData(uid);
    final request = TourRequestModel(
      id: "REQ_${DateTime.now().millisecondsSinceEpoch}",
      userId: uid,
      userName: userProfile?.name ?? 'Guest User',
      destination: widget.package.destination,
      members: _members,
      startDate: _startDate,
      endDate: _startDate.add(Duration(days: _durationDays)),
      durationDays: _durationDays,
      foodPreference: 'Included', 
      transportPreference: _selectedTransport,
      createdAt: DateTime.now().toIso8601String(),
      status: 'Pending',
    );

    final result = await _authService.submitTourRequest(request);
    if (mounted) {
      setState(() => _isSubmitting = false);
      if (result == null) _showSuccessDialog();
      else ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result), backgroundColor: AppColors.error));
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: BorderSide(color: Colors.white10)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 70),
              const SizedBox(height: 24),
              const Text("Plan Submitted!", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 12),
              const Text("We'll review your request and assign a guide shortly. Check your dashboard for updates.", textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 13)),
              const SizedBox(height: 32),
              DesignUtils.premiumButton(label: "DONE", onPressed: () { Navigator.pop(c); Navigator.pop(context); }),
            ],
          ),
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPriceSection(),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Overview"),
                  Text(widget.package.description, style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.6)),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Itinerary"),
                  ...widget.package.itinerary.map((step) => _buildDetailTile(Icons.explore_rounded, step)),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Visual Highlights"),
                  _buildListCard(widget.package.importantPlaces, Icons.photo_camera_rounded),
                  const SizedBox(height: 60),
                  _buildCustomizer(),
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
      expandedHeight: 400,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(widget.package.imageUrl.isNotEmpty ? widget.package.imageUrl : "https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1?q=80&w=1000", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(
              left: 24, bottom: 24, right: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.primaryOrange, borderRadius: BorderRadius.circular(8)),
                    child: Text(widget.package.category.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 2)),
                  ),
                  const SizedBox(height: 12),
                  Text(widget.package.destination, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceSection() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("PER PERSON", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10)),
            Text("₹${widget.package.price.toInt()}", style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
          child: Row(
            children: [
              IconButton(onPressed: () => setState(() => _members > 1 ? _members-- : null), icon: const Icon(Icons.remove_circle_outline, color: Colors.white24, size: 20)),
              Text("$_members", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              IconButton(onPressed: () => setState(() => _members++), icon: const Icon(Icons.add_circle_outline, color: AppColors.primaryOrange, size: 20)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomizer() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(32), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("CUSTOMIZE & BOOK", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
          const SizedBox(height: 24),
          _buildItemLabel("Start Date"),
          InkWell(
            onTap: () async {
              final d = await showDatePicker(
                context: context, 
                initialDate: _startDate, 
                firstDate: DateTime.now(), 
                lastDate: DateTime.now().add(const Duration(days: 365)), 
                builder: (context, child) {
                  return Theme(
                    data: ThemeData.dark().copyWith(
                      colorScheme: const ColorScheme.dark(primary: AppColors.primaryOrange),
                    ),
                    child: child!,
                  );
                },
              );
              if (d != null) setState(() => _startDate = d);
            },
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, color: Colors.white38, size: 18),
                  const SizedBox(width: 12),
                  Text(DateFormat('dd MMM yyyy').format(_startDate), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildItemLabel("Transport Preference"),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedTransport,
                isExpanded: true,
                dropdownColor: AppColors.darkNavy,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                items: [widget.package.transport, 'Premium AC Bus', 'Private Luxury SUV'].toSet().map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (v) => setState(() => _selectedTransport = v!),
              ),
            ),
          ),
          const SizedBox(height: 40),
          DesignUtils.premiumButton(
            label: widget.isGuest ? "LOGIN TO BOOK" : "SUBMIT BOOKING",
            onPressed: widget.isGuest ? () => Navigator.pushNamed(context, '/login') : _submitRequest,
            isLoading: _isSubmitting,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailTile(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white24, size: 18),
          const SizedBox(width: 16),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5))),
        ],
      ),
    );
  }

  Widget _buildListCard(List<String> items, IconData icon) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primaryOrange, size: 12),
            const SizedBox(width: 8),
            Text(item, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Text(title.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
          const SizedBox(width: 16),
          const Expanded(child: Divider(color: Colors.white10)),
        ],
      ),
    );
  }

  Widget _buildItemLabel(String label) {
    return Text(label.toUpperCase(), style: const TextStyle(color: Colors.white38, fontWeight: FontWeight.w900, fontSize: 9));
  }
}

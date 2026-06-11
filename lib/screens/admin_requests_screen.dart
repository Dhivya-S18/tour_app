import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_request_model.dart';
import '../models/guide_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminRequestsScreen extends StatefulWidget {
  const AdminRequestsScreen({super.key});

  @override
  State<AdminRequestsScreen> createState() => _AdminRequestsScreenState();
}

class _AdminRequestsScreenState extends State<AdminRequestsScreen> {
  final _authService = AuthService();
  List<TourRequestModel> _requests = [];
  List<TourRequestModel> _filteredRequests = [];
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchRequests();
  }

  Future<void> _fetchRequests() async {
    setState(() => _isLoading = true);
    final results = await _authService.getAllTourRequests();
    
    // Sort by recent first
    results.sort((a, b) {
      final dateA = DateTime.tryParse(a.createdAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dateB = DateTime.tryParse(b.createdAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });

    if (mounted) {
      setState(() {
        _requests = results;
        _filteredRequests = results;
        _isLoading = false;
      });
      _applyFilter();
    }
  }

  void _applyFilter() {
    setState(() {
      _filteredRequests = _requests
          .where((r) => r.destination.toLowerCase().contains(_searchQuery.toLowerCase()) || 
                       r.userName.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: Container(
              color: AppColors.bgDark,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: DesignUtils.customTextField(
                controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
                hint: "Search by user or destination...",
                icon: Icons.search_rounded,
              ),
            ),
          ),
          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)))
          else if (_filteredRequests.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.mark_email_read_rounded, size: 60, color: Colors.white.withValues(alpha: 0.05)),
                    const SizedBox(height: 16),
                    const Text('No pending requests found.', 
                      style: TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildRequestCard(_filteredRequests[index]),
                  childCount: _filteredRequests.length,
                ),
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
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          onPressed: _fetchRequests, 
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
                  Text('📩  REQUEST QUEUE', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Customer Requests', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestCard(TourRequestModel req) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(req.destination, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
                _statusBadge(req.status),
              ],
            ),
            const Divider(height: 32, color: Colors.white10),
            _infoRow(Icons.person_outline_rounded, "User", req.userName),
            const SizedBox(height: 10),
            _infoRow(Icons.group_outlined, "Members", "${req.members} persons"),
            const SizedBox(height: 10),
            _infoRow(Icons.calendar_month_outlined, "Period", 
              "${DateFormat('dd MMM').format(req.startDate)} - ${DateFormat('dd MMM yyyy').format(req.endDate)}"),
            const SizedBox(height: 24),
            Row(
              children: [
                _featureBadge(Icons.restaurant_rounded, "Food: ${req.foodPreference}"),
                const SizedBox(width: 12),
                _featureBadge(Icons.directions_bus_rounded, req.transportPreference),
              ],
            ),
            if (req.status == 'Pending') ...[
              const SizedBox(height: 28),
              DesignUtils.premiumButton(
                label: "Review & Process",
                onPressed: () => _showProcessRequestDialog(req),
                height: 48,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showProcessRequestDialog(TourRequestModel req) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ProcessRequestSheet(request: req, onComplete: _fetchRequests),
    );
  }

  Widget _statusBadge(String status) {
    Color color;
    switch (status) {
      case 'Pending': color = AppColors.pending; break;
      case 'Accepted': color = AppColors.success; break;
      case 'Rejected': color = AppColors.error; break;
      default: color = Colors.white38;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Text(status.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 10)),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white24),
        const SizedBox(width: 12),
        Text("$label: ", style: const TextStyle(color: Colors.white38, fontSize: 13)),
        Text(value, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _featureBadge(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.white54),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _ProcessRequestSheet extends StatefulWidget {
  final TourRequestModel request;
  final VoidCallback onComplete;
  const _ProcessRequestSheet({required this.request, required this.onComplete});

  @override
  State<_ProcessRequestSheet> createState() => _ProcessRequestSheetState();
}

class _ProcessRequestSheetState extends State<_ProcessRequestSheet> {
  final _auth = AuthService();
  final _suggestionController = TextEditingController();
  final _priceController = TextEditingController();
  List<GuideModel> _availableGuides = [];
  final Set<String> _selectedGuideIds = {};
  final Map<String, String> _guideNamesMap = {};
  bool _isLoading = true;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _fetchAndFilterGuides();
  }

  Future<void> _fetchAndFilterGuides() async {
    // Auto-fill price from existing package if available
    final similarPackages = await _auth.searchPackages(widget.request.destination);
    if (similarPackages.isNotEmpty) {
      final match = similarPackages.firstWhere(
        (p) => p.destination.toLowerCase() == widget.request.destination.toLowerCase(),
        orElse: () => similarPackages.first,
      );
      if (mounted) {
        setState(() => _priceController.text = match.price.toInt().toString());
      }
    }

    final allGuides = await _auth.getAllGuides();
    final List<GuideModel> available = [];
    
    for (var g in allGuides) {
      final isAvail = await _auth.isGuideAvailable(g.id, widget.request.startDate, widget.request.endDate);
      if (isAvail) available.add(g);
    }

    if (mounted) setState(() { _availableGuides = available; _isLoading = false; });
  }

  Future<void> _approve() async {
    if (_selectedGuideIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Select a guide first.")));
      return;
    }
    final double? price = double.tryParse(_priceController.text);
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enter a valid price.")));
      return;
    }

    setState(() => _isProcessing = true);
    final List<String> ids = _selectedGuideIds.toList();
    final List<String> names = ids.map((id) => _guideNamesMap[id] ?? "Unknown").toList();
    final err = await _auth.assignGuideAndAcceptRequest(widget.request, ids, names, price);
    
    if (mounted) {
      if (err == null) {
        widget.onComplete(); Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Trip Approved! 🚀"), backgroundColor: AppColors.success));
      } else {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $err")));
      }
    }
  }

  Future<void> _reject() async {
    if (_suggestionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Provide rejection feedback.")));
      return;
    }
    setState(() => _isProcessing = true);
    final err = await _auth.rejectWithSuggestions(widget.request.id, widget.request.userId, _suggestionController.text);
    if (mounted) {
      if (err == null) {
        widget.onComplete(); Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Rejected with feedback."), backgroundColor: AppColors.primaryOrange));
      } else {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $err")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        decoration: const BoxDecoration(color: AppColors.darkNavy, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 24),
              const Text("Review Request", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
              const Divider(height: 48, color: Colors.white10),
              
              const Text("Assign Guide", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
              const SizedBox(height: 16),
              if (_isLoading) const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
              else if (_availableGuides.isEmpty) const Text("No guides available for these dates.", style: TextStyle(color: AppColors.error))
              else _buildGuideSelection(),
              
              const SizedBox(height: 32),
              const Text("Quoted Price", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
              const SizedBox(height: 12),
              DesignUtils.customTextField(controller: _priceController, hint: "Enter amount", icon: Icons.currency_rupee_rounded, keyboardType: TextInputType.number),
              
              const SizedBox(height: 32),
              const Text("Rejection Feedback", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white70)),
              const SizedBox(height: 12),
              DesignUtils.customTextField(controller: _suggestionController, hint: "Why reject? (optional suggests)", icon: Icons.feedback_outlined),
              
              const SizedBox(height: 48),
              Row(
                children: [
                  Expanded(
                     child: OutlinedButton(
                      onPressed: _isProcessing ? null : _reject,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), side: const BorderSide(color: AppColors.error), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: const Text("REJECT", style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.error)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DesignUtils.premiumButton(label: "APPROVE", isLoading: _isProcessing, onPressed: _approve),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGuideSelection() {
    return Column(
      children: _availableGuides.map((g) {
        final isSelected = _selectedGuideIds.contains(g.id);
        return GestureDetector(
          onTap: () => setState(() {
            if (isSelected) { _selectedGuideIds.remove(g.id); _guideNamesMap.remove(g.id); }
            else { _selectedGuideIds.add(g.id); _guideNamesMap[g.id] = g.name; }
          }),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primaryOrange.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isSelected ? AppColors.primaryOrange : Colors.white10),
            ),
            child: Row(
              children: [
                Icon(isSelected ? Icons.check_circle_rounded : Icons.radio_button_off_rounded, color: isSelected ? AppColors.primaryOrange : Colors.white24),
                const SizedBox(width: 16),
                Expanded(child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white))),
                Text(g.specialty, style: const TextStyle(fontSize: 11, color: Colors.white38)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../models/guide_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminBookingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> booking;
  const AdminBookingDetailScreen({super.key, required this.booking});

  @override
  State<AdminBookingDetailScreen> createState() => _AdminBookingDetailScreenState();
}

class _AdminBookingDetailScreenState extends State<AdminBookingDetailScreen> {
  final _auth = AuthService();
  TourPackageModel? _package;
  Map<String, dynamic>? _userDetails;
  List<GuideModel> _assignedGuides = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    final pkgId = widget.booking['packageId'];
    final userId = widget.booking['userId'];
    
    TourPackageModel? pkg;
    if (pkgId != null) {
      if (pkgId == 'Custom') {
        pkg = TourPackageModel(
          id: 'Custom', destination: widget.booking['destination'] ?? 'Custom Trip', category: 'Customized', 
          guideNames: widget.booking['guideNames'] != null ? List<String>.from(widget.booking['guideNames']) : [], 
          guideIds: widget.booking['guideIds'] != null ? List<String>.from(widget.booking['guideIds']) : [], 
          hotel: 'Selected', transport: widget.booking['transport'] ?? 'Selected', foodOptions: '', 
          price: (widget.booking['price'] ?? 0).toDouble(), 
          imageUrl: '', description: 'Hand-picked itinerary.', itinerary: [], importantPlaces: [], 
          isOffer: false, discountPercentage: 0, days: (widget.booking['durationDays'] ?? 0).toInt(), conditions: []
        );
      } else { pkg = await _auth.getPackageById(pkgId); }
    }

    Map<String, dynamic>? user;
    if (userId != null) { user = await _auth.getUserById(userId); }

    final allGuides = await _auth.getGuides();
    List<String> gIds = widget.booking['guideIds'] != null ? List<String>.from(widget.booking['guideIds']) : [];
    List<String> gNames = widget.booking['guideNames'] != null ? List<String>.from(widget.booking['guideNames']) : [];
    
    if (gIds.isEmpty && pkg != null && pkg.id != 'Custom') gIds = pkg.guideIds;
    if (gNames.isEmpty && pkg != null && pkg.id != 'Custom') gNames = pkg.guideNames;
    
    List<GuideModel> assigned = allGuides.where((g) => gIds.contains(g.id)).toList();
    if (assigned.isEmpty && gNames.isNotEmpty) {
      assigned = allGuides.where((g) => gNames.contains(g.name)).toList();
    }
    if (assigned.isEmpty && gNames.isNotEmpty) {
      assigned = gNames.map<GuideModel>((n) => GuideModel(id: 'dummy', name: n, phone: 'Contact Admin', specialty: 'Assigned Guide', experience: 5)).toList();
    }

    if (mounted) setState(() { _package = pkg; _userDetails = user; _assignedGuides = assigned; _isLoading = false; });
  }

  Future<void> _updateStatus(String newStatus) async {
    setState(() => _isLoading = true);
    final err = await _auth.updateBookingStatus(widget.booking['id'], newStatus);
    if (mounted) {
      if (err == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Status updated!"), backgroundColor: AppColors.success));
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: AppColors.error));
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.booking['status'] ?? 'Pending';
    String startStr = '—', endStr = '—';
    try {
      startStr = DateFormat('dd MMM').format(DateTime.parse(widget.booking['startDate'] ?? ''));
      endStr = DateFormat('dd MMM yyyy').format(DateTime.parse(widget.booking['endDate'] ?? ''));
    } catch (_) {}

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
        : CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                   _buildStatusCard(status),
                  if (status == 'Date Change Requested') _buildRescheduleInfo(),
                  const SizedBox(height: 40),
                  _buildSectionHeader("Guest Profile"),
                  _infoTile(Icons.person_rounded, "Name", _userDetails?['name'] ?? 'Traveler'),
                  _infoTile(Icons.alternate_email_rounded, "UID", widget.booking['userId'] ?? 'Unknown'),
                  _infoTile(Icons.group_rounded, "Group Size", "${widget.booking['members'] ?? 1} Members"),
                  const SizedBox(height: 40),
                  _buildSectionHeader("Itinerary Details"),
                  _infoTile(Icons.location_on_rounded, "Destination", _package?.destination ?? "N/A"),
                  _infoTile(Icons.calendar_today_rounded, "Dates", "$startStr - $endStr"),
                  const SizedBox(height: 40),
                  _buildSectionHeader("Assigned Guides"),
                  _buildGuidesSection(),
                  const SizedBox(height: 60),
                  _buildActionButtons(status),
                  const SizedBox(height: 40),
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
      expandedHeight: 220,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white)),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(_package?.imageUrl != null && _package!.imageUrl.isNotEmpty ? _package!.imageUrl : "https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1?q=80&w=1400", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(left: 24, bottom: 24, child: Text(_package?.destination ?? "Booking Detail", style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900))),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(String status) {
    Color color = AppColors.pending;
    if (status == 'Confirmed') color = AppColors.success;
    if (status == 'Completed') color = const Color(0xFF6366F1);
    if (status == 'Cancelled' || status == 'Rejected') color = AppColors.error;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle), child: Icon(Icons.stars_rounded, color: color, size: 28)),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("LATEST STATUS", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 1.5)),
              Text(status.toUpperCase(), style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Icon(icon, color: Colors.white24, size: 20),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: const TextStyle(color: Colors.white38, fontWeight: FontWeight.w900, fontSize: 9)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidesSection() {
    if (_assignedGuides.isEmpty) {
      return const Text("No guides assigned.", style: TextStyle(color: Colors.white38, fontStyle: FontStyle.italic));
    }
    return Column(
      children: _assignedGuides.map((g) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primaryOrange.withValues(alpha: 0.2),
              child: const Icon(Icons.person, color: AppColors.primaryOrange),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(g.specialty, style: const TextStyle(color: AppColors.primaryOrange, fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                   Text("📱 ${g.phone}  •  🎖 ${g.experience} yrs exp", style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildRescheduleInfo() {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.orange.withValues(alpha: 0.2))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("RESCHEDULE REQUEST", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w900, fontSize: 10)),
          const SizedBox(height: 8),
          Text("Targeting: ${widget.booking['requestedStartDate']} to ${widget.booking['requestedEndDate']}", style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildActionButtons(String status) {
    return Column(
      children: [
        if (status == 'Date Change Requested') DesignUtils.premiumButton(label: "MANAGE RESCHEDULE", onPressed: _showRescheduleSheet),
        const SizedBox(height: 12),
        if (status != 'Confirmed' && status != 'Completed' && status != 'Cancelled') DesignUtils.premiumButton(label: "CONFIRM BOOKING", onPressed: () => _updateStatus("Confirmed")),
        const SizedBox(height: 12),
        if (status == 'Confirmed') DesignUtils.premiumButton(label: "MARK AS COMPLETED", onPressed: () => _updateStatus("Completed")),
        const SizedBox(height: 12),
        if (status != 'Cancelled' && status != 'Completed')
          SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => _updateStatus("Cancelled"), style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.error), foregroundColor: AppColors.error, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 16)), child: const Text("CANCEL BOOKING", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)))),
      ],
    );
  }

  void _showRescheduleSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => _RescheduleSheet(booking: widget.booking, onComplete: () => Navigator.pop(context, true)),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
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

class _RescheduleSheet extends StatefulWidget {
  final Map<String, dynamic> booking;
  final VoidCallback onComplete;
  const _RescheduleSheet({required this.booking, required this.onComplete});
  @override State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  final _auth = AuthService();
  List<GuideModel> _availableGuides = [];
  final Set<String> _selectedIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final start = DateTime.parse(widget.booking['requestedStartDate']);
    final end = DateTime.parse(widget.booking['requestedEndDate']);
    final all = await _auth.getAllGuides();
    final List<GuideModel> avail = [];
    for (var g in all) { if (await _auth.isGuideAvailable(g.id, start, end)) avail.add(g); }
    if (mounted) setState(() { _availableGuides = avail; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: const BoxDecoration(color: AppColors.darkNavy, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Process Reschedule", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 32),
            if (_loading) const CircularProgressIndicator(color: AppColors.primaryOrange)
            else if (_availableGuides.isEmpty) const Text("No guides available.", style: TextStyle(color: AppColors.error))
            else ...[
              const Text("SELECT AVAILABLE GUIDES", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9)),
              const SizedBox(height: 16),
              ..._availableGuides.map((g) => CheckboxListTile(
                    title: Text(g.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    value: _selectedIds.contains(g.id),
                    activeColor: AppColors.primaryOrange,
                    onChanged: (v) => setState(() => v! ? _selectedIds.add(g.id) : _selectedIds.remove(g.id)),
                  )),
              const SizedBox(height: 32),
              DesignUtils.premiumButton(
                label: "APPROVE RESCHEDULE",
                onPressed: _selectedIds.isEmpty ? null : () {
                  final start = DateTime.parse(widget.booking['requestedStartDate']);
                  final end = DateTime.parse(widget.booking['requestedEndDate']);
                  final ids = _selectedIds.toList();
                  final names = ids.map((id) => _availableGuides.firstWhere((g) => g.id == id).name).toList();
                  _auth.approveDateChange(widget.booking['id'], ids, names, start, end).then((_) {
                    widget.onComplete();
                    if (context.mounted) Navigator.pop(context);
                  });
                },
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

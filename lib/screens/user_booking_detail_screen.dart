import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../models/guide_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class UserBookingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> booking;
  const UserBookingDetailScreen({super.key, required this.booking});

  @override
  State<UserBookingDetailScreen> createState() => _UserBookingDetailScreenState();
}

class _UserBookingDetailScreenState extends State<UserBookingDetailScreen> {
  final _auth = AuthService();
  TourPackageModel? _package;
  List<GuideModel> _assignedGuides = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    final pkgId = widget.booking['packageId'];
    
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

    final allGuides = await _auth.getGuides();
    List<String> gIds = widget.booking['guideIds'] != null ? List<String>.from(widget.booking['guideIds']) : [];
    List<String> gNames = widget.booking['guideNames'] != null ? List<String>.from(widget.booking['guideNames']) : [];
    
    // Fallback for older existing standard trips that didn't save their guideIds/names in the booking natively
    if (gIds.isEmpty && pkg != null && pkg.id != 'Custom') gIds = pkg.guideIds;
    if (gNames.isEmpty && pkg != null && pkg.id != 'Custom') gNames = pkg.guideNames;

    List<GuideModel> assigned = allGuides.where((g) => gIds.contains(g.id)).toList();
    
    // Deeper fallback: Match by name if IDs got refreshed/desynced in Firestore
    if (assigned.isEmpty && gNames.isNotEmpty) {
      assigned = allGuides.where((g) => gNames.contains(g.name)).toList();
    }
    // Deepest fallback: Generate generic guide models so they at least show up on the UI
    if (assigned.isEmpty && gNames.isNotEmpty) {
      assigned = gNames.map<GuideModel>((n) => GuideModel(id: 'dummy', name: n, phone: 'Contact Admin', specialty: 'Assigned Guide', experience: 5)).toList();
    }

    if (mounted) setState(() { _package = pkg; _assignedGuides = assigned; _isLoading = false; });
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
                  const SizedBox(height: 40),
                  _buildSectionHeader("Reservation"),
                  _infoTile(Icons.tag_rounded, "Booking ID", widget.booking['id'] ?? "Unknown"),
                  _infoTile(Icons.group_rounded, "Group Size", "${widget.booking['members'] ?? 1} Members"),
                  const SizedBox(height: 40),
                  _buildSectionHeader("Itinerary Details"),
                  _infoTile(Icons.location_on_rounded, "Destination", _package?.destination ?? "N/A"),
                  _infoTile(Icons.calendar_today_rounded, "Dates", "$startStr - $endStr"),
                  const SizedBox(height: 40),
                  if (status == 'Confirmed' || status == 'Completed') ...[
                    _buildSectionHeader("Your Guides"),
                    _buildGuidesSection(),
                    const SizedBox(height: 60),
                  ],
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

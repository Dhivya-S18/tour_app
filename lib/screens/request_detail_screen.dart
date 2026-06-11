import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/tour_request_model.dart';
import '../models/tour_package_model.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'payment_screen.dart';

class RequestDetailScreen extends StatefulWidget {
  final TourRequestModel request;
  const RequestDetailScreen({super.key, required this.request});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  final AuthService _authService = AuthService();
  Map<String, dynamic>? _associatedBooking;
  bool _isLoadingBooking = false;

  @override
  void initState() {
    super.initState();
    if (widget.request.status == 'Accepted') {
      _fetchBookingData();
    }
  }

  Future<void> _fetchBookingData() async {
    setState(() => _isLoadingBooking = true);
    final booking = await _authService.getBookingByRequestId(widget.request.id);
    if (mounted) {
      setState(() {
        _associatedBooking = booking;
        _isLoadingBooking = false;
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
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatusCard(),
                  const SizedBox(height: 40),
                  _buildFeedbackCard(),
                  if (widget.request.status == 'Accepted' && _associatedBooking != null) ...[
                    const SizedBox(height: 24),
                    _buildPriceHighlight(),
                  ],
                  const SizedBox(height: 48),
                  _buildSectionHeader("Reservation Summary"),
                  _infoRow(Icons.place_rounded, "Destination", widget.request.destination),
                  _infoRow(Icons.date_range_rounded, "Duration", "${DateFormat('dd MMM').format(widget.request.startDate)} - ${DateFormat('dd MMM yyyy').format(widget.request.endDate)}"),
                  _infoRow(Icons.people_alt_rounded, "Group Size", "${widget.request.members} Travelers"),
                  _infoRow(Icons.directions_bus_rounded, "Transport", widget.request.transportPreference),
                  _infoRow(Icons.hotel_rounded, "Accommodation", widget.request.hotelPreference),
                  const SizedBox(height: 48),
                  _buildSectionHeader("Request Timeline"),
                  _buildTimeline(),
                  const SizedBox(height: 48),
                  if (widget.request.status == 'Accepted' && !_isLoadingBooking)
                    DesignUtils.premiumButton(
                      label: "CONFIRM & PAY NOW",
                      onPressed: () => _navigateToPayment(),
                    ),
                  if (_isLoadingBooking)
                    const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToPayment() {
    if (_associatedBooking == null) return;

    // Construct a virtual package representing the approved custom request
    final virtualPackage = TourPackageModel(
      id: 'Custom',
      requestId: widget.request.id,
      category: 'Custom',
      destination: widget.request.destination,
      guideNames: List<String>.from(_associatedBooking!['guideNames'] ?? []),
      guideIds: List<String>.from(_associatedBooking!['guideIds'] ?? []),
      hotel: _associatedBooking!['hotel'] ?? widget.request.hotelPreference,
      transport: _associatedBooking!['transport'] ?? widget.request.transportPreference,
      foodOptions: _associatedBooking!['foodOptions'] ?? widget.request.foodPreference,
      price: (_associatedBooking!['price'] ?? 0.0).toDouble(),
      days: widget.request.durationDays,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (c) => PaymentScreen(
          package: virtualPackage,
          members: widget.request.members,
          transport: virtualPackage.transport,
          dateRange: DateTimeRange(start: widget.request.startDate, end: widget.request.endDate),
          existingBookingId: _associatedBooking!['id'],
        ),
      ),
    );
  }

  Widget _buildPriceHighlight() {
    final price = _associatedBooking?['price'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.success.withValues(alpha: 0.1), Colors.transparent]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("APPROVED PRICE", style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
          Text("₹${price.toString()}", style: const TextStyle(color: AppColors.success, fontSize: 24, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 250,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.network("https://images.unsplash.com/photo-1469854523086-cc02fe5d8800?q=80&w=1000", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Positioned(
              left: 24, bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('📑  REQUEST DATA', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  const SizedBox(height: 8),
                  Text(widget.request.destination, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    Color color = AppColors.pending;
    if (widget.request.status == 'Accepted' || widget.request.status == 'Confirmed') color = AppColors.success;
    if (widget.request.status == 'Rejected' || widget.request.status == 'Cancelled') color = AppColors.error;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(Icons.info_outline_rounded, color: color, size: 28),
          ),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("CURRENT TRACKING", style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1)),
              Text(widget.request.status.toUpperCase(), style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          Icon(icon, color: Colors.white24, size: 18),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackCard() {
    if (widget.request.status != 'Rejected' || widget.request.adminFeedback == null || widget.request.adminFeedback!.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 40),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.feedback_rounded, color: AppColors.error, size: 20),
              SizedBox(width: 12),
              Text("ADMIN FEEDBACK", style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.5)),
            ],
          ),
          const SizedBox(height: 12),
          Text(widget.request.adminFeedback!, style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5)),
        ],
      ),
    );
  }

  Widget _buildTimeline() {
    bool isStep2 = widget.request.status != 'Pending';
    bool isStep3 = widget.request.status == 'Accepted' || widget.request.status == 'Confirmed';

    return Column(
      children: [
        _timelineStep("Request Submitted", "We've received your plan", true, true),
        _timelineStep("Admin Review", "Verifying guide availability", isStep2, isStep2),
        _timelineStep("Guide Assignment", "Experts being matched", isStep3, isStep3),
        _timelineStep("Ready for Booking", "Approved for checkout", isStep3, false),
      ],
    );
  }

  Widget _timelineStep(String title, String desc, bool done, bool showLine) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(done ? Icons.check_circle_rounded : Icons.radio_button_off_rounded, color: done ? AppColors.success : Colors.white10, size: 20),
            if (showLine) Container(width: 2, height: 40, color: done ? AppColors.success.withValues(alpha: 0.3) : Colors.white10),
          ],
        ),
        const SizedBox(width: 20),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: done ? Colors.white : Colors.white24, fontWeight: FontWeight.bold, fontSize: 14)),
            Text(desc, style: TextStyle(color: done ? Colors.white38 : Colors.white10, fontSize: 12)),
          ],
        ),
      ],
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

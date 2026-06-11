import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../models/tour_request_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';
import 'payment_screen.dart';
import 'request_detail_screen.dart';
import 'user_booking_detail_screen.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final _authService = AuthService();
  List<BookingWithPackage> _allBookings = [];
  List<BookingWithPackage> _filteredBookings = [];
  List<TourRequestModel> _requests = [];
  List<TourRequestModel> _filteredRequests = [];
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final uid = _authService.currentUserId;
    if (uid != null) {
      final rawBookings = await _authService.getUserBookings(uid);
      final rawRequests = await _authService.getUserRequests(uid);
      
      final List<BookingWithPackage> combined = [];

      for (var b in rawBookings) {
        if (b['status'] == 'Confirmed') {
          final start = DateTime.tryParse(b['startDate'] ?? '');
          // If the trip start date has passed, auto-complete it
          if (start != null && DateTime.now().isAfter(start)) {
            b['status'] = 'Completed';
            _authService.updateBookingStatus(b['id'], 'Completed');
          }
        }

        if (b['packageId'] == 'Custom') {
           combined.add(BookingWithPackage(
            booking: b, 
            package: TourPackageModel(
              id: 'Custom',
              destination: b['destination'] ?? 'Custom Trip',
              hotel: 'Various',
              days: (b['durationDays'] ?? 3).toInt(),
              price: (b['price'] ?? 0).toDouble(),
              category: 'Customized',
              imageUrl: '',
              description: 'Customized journey',
              importantPlaces: [],
              itinerary: [],
              guideIds: b['guideIds'] != null ? List<String>.from(b['guideIds']) : (b['guideId'] != null ? [b['guideId']] : []),
              guideNames: b['guideNames'] != null ? List<String>.from(b['guideNames']) : (b['guideName'] != null ? [b['guideName']] : ["Guide"]),
              transport: b['transport'] ?? 'Selected',
              foodOptions: 'Selected',
            )
          ));
        } else {
          final pkg = await _authService.getPackageById(b['packageId']);
          if (pkg != null) {
            combined.add(BookingWithPackage(booking: b, package: pkg));
          }
        }
      }
      
      if (mounted) {
        setState(() {
          _allBookings = combined;
          _filteredBookings = combined;
          _requests = rawRequests;
          _filteredRequests = rawRequests;
          _isLoading = false;
        });
        _applyFilters();
      }
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredRequests = _requests
          .where((r) => r.destination.toLowerCase().contains(_searchQuery.toLowerCase()) && 
                        r.status != 'Confirmed')
          .toList();
      _filteredBookings = _allBookings
          .where((b) => b.package.destination.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.bgDark,
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverAppBar(
              expandedHeight: 200,
              pinned: true,
              backgroundColor: AppColors.darkNavy,
              elevation: 0,
              automaticallyImplyLeading: true,
              iconTheme: const IconThemeData(color: Colors.white),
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
                          Text('🎒  TRAVEL LOG', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                          SizedBox(height: 8),
                          Text('My Journeys', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverAppBarDelegate(
                TabBar(
                  indicatorColor: AppColors.primaryOrange,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: AppColors.primaryOrange,
                  unselectedLabelColor: Colors.white38,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1),
                  tabs: const [
                    Tab(text: "REQUESTS"),
                    Tab(text: "TRIPS"),
                  ],
                ),
              ),
            ),
          ],
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: DesignUtils.customTextField(
                  controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
                  hint: "Search destinations...",
                  icon: Icons.search_rounded,
                  onChanged: (v) { _searchQuery = v; _applyFilters(); },
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _isLoading ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)) : _buildRequestList(),
                    _isLoading ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)) : _buildTripList(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestList() {
    if (_filteredRequests.isEmpty) return _buildEmptyState("No requests found.");
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: _filteredRequests.length,
      itemBuilder: (context, index) {
        final req = _filteredRequests[index];
        return InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => RequestDetailScreen(request: req))),
          child: _buildRequestCard(req),
        );
      },
    );
  }

  Widget _buildRequestCard(TourRequestModel req) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(req.destination, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white)),
              _statusBadge(req.status),
            ],
          ),
          const Divider(height: 32, color: Colors.white10),
          _infoRow(Icons.calendar_today_rounded, DateFormat('dd MMM yyyy').format(req.startDate)),
          const SizedBox(height: 8),
          _infoRow(Icons.people_outline_rounded, "${req.members} Travelers"),
          const SizedBox(height: 24),
          if (req.status == 'Pending')
            const Text("Under review. We'll assign a guide soon.", style: TextStyle(color: Colors.white24, fontSize: 12, fontStyle: FontStyle.italic)),
          if (req.status == 'Accepted') 
            const Text("Approved! complete payment to confirm.", style: TextStyle(color: AppColors.success, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildTripList() {
    if (_filteredBookings.isEmpty) return _buildEmptyState("No trips found.");
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: _filteredBookings.length,
      itemBuilder: (context, index) => _buildBookingCard(_filteredBookings[index]),
    );
  }

  Widget _buildBookingCard(BookingWithPackage item) {
    final String status = item.booking['status'] ?? 'Pending';
    final bool canPay = status == 'Awaiting Payment' || status == 'Accepted';

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (c) => UserBookingDetailScreen(booking: item.booking)));
        },
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    item.package.imageUrl.isNotEmpty ? item.package.imageUrl : 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1?q=80&w=200',
                    width: 70, height: 70, fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.package.destination, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text("${item.package.days} Days • ${item.booking['transport']}", style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.person_pin, size: 14, color: AppColors.primaryOrange),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.package.guideNames.isNotEmpty ? item.package.guideNames.join(', ') : "Assigning Guide...", 
                              style: const TextStyle(fontSize: 11, color: Colors.white70),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _statusBadge(status),
              ],
            ),
          ),
          if (canPay)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: DesignUtils.premiumButton(
                label: "CONFIRM & PAY",
                height: 44,
                onPressed: () async {
                  final updated = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (c) => PaymentScreen(
                        package: item.package,
                        members: item.booking['members'] ?? 1,
                        transport: item.booking['transport'] ?? 'Standard',
                        dateRange: DateTimeRange(
                          start: DateTime.parse(item.booking['startDate']),
                          end: DateTime.parse(item.booking['endDate']),
                        ),
                        existingBookingId: item.booking['id'],
                      ),
                    ),
                  );
                  if (updated == true) _fetchData();
                },
              ),
            ),
           if (!canPay && (status == 'Confirmed'))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                   Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _handleReschedule(item),
                      icon: const Icon(Icons.calendar_month_outlined, size: 16),
                      label: const Text("RESCHEDULE", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryOrange,
                        side: const BorderSide(color: AppColors.primaryOrange),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _handleCancel(item.booking['id']),
                      icon: const Icon(Icons.cancel_outlined, size: 16),
                      label: const Text("CANCEL TRIP", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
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

  Future<void> _handleReschedule(BookingWithPackage item) async {
    final DateTime currentStart = DateTime.parse(item.booking['startDate']);
    
    final newStart = await showDatePicker(
      context: context,
      initialDate: currentStart.isAfter(DateTime.now()) ? currentStart : DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.primaryOrange,
              onPrimary: Colors.white,
              surface: AppColors.darkNavy,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (newStart != null) {
      final newEnd = newStart.add(Duration(days: item.package.days - 1));
      
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: AlertDialog(
            backgroundColor: AppColors.darkNavy,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Colors.white10)),
            title: const Text("Confirm Reschedule", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            content: Text(
              "Request to change dates to:\n${DateFormat('dd MMM').format(newStart)} - ${DateFormat('dd MMM yyyy').format(newEnd)}?\n\nAn admin will review and assign guides for these dates.",
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Cancel", style: TextStyle(color: Colors.white38))),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text("Request Change", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );

      if (confirm == true) {
        setState(() => _isLoading = true);
        final result = await _authService.requestDateChange(item.booking['id'], newStart, newEnd);
        if (result == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Reschedule request sent successfully!"), backgroundColor: AppColors.success),
            );
          }
          _fetchData();
        } else {
          setState(() => _isLoading = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("Error: $result"), backgroundColor: AppColors.error),
            );
          }
        }
      }
    }
  }

  Future<void> _handleCancel(String bookingId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
          title: const Text("Cancel Trip?", style: TextStyle(color: Colors.white)),
          content: const Text("Are you sure? A 10% cancellation fee may apply.", style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text("Keep", style: TextStyle(color: Colors.white38))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text("Cancel Trip", style: TextStyle(color: AppColors.error))),
          ],
        ),
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      await _authService.cancelBooking(bookingId);
      _fetchData();
    }
  }

  Widget _buildEmptyState(String message) {
    return Center(child: Text(message, style: const TextStyle(color: Colors.white24)));
  }

  Widget _statusBadge(String status) {
    Color color;
    switch (status) {
      case 'Confirmed': color = AppColors.success; break;
      case 'Completed': color = AppColors.primaryOrange; break;
      case 'Accepted':
      case 'Awaiting Payment': color = AppColors.pending; break;
      case 'Cancelled':
      case 'Rejected': color = AppColors.error; break;
      default: color = Colors.white38;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Text(status.toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 9)),
    );
  }

  Widget _infoRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white24),
        const SizedBox(width: 8),
        Text(value, style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar _tabBar;
  _SliverAppBarDelegate(this._tabBar);
  @override double get minExtent => _tabBar.preferredSize.height;
  @override double get maxExtent => _tabBar.preferredSize.height;
  @override Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(color: AppColors.bgDark, child: _tabBar);
  }
  @override bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}

class BookingWithPackage {
  final Map<String, dynamic> booking;
  final TourPackageModel package;
  BookingWithPackage({required this.booking, required this.package});
}

import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class PaymentScreen extends StatefulWidget {
  final TourPackageModel package;
  final int members;
  final String transport;
  final DateTimeRange dateRange;
  final String? existingBookingId;

  const PaymentScreen({
    super.key, 
    required this.package, 
    required this.members, 
    required this.transport,
    required this.dateRange,
    this.existingBookingId,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _authService = AuthService();
  bool _isProcessing = false;
  String _selectedMethod = 'Credit Card';

  Future<void> _processPayment() async {
    setState(() => _isProcessing = true);
    await Future.delayed(const Duration(seconds: 2));

    final String finalId = widget.existingBookingId ?? "BK_${DateTime.now().millisecondsSinceEpoch}";

    final error = await _authService.processPayment(
      bookingId: finalId,
      requestId: widget.package.requestId,
      packageId: widget.package.id,
      guideIds: widget.package.guideIds,
      guideNames: widget.package.guideNames,
      members: widget.members,
      transport: widget.transport,
      startDate: widget.dateRange.start,
      endDate: widget.dateRange.end,
    );

    if (mounted) {
      setState(() => _isProcessing = false);
      if (error == null) {
        _showSuccessDialog();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: AppColors.error));
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: BorderSide(color: Colors.white10)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 60),
              ),
              const SizedBox(height: 24),
              const Text("Payment Confirmed!", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 12),
              const Text(
                "Your journey is officially booked. Safe travels!", 
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 13),
              ),
              const SizedBox(height: 32),
              DesignUtils.premiumButton(
                label: "MY BOOKINGS",
                onPressed: () {
                  Navigator.pop(context); // Dialog
                  Navigator.pop(context); // Screen
                  Navigator.pushReplacementNamed(context, '/bookings');
                },
              ),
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
            child: _isProcessing 
              ? SizedBox(
                  height: MediaQuery.of(context).size.height - 200,
                  child: const Center(child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(color: AppColors.primaryOrange),
                      const SizedBox(height: 24),
                      Text("Securing transaction...", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white38)),
                    ],
                  )),
                )
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _orderSummary(),
                      const SizedBox(height: 48),
                      _buildSectionHeader("Select Payment Method"),
                      const SizedBox(height: 16),
                      _methodTile('Credit / Debit Card', Icons.credit_card_rounded),
                      _methodTile('UPI / Digital Wallet', Icons.account_balance_wallet_rounded),
                      _methodTile('Internet Banking', Icons.account_balance_rounded),
                      const SizedBox(height: 48),
                      DesignUtils.premiumButton(
                        label: "CONFIRM PAYMENT",
                        onPressed: _processPayment,
                      ),
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.only(top: 24),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 14, color: AppColors.success),
                              SizedBox(width: 8),
                              Text("256-bit SSL Encrypted Transaction", style: TextStyle(fontSize: 11, color: Colors.white24, letterSpacing: 1)),
                            ],
                          ),
                        ),
                      ),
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
      expandedHeight: 200,
      pinned: true,
      backgroundColor: AppColors.darkNavy,
      elevation: 0,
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
                  Text('💳  SECURE CHECKOUT', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Finalize Booking', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _orderSummary() {
    double total = widget.package.price * widget.members;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded, color: AppColors.primaryOrange, size: 18),
              const SizedBox(width: 12),
              const Text("BILLING INVOICE", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 10, color: Colors.white70, letterSpacing: 1)),
            ],
          ),
          const Divider(height: 48, color: Colors.white10),
          _summaryRow("Destination", widget.package.destination),
          _summaryRow("Duration", "${widget.package.days} Days"),
          _summaryRow("Travelers", widget.members.toString()),
          _summaryRow("Package Price (pp)", "₹${widget.package.price.toInt()}"),
          const Divider(height: 48, color: Colors.white10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("TOTAL PAYABLE", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
              Text("₹${total.toInt()}", style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: AppColors.primaryOrange)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 13)),
          Text(val, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _methodTile(String title, IconData icon) {
    bool isSelected = _selectedMethod == title;
    return GestureDetector(
      onTap: () => setState(() => _selectedMethod = title),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryOrange.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? AppColors.primaryOrange : Colors.white10, width: 2),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? AppColors.primaryOrange : Colors.white24, size: 20),
            const SizedBox(width: 16),
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.white70)),
            const Spacer(),
            if (isSelected) const Icon(Icons.check_circle_rounded, color: AppColors.primaryOrange, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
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

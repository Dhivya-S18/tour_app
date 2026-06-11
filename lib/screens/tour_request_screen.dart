import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_request_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class TourRequestScreen extends StatefulWidget {
  const TourRequestScreen({super.key});

  @override
  State<TourRequestScreen> createState() => _TourRequestScreenState();
}

class _TourRequestScreenState extends State<TourRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  
  final _destinationController = TextEditingController();
  final _membersController = TextEditingController();
  final _hotelController = TextEditingController();
  
  DateTime? _startDate;
  DateTime? _endDate;
  String _foodPreference = 'None';
  String _transportPreference = 'Non-AC';
  bool _isLoading = false;
  bool _isInit = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isInit) {
      final String? arg = ModalRoute.of(context)?.settings.arguments as String?;
      if (arg != null) _destinationController.text = arg;
      _isInit = false;
    }
  }

  Future<void> _selectDate(BuildContext context, bool isStart) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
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
            dialogBackgroundColor: AppColors.bgDark,
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(_startDate!)) _endDate = null;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startDate == null || _endDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Select both dates"), backgroundColor: AppColors.error));
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("End date invalid"), backgroundColor: AppColors.error));
      return;
    }

    setState(() => _isLoading = true);

    final userId = _authService.currentUserId;
    final userData = await _authService.getUserData(userId ?? '');

    final request = TourRequestModel(
      id: "REQ_${DateTime.now().millisecondsSinceEpoch}",
      userId: userId ?? 'anonymous',
      userName: userData?.name ?? 'Guest User',
      destination: _destinationController.text,
      members: int.parse(_membersController.text),
      startDate: _startDate!,
      endDate: _endDate!,
      foodPreference: _foodPreference,
      transportPreference: _transportPreference,
      hotelPreference: _hotelController.text.isEmpty ? 'Standard' : _hotelController.text,
      createdAt: DateTime.now().toIso8601String(),
    );

    final error = await _authService.submitTourRequest(request);

    if (mounted) {
      setState(() => _isLoading = false);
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
      builder: (c) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32), side: const BorderSide(color: Colors.white10)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded, color: AppColors.success, size: 50),
              ),
              const SizedBox(height: 24),
              const Text("Request Sent!", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 12),
              const Text(
                "Your plan is now with our experts. We'll match you with the best guides and update your timeline shortly.", 
                textAlign: TextAlign.center, 
                style: TextStyle(color: Colors.white38, fontSize: 13),
              ),
              const SizedBox(height: 32),
              DesignUtils.premiumButton(
                label: "TRACK IN DASHBOARD", 
                onPressed: () { 
                  Navigator.pop(c); 
                  Navigator.pop(context); 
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
            child: _isLoading 
              ? const Center(child: Padding(padding: EdgeInsets.all(100), child: CircularProgressIndicator(color: AppColors.primaryOrange)))
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionHeader("TELL US YOUR TRIP PLAN"),
                        _buildLabel("Destination"),
                        DesignUtils.customTextField(controller: _destinationController, hint: "Where do you want to go?", icon: Icons.map_rounded),
                        const SizedBox(height: 20),
                        _buildLabel("How many travelers?"),
                        DesignUtils.customTextField(controller: _membersController, hint: "Number of persons", icon: Icons.people_rounded, keyboardType: TextInputType.number),
                        const SizedBox(height: 32),
                        _buildSectionHeader("SCHEDULE"),
                        Row(
                          children: [
                            Expanded(child: _buildDatePickerTile(_startDate, "Start Date", () => _selectDate(context, true))),
                            const SizedBox(width: 16),
                            Expanded(child: _buildDatePickerTile(_endDate, "End Date", () => _selectDate(context, false))),
                          ],
                        ),
                        const SizedBox(height: 32),
                        _buildSectionHeader("COMFORT & PREFERENCES"),
                        _buildLabel("Hotel Preference"),
                        DesignUtils.customTextField(controller: _hotelController, hint: "e.g. 5 Star, Hill View...", icon: Icons.hotel_rounded),
                        const SizedBox(height: 24),
                        _buildSelectionCard("Meal Preference", _foodPreference, ['None', 'Veg Only', 'Veg & Non-Veg'], (v) => setState(() => _foodPreference = v)),
                        const SizedBox(height: 16),
                        _buildSelectionCard("Transport", _transportPreference, ['AC', 'Non-AC'], (v) => setState(() => _transportPreference = v)),
                        const SizedBox(height: 48),
                        DesignUtils.premiumButton(label: "SUBMIT REQUEST", onPressed: _submitForm),
                        const SizedBox(height: 40),
                      ],
                    ),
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
                  Text('🌟  CUSTOM PLANNER', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Request a Tour', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDatePickerTile(DateTime? date, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9)),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today_rounded, color: Colors.white38, size: 14),
                const SizedBox(width: 8),
                Text(date == null ? "Select" : DateFormat('dd MMM').format(date), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionCard(String title, String current, List<String> options, Function(String) onSelect) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.03), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(), style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 9)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: options.map((o) {
              final isSel = current == o;
              return ChoiceChip(
                label: Text(o, style: TextStyle(color: isSel ? Colors.white : Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
                selected: isSel,
                onSelected: (v) => onSelect(o),
                selectedColor: AppColors.primaryOrange,
                backgroundColor: Colors.white.withValues(alpha: 0.05),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: isSel ? AppColors.primaryOrange : Colors.white10)),
              );
            }).toList(),
          ),
        ],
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

  Widget _buildLabel(String label) {
    return Padding(padding: const EdgeInsets.only(bottom: 12.0), child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70, fontSize: 13)));
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/tour_request_model.dart';
import '../models/tour_package_model.dart';
import '../models/guide_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminPackageScreen extends StatefulWidget {
  final TourRequestModel? request;
  final TourPackageModel? packageToEdit;
  final bool isDuplicating;
  const AdminPackageScreen({super.key, this.request, this.packageToEdit, this.isDuplicating = false});

  @override
  State<AdminPackageScreen> createState() => _AdminPackageScreenState();
}

class _AdminPackageScreenState extends State<AdminPackageScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  
  final _destController = TextEditingController();
  final _hotelController = TextEditingController();
  final _priceController = TextEditingController();
  final _transportController = TextEditingController();
  final _foodController = TextEditingController();
  final _imageController = TextEditingController();
  final _descController = TextEditingController();
  final _itineraryController = TextEditingController();
  final _placesController = TextEditingController();
  final _discountController = TextEditingController(text: "0");
  final _daysController = TextEditingController(text: "3");
  final _conditionsController = TextEditingController();
  
  final Set<String> _selectedGuideIds = {};
  String _selectedCategory = 'College';
  bool _isOffer = false;
  List<GuideModel> _allGuides = [];
  bool _isLoading = true;

  bool get _isUpdating => widget.packageToEdit != null && !widget.isDuplicating;

  @override
  void initState() {
    super.initState();
    if (widget.packageToEdit != null) {
      final pkg = widget.packageToEdit!;
      _destController.text = pkg.destination + (widget.isDuplicating ? " (Copy)" : "");
      _hotelController.text = pkg.hotel;
      _priceController.text = pkg.price.toString();
      _transportController.text = pkg.transport;
      _foodController.text = pkg.foodOptions;
      _imageController.text = pkg.imageUrl;
      _descController.text = pkg.description;
      _itineraryController.text = pkg.itinerary.join(", ");
      _placesController.text = pkg.importantPlaces.join(", ");
      _discountController.text = pkg.discountPercentage.toString();
      _selectedCategory = pkg.category;
      _selectedGuideIds.addAll(pkg.guideIds);
      _isOffer = pkg.isOffer;
      _daysController.text = pkg.days.toString();
      _conditionsController.text = pkg.conditions.join(", ");
    } else if (widget.request != null) {
      _destController.text = widget.request!.destination;
      _transportController.text = widget.request!.transportPreference;
      _foodController.text = widget.request!.foodPreference;
      _hotelController.text = widget.request!.hotelPreference;
    }
    _fetchGuides();
  }

  Future<void> _fetchGuides() async {
    final guides = await _authService.getAllGuides();
    if (mounted) {
      setState(() {
        _allGuides = guides;
        _isLoading = false;
      });
    }
  }

  Future<void> _createPackage() async {
    if (!_formKey.currentState!.validate() || _selectedGuideIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please fill all fields and assign at least one guide.")));
      return;
    }

    setState(() => _isLoading = true);

    final List<String> guideIds = _selectedGuideIds.toList();
    final List<String> guideNames = guideIds.map((id) {
      final g = _allGuides.firstWhere((g) => g.id == id);
      return g.name;
    }).toList();

    final String packageId = _isUpdating 
        ? widget.packageToEdit!.id 
        : "PKG_${DateTime.now().millisecondsSinceEpoch}";

    final package = TourPackageModel(
      id: packageId,
      requestId: widget.request?.id ?? (widget.isDuplicating ? "" : (widget.packageToEdit?.requestId ?? "")),
      userId: widget.request?.userId ?? (widget.isDuplicating ? "ADMIN" : (widget.packageToEdit?.userId ?? "ADMIN")),
      category: _selectedCategory,
      destination: _destController.text,
      guideNames: guideNames,
      guideIds: guideIds,
      hotel: _hotelController.text,
      transport: _transportController.text,
      foodOptions: _foodController.text,
      price: double.parse(_priceController.text),
      imageUrl: _imageController.text.isNotEmpty ? _imageController.text : "https://images.unsplash.com/photo-1469854523086-cc02fe5d8800?q=80&w=400&auto=format&fit=crop",
      description: _descController.text,
      itinerary: _itineraryController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      importantPlaces: _placesController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      isOffer: _isOffer,
      discountPercentage: double.tryParse(_discountController.text) ?? 0.0,
      days: int.tryParse(_daysController.text) ?? 3,
      conditions: _conditionsController.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
    );

    String? error;
    if (_isUpdating) {
      error = await _authService.updatePackage(package);
    } else {
      error = await _authService.createTourPackage(package);
      if (error == null && widget.request != null) {
        await _authService.updateTourRequestStatus(widget.request!.id, "Package Created");
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
      if (error == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_isUpdating ? "Package updated!" : "Package created!"), backgroundColor: AppColors.success));
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: AppColors.error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String title = "New Tour Package";
    if (widget.packageToEdit != null) title = widget.isDuplicating ? "Duplicate Package" : "Update Package";

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(title),
          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader("Essential Info"),
                      _buildLabel("Category"),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedCategory,
                            isExpanded: true,
                            dropdownColor: AppColors.darkNavy,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            items: ['College', 'Family', 'Leisure'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                            onChanged: (v) => setState(() => _selectedCategory = v!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildLabel("Destination"),
                      DesignUtils.customTextField(controller: _destController, hint: "e.g. Munnar, Ooty", icon: Icons.place_rounded),
                      const SizedBox(height: 24),
                      _buildLabel("Assign Guides"),
                      _buildGuideSelection(),
                      const SizedBox(height: 40),
                      _buildSectionHeader("Logistics"),
                      _buildLabel("Hotel"),
                      DesignUtils.customTextField(controller: _hotelController, hint: "Accommodation details", icon: Icons.hotel_rounded),
                      const SizedBox(height: 20),
                      _buildLabel("Transport"),
                      DesignUtils.customTextField(controller: _transportController, hint: "Vehicle type", icon: Icons.directions_bus_rounded),
                      const SizedBox(height: 20),
                      _buildLabel("Food"),
                      DesignUtils.customTextField(controller: _foodController, hint: "Dining preferences", icon: Icons.restaurant_rounded),
                      const SizedBox(height: 40),
                      _buildSectionHeader("Visuals & Content"),
                      _buildLabel("Cover Image URL"),
                      DesignUtils.customTextField(controller: _imageController, hint: "Direct link to JPG/PNG", icon: Icons.image_rounded),
                      const SizedBox(height: 20),
                      _buildLabel("Description"),
                      DesignUtils.customTextField(controller: _descController, hint: "Catchy summary...", icon: Icons.notes_rounded, maxLines: 3),
                      const SizedBox(height: 20),
                      _buildLabel("Itinerary (Comma separated)"),
                      DesignUtils.customTextField(controller: _itineraryController, hint: "Day 1: Arrival, Day 2: Trek...", icon: Icons.list_alt_rounded),
                      const SizedBox(height: 40),
                      _buildSectionHeader("Pricing & Validity"),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel("Base Price (₹)"),
                                DesignUtils.customTextField(controller: _priceController, hint: "5000", icon: Icons.currency_rupee_rounded, keyboardType: TextInputType.number),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel("Duration (Days)"),
                                DesignUtils.customTextField(controller: _daysController, hint: "3", icon: Icons.calendar_today_rounded, keyboardType: TextInputType.number),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
                        child: Row(
                          children: [
                            const Expanded(child: Text("Active Discounted Offer", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold))),
                            Switch(value: _isOffer, activeColor: AppColors.primaryOrange, onChanged: (v) => setState(() => _isOffer = v)),
                          ],
                        ),
                      ),
                      if (_isOffer) ...[
                        const SizedBox(height: 16),
                        _buildLabel("Discount Percentage (%)"),
                        DesignUtils.customTextField(controller: _discountController, hint: "10", icon: Icons.percent_rounded, keyboardType: TextInputType.number),
                      ],
                      const SizedBox(height: 48),
                      DesignUtils.premiumButton(label: _isUpdating ? "SAVE UPDATES" : "PUBLISH PACKAGE", onPressed: _createPackage),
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

  Widget _buildSliverAppBar(String title) {
    return SliverAppBar(
      expandedHeight: 180,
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
            Positioned(
              left: 24,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🛠️  EDITOR', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  const SizedBox(height: 8),
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideSelection() {
    return FutureBuilder<List<GuideModel>>(
      future: widget.request == null 
          ? Future.value(_allGuides) 
          : Future.wait(_allGuides.map((g) async {
              final isAvail = await _authService.isGuideAvailable(g.id, widget.request!.startDate, widget.request!.endDate);
              return isAvail ? g : null;
            })).then((list) => list.whereType<GuideModel>().toList()),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && _allGuides.isEmpty) return const LinearProgressIndicator(color: AppColors.primaryOrange);
        final displayGuides = snapshot.data ?? [];
        if (displayGuides.isEmpty && !_isLoading) return const Text("No available guides for these dates.", style: TextStyle(color: AppColors.error, fontSize: 12));
        
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: displayGuides.map((g) {
            final isSelected = _selectedGuideIds.contains(g.id);
            return FilterChip(
              label: Text(g.name, style: TextStyle(color: isSelected ? Colors.white : Colors.white38, fontSize: 12, fontWeight: FontWeight.bold)),
              selected: isSelected,
              onSelected: (selected) => setState(() => selected ? _selectedGuideIds.add(g.id) : _selectedGuideIds.remove(g.id)),
              selectedColor: AppColors.primaryOrange,
              checkmarkColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.05),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isSelected ? AppColors.primaryOrange : Colors.white10)),
            );
          }).toList(),
        );
      }
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          Text(title.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: AppColors.primaryOrange, letterSpacing: 2)),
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

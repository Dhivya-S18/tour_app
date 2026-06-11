import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../models/guide_model.dart';
import '../models/tour_package_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class AdminGuideManagementScreen extends StatefulWidget {
  const AdminGuideManagementScreen({super.key});

  @override
  State<AdminGuideManagementScreen> createState() => _AdminGuideManagementScreenState();
}

class _AdminGuideManagementScreenState extends State<AdminGuideManagementScreen> {
  final _authService = AuthService();
  List<GuideModel> _guides = [];
  List<GuideModel> _filteredGuides = [];
  bool _isLoading = true;
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _fetchGuides();
  }

  Future<void> _fetchGuides() async {
    setState(() => _isLoading = true);
    final results = await _authService.getAllGuides();
    if (mounted) {
      setState(() {
        _guides = results;
        _filteredGuides = results;
        _isLoading = false;
      });
      _applyFilter();
    }
  }

  void _applyFilter() {
    setState(() {
      _filteredGuides = _guides
          .where((g) =>
              g.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              g.specialty.toLowerCase().contains(_searchQuery.toLowerCase()))
          .toList();
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Active': return AppColors.success;
      case 'Busy': return AppColors.pending;
      case 'On Leave': return Colors.white38;
      default: return Colors.white24;
    }
  }

  void _showGuideDialog({GuideModel? guide}) {
    final nameCtrl = TextEditingController(text: guide?.name ?? '');
    final specialtyCtrl = TextEditingController(text: guide?.specialty ?? '');
    final phoneCtrl = TextEditingController(text: guide?.phone ?? '');
    final expCtrl = TextEditingController(text: guide?.experience.toString() ?? '0');
    String status = guide?.status ?? 'Active';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: AlertDialog(
            backgroundColor: AppColors.darkNavy,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
            title: Row(
              children: [
                Icon(guide == null ? Icons.person_add_rounded : Icons.edit_rounded, color: AppColors.primaryOrange),
                const SizedBox(width: 12),
                Text(guide == null ? 'Add New Guide' : 'Edit Guide', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   DesignUtils.customTextField(controller: nameCtrl, hint: "Full Name", icon: Icons.person_rounded),
                   const SizedBox(height: 16),
                   DesignUtils.customTextField(controller: specialtyCtrl, hint: "Specialty", icon: Icons.star_rounded),
                   const SizedBox(height: 16),
                   DesignUtils.customTextField(controller: phoneCtrl, hint: "Phone Number", icon: Icons.phone_rounded, keyboardType: TextInputType.phone),
                   const SizedBox(height: 16),
                   DesignUtils.customTextField(controller: expCtrl, hint: "Experience (Years)", icon: Icons.workspace_premium_rounded, keyboardType: TextInputType.number),
                   const SizedBox(height: 16),
                   Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: status,
                        isExpanded: true,
                        dropdownColor: AppColors.darkNavy,
                        style: const TextStyle(color: Colors.white),
                        items: ['Active', 'Busy', 'On Leave']
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) => setDialogState(() => status = v!),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white38))),
              DesignUtils.premiumButton(
                label: guide == null ? 'ADD GUIDE' : 'SAVE CHANGES',
                height: 44,
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final newGuide = GuideModel(
                    id: guide?.id ?? 'GUIDE_${DateTime.now().millisecondsSinceEpoch}',
                    name: nameCtrl.text.trim(),
                    specialty: specialtyCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    experience: int.tryParse(expCtrl.text) ?? 0,
                    status: status,
                  );
                  if (guide == null) await _authService.addGuide(newGuide);
                  else await _authService.updateGuide(newGuide);
                  if (context.mounted) Navigator.pop(context);
                  _fetchGuides();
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: DesignUtils.customTextField(
                controller: TextEditingController(text: _searchQuery)..selection = TextSelection.collapsed(offset: _searchQuery.length),
                hint: "Search by name or specialty...",
                icon: Icons.search_rounded,
                onToggleVisibility: () {},
              ),
            ),
          ),
          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: AppColors.primaryOrange)))
          else if (_filteredGuides.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.badge_outlined, size: 64, color: Colors.white.withValues(alpha: 0.05)),
                    const SizedBox(height: 16),
                    const Text('No guides found.', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _guideCard(_filteredGuides[index]),
                  childCount: _filteredGuides.length,
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showGuideDialog(),
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('NEW GUIDE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
          onPressed: _fetchGuides, 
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
                  Text('👨‍✈️  STAFF DIRECTORY', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Guide Management', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _guideCard(GuideModel guide) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: InkWell(
        onTap: () => _showGuideDetailsBottomSheet(guide),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: AppColors.premiumGradient,
                  borderRadius: BorderRadius.circular(18),
                ),
                alignment: Alignment.center,
                child: Text(
                  guide.name.isNotEmpty ? guide.name[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(guide.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white))),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: _statusColor(guide.status).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                          child: Text(guide.status, style: TextStyle(color: _statusColor(guide.status), fontWeight: FontWeight.bold, fontSize: 10)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(guide.specialty, style: const TextStyle(fontSize: 12, color: Colors.white38)),
                    const SizedBox(height: 4),
                    Text("${guide.experience} Years Exp • ${guide.phone}", style: const TextStyle(fontSize: 11, color: Colors.white24)),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(onPressed: () => _showGuideDialog(guide: guide), icon: const Icon(Icons.edit_outlined, color: Colors.white38, size: 20)),
                  IconButton(onPressed: () => _confirmDelete(guide), icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(GuideModel g) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (c) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: AppColors.darkNavy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: Colors.white10)),
          title: const Text('Remove Guide?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          content: Text('Are you sure you want to remove "${g.name}" from the directory?', style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel', style: TextStyle(color: Colors.white38))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: AppColors.error))),
          ],
        ),
      ),
    );
    if (confirm == true) {
      await _authService.deleteGuide(g.id);
      _fetchGuides();
    }
  }

  void _showGuideDetailsBottomSheet(GuideModel guide) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _GuideDetailsSheet(guide: guide),
    );
  }
}

class _GuideDetailsSheet extends StatefulWidget {
  final GuideModel guide;
  const _GuideDetailsSheet({required this.guide});
  @override
  State<_GuideDetailsSheet> createState() => _GuideDetailsSheetState();
}

class _GuideDetailsSheetState extends State<_GuideDetailsSheet> {
  final _authService = AuthService();
  List<TourPackageModel> _packages = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPackages();
  }

  Future<void> _fetchPackages() async {
    final packages = await _authService.getPackagesByGuideId(widget.guide.id);
    if (mounted) setState(() { _packages = packages; _isLoading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(color: AppColors.darkNavy, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          children: [
            Center(child: Container(margin: const EdgeInsets.only(top: 12, bottom: 24), width: 40, height: 4, decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(2)))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Container(width: 72, height: 72, decoration: BoxDecoration(gradient: AppColors.premiumGradient, borderRadius: BorderRadius.circular(24)), alignment: Alignment.center, child: Text(widget.guide.name[0], style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900))),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.guide.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                        Text(widget.guide.status, style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _infoCol(Icons.star_rounded, "Specialty", widget.guide.specialty),
                  _infoCol(Icons.workspace_premium_rounded, "Exp", "${widget.guide.experience} Y"),
                  _infoCol(Icons.phone_rounded, "Contact", widget.guide.phone),
                ],
              ),
            ),
            const Divider(height: 48, color: Colors.white10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Align(alignment: Alignment.centerLeft, child: Text("Active Assignments", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white70))),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryOrange))
                : _packages.isEmpty
                  ? const Center(child: Text("No active assignments.", style: TextStyle(color: Colors.white24)))
                  : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: _packages.length,
                    itemBuilder: (context, index) {
                      final p = _packages[index];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                        child: ListTile(
                          title: Text(p.destination, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          subtitle: Text("${p.days} Days • ${p.category}", style: const TextStyle(color: Colors.white38, fontSize: 11)),
                          trailing: Text("₹${p.price.toInt()}", style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold)),
                        ),
                      );
                    },
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoCol(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primaryOrange, size: 20),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13)),
        Text(label, style: const TextStyle(color: Colors.white24, fontSize: 10)),
      ],
    );
  }
}

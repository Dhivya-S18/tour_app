import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  
  UserModel? _user;
  bool _isLoading = true;
  bool _isEditing = false;
  bool _isSaving = false;

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    final uid = _authService.currentUserId;
    if (uid != null) {
      final userData = await _authService.getUserData(uid);
      if (mounted) {
        setState(() {
          _user = userData;
          _isLoading = false;
          if (_user != null) {
            _nameController = TextEditingController(text: _user!.name);
            _phoneController = TextEditingController(text: _user!.phoneNumber);
            _addressController = TextEditingController(text: _user!.address);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    
    final updatedUser = UserModel(
      uid: _user!.uid,
      name: _nameController.text,
      email: _user!.email,
      role: _user!.role,
      phoneNumber: _phoneController.text,
      address: _addressController.text,
    );

    final error = await _authService.updateUserProfile(updatedUser);
    if (mounted) {
      setState(() => _isSaving = false);
      if (error == null) {
        setState(() { _user = updatedUser; _isEditing = false; });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile updated!"), backgroundColor: AppColors.success));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: AppColors.error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  child: _isEditing ? _buildEditForm() : _buildProfileView(),
                ),
              ),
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
      actions: [
        if (!_isEditing)
          IconButton(onPressed: () => setState(() => _isEditing = true), icon: const Icon(Icons.edit_note_rounded, color: AppColors.primaryOrange)),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset("assets/images/tour_bg.png", fit: BoxFit.cover),
            Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bgDark]))),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 40),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.primaryOrange, width: 2)),
                    child: CircleAvatar(radius: 45, backgroundColor: Colors.white.withValues(alpha: 0.1), child: const Icon(Icons.person_rounded, size: 50, color: Colors.white)),
                  ),
                  const SizedBox(height: 12),
                  Text(_user?.name ?? "Traveler", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                  Text(_user?.role.toUpperCase() ?? "USER", style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileView() {
    return Column(
      children: [
        _infoCard("CONTACT INFORMATION", [
          _infoRow(Icons.alternate_email_rounded, "Email", _user?.email ?? ""),
          _infoRow(Icons.phone_iphone_rounded, "Phone", _user?.phoneNumber ?? "Not linked"),
          _infoRow(Icons.location_city_rounded, "Address", _user?.address ?? "No address added"),
        ]),
        const SizedBox(height: 48),
        DesignUtils.premiumButton(
          label: "LOG OUT",
          onPressed: () async {
            await _authService.signOut();
            if (mounted) Navigator.pushReplacementNamed(context, '/login');
          },
        ),
        const SizedBox(height: 12),
        const Text("Member since April 2026", style: TextStyle(color: Colors.white24, fontSize: 11)),
      ],
    );
  }

  Widget _buildEditForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
           const Text("EDIT PROFILE", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 2)),
          const SizedBox(height: 24),
          DesignUtils.customTextField(controller: _nameController, hint: "Full Name", icon: Icons.person_rounded),
          const SizedBox(height: 16),
          DesignUtils.customTextField(controller: _phoneController, hint: "Phone Number", icon: Icons.phone_rounded, keyboardType: TextInputType.phone),
          const SizedBox(height: 16),
          DesignUtils.customTextField(controller: _addressController, hint: "Residential Address", icon: Icons.map_rounded, maxLines: 3),
          const SizedBox(height: 40),
          Row(
            children: [
              Expanded(child: DesignUtils.premiumButton(label: "SAVE CHANGES", onPressed: _saveProfile)),
              const SizedBox(width: 12),
              Container(
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                child: IconButton(onPressed: () => setState(() => _isEditing = false), icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoCard(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1)),
          const Divider(height: 32, color: Colors.white10),
          ...children,
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          Icon(icon, color: Colors.white24, size: 18),
          const SizedBox(width: 20),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            ],
          ),
        ],
      ),
    );
  }
}

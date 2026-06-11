import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String _selectedRole = 'User';
  bool _isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(duration: const Duration(seconds: 1), vsync: this);
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeIn);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _signup() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (name.isEmpty || email.isEmpty || password.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      String? error = await AuthService().signUpUser(name: name, email: email, password: password, role: _selectedRole);
      if (error == null) {
        await AuthService().signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Account created! Please log in."), backgroundColor: AppColors.success));
        Navigator.pushReplacementNamed(context, '/login');
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/tour_bg.png', fit: BoxFit.cover),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.4), AppColors.bgDark]))),
          ),
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
                        child: const Icon(Icons.person_add_alt_1_rounded, size: 50, color: Colors.white),
                      ),
                      const SizedBox(height: 24),
                      const Text("JOIN THE JOURNEY", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                      const Text("CREATE YOUR ACCOUNT", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.primaryOrange, letterSpacing: 4)),
                      const SizedBox(height: 48),
                      
                      DesignUtils.customTextField(controller: _nameController, hint: "Full Name", icon: Icons.person_rounded),
                      const SizedBox(height: 16),
                      DesignUtils.customTextField(controller: _emailController, hint: "Email Address", icon: Icons.alternate_email_rounded),
                      const SizedBox(height: 16),
                      DesignUtils.customTextField(controller: _passwordController, hint: "Password", icon: Icons.lock_outline_rounded, isPassword: true),
                      const SizedBox(height: 16),
                      
                      _buildRoleSelector(),
                      
                      const SizedBox(height: 32),
                      _isLoading 
                        ? const CircularProgressIndicator(color: AppColors.primaryOrange)
                        : DesignUtils.premiumButton(label: "SIGN UP", onPressed: _signup),
                      
                      const SizedBox(height: 24),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text.rich(TextSpan(
                          text: "Already a member? ",
                          style: TextStyle(color: Colors.white38),
                          children: [TextSpan(text: "Log In", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold))],
                        )),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedRole,
          dropdownColor: AppColors.darkNavy,
          isExpanded: true,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          items: ['User', 'Admin'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
          onChanged: (v) => setState(() => _selectedRole = v!),
        ),
      ),
    );
  }
}

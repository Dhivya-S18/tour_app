import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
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
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      String? error = await AuthService().loginUser(email: email, password: password, selectedRole: _selectedRole);
      if (error == null) {
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, _selectedRole == 'Admin' ? '/admin' : '/home');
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
                        child: const Icon(Icons.travel_explore_rounded, size: 50, color: Colors.white),
                      ),
                      const SizedBox(height: 24),
                      const Text("SKYLINE TOURS", style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                      const Text("PREMIUM ESCAPES", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: AppColors.primaryOrange, letterSpacing: 4)),
                      const SizedBox(height: 48),
                      
                      DesignUtils.customTextField(controller: _emailController, hint: "Email Address", icon: Icons.alternate_email_rounded),
                      const SizedBox(height: 16),
                      DesignUtils.customTextField(controller: _passwordController, hint: "Password", icon: Icons.lock_outline_rounded, isPassword: true),
                      const SizedBox(height: 16),
                      
                      _buildRoleSelector(),
                      
                      const SizedBox(height: 32),
                      _isLoading 
                        ? const CircularProgressIndicator(color: AppColors.primaryOrange)
                        : DesignUtils.premiumButton(label: "LOG IN", onPressed: _login),
                      
                      const SizedBox(height: 24),
                      TextButton(
                        onPressed: () => Navigator.pushNamed(context, '/signup'),
                        child: const Text.rich(TextSpan(
                          text: "New here? ",
                          style: TextStyle(color: Colors.white38),
                          children: [TextSpan(text: "Create Account", style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.bold))],
                        )),
                      ),
                      const SizedBox(height: 12),
                      TextButton(onPressed: () => Navigator.pushReplacementNamed(context, '/guest'), child: const Text("Continue as Guest", style: TextStyle(color: Colors.white24))),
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

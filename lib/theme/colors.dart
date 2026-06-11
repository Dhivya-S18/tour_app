import 'package:flutter/material.dart';

class AppColors {
  // Primary Theme Colors (Orange & Dark Navy)
  static const Color primaryOrange = Color(0xFFFF6B35);
  static const Color darkNavy = Color(0xFF252D4A);   // Lightened: was 0xFF1A1F36
  static const Color deepBlue = Color(0xFF1A2238);
  
  // Neutral / Functional Colors
  static const Color surfaceWhite = Colors.white;
  static const Color bgDark = Color(0xFF18213A);      // Lightened: was 0xFF0F172A
  static const Color glassWhite = Color(0x33FFFFFF); // white with 0.2 alpha
  
  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color pending = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Gradient Definitions
  static const LinearGradient premiumGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryOrange, Color(0xFFE85D2A)],
  );

  static const LinearGradient darkGlassGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.transparent, Color(0xB3000000)],
  );

  // Shadows
  static List<BoxShadow> premiumShadow = [
    BoxShadow(
      color: primaryOrange.withValues(alpha: 0.25),
      blurRadius: 15,
      offset: const Offset(0, 8),
    ),
  ];
  
  static List<BoxShadow> softShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.1),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/public_home_screen.dart';
import 'screens/home_screen.dart';
import 'screens/admin_home_screen.dart';
import 'screens/admin_panel_screen.dart';
import 'screens/admin_bookings_screen.dart';
import 'screens/admin_payments_screen.dart';
import 'screens/smart_suggestion_screen.dart';
import 'screens/tour_request_screen.dart';
import 'screens/package_display_screen.dart';
import 'screens/my_bookings_screen.dart';
import 'screens/admin_guide_management_screen.dart';
import 'screens/admin_user_management_screen.dart';
import 'services/auth_service.dart';
import 'theme/colors.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/admin_package_management_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tour App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryOrange,
          primary: AppColors.primaryOrange,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: AppColors.bgDark,
        useMaterial3: true,
        textTheme: GoogleFonts.poppinsTextTheme(
          ThemeData.dark().textTheme,
        ),
      ),
      home: const AuthWrapper(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/home': (context) => const HomeScreen(),
        '/admin': (context) => const AdminPanelScreen(),
        '/admin_legacy': (context) => const AdminHomeScreen(),
        '/request_tour': (context) => const TourRequestScreen(),
        '/suggestions': (context) => const SmartSuggestionScreen(),
        '/bookings': (context) => const MyBookingsScreen(),
        '/offers': (context) => const PackageDisplayScreen(),
        '/notifications': (context) => const NotificationsScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        '/guides': (context) => const AdminGuideManagementScreen(),
        '/users': (context) => const AdminUserManagementScreen(),
        '/admin_packages': (context) => const AdminPackageManagementScreen(),
        '/admin_bookings': (context) => const AdminBookingsScreen(),
        '/admin_payments': (context) => const AdminPaymentsScreen(),
        '/guest': (context) => const PublicHomeScreen(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }

        // No user logged in → show public landing page
        if (!snapshot.hasData) {
          return const PublicHomeScreen();
        }

        final user = snapshot.data!;

        // On Windows, getUserRole returns null (bypasses offline gRPC).
        // Navigation is handled directly by LoginScreen/SignupScreen.
        return FutureBuilder<String?>(
          future: AuthService().getUserRole(user.uid),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                  body: Center(child: CircularProgressIndicator()));
            }

            final role = roleSnapshot.data;
            if (role == 'Admin') return const AdminPanelScreen();
            if (role == 'User') return const HomeScreen();

            // role is null (Windows gRPC bypass or role not found)
            // → show public landing page so user can log in or browse
            return const PublicHomeScreen();
          },
        );
      },
    );
  }
}

// ── Placeholder Screen for future modules ──
class PlaceholderScreen extends StatelessWidget {
  final String title;
  const PlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: const Color(0xFF023E8A),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.construction_rounded,
                size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 20),
            Text(
              "$title is coming soon!",
              style: const TextStyle(
                  fontSize: 18, color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

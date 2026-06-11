import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/notification_model.dart';
import '../theme/colors.dart';
import '../theme/design_utils.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final userId = authService.currentUserId;

    return Scaffold(
      backgroundColor: AppColors.bgDark,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(),
          SliverToBoxAdapter(
            child: userId == null
                ? const Center(child: Padding(padding: EdgeInsets.all(100), child: Text("LOGIN REQUIRED", style: TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, letterSpacing: 2))))
                : StreamBuilder<List<NotificationModel>>(
                    stream: authService.getNotificationsStream(userId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                        return const Center(child: Padding(padding: EdgeInsets.all(100), child: CircularProgressIndicator(color: AppColors.primaryOrange)));
                      }
                      
                      final notifications = snapshot.data ?? [];
                      if (notifications.isEmpty) return _buildEmptyState();

                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        itemCount: notifications.length,
                        itemBuilder: (context, index) => _buildNotificationCard(notifications[index]),
                      );
                    },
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
              left: 24, bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('🔔  ALERTS & UPDATES', style: TextStyle(color: AppColors.primaryOrange, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 10)),
                  SizedBox(height: 8),
                  Text('Notifications', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 100),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), shape: BoxShape.circle, border: Border.all(color: Colors.white10)),
              child: const Icon(Icons.notifications_off_rounded, size: 50, color: Colors.white24),
            ),
            const SizedBox(height: 24),
            const Text("QUIET FOR NOW", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: 2)),
            const Text("We'll poke you when something happens.", style: TextStyle(color: Colors.white24, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notify) {
    IconData icon;
    Color color;
    
    switch (notify.type) {
      case 'booking': icon = Icons.airplane_ticket_rounded; color = AppColors.success; break;
      case 'payment': icon = Icons.account_balance_wallet_rounded; color = AppColors.primaryOrange; break;
      case 'admin': icon = Icons.admin_panel_settings_rounded; color = Colors.blueAccent; break;
      default: icon = Icons.info_outline_rounded; color = Colors.white38;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(notify.message, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, height: 1.4)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 10, color: Colors.white24),
                    const SizedBox(width: 6),
                    Text(DateFormat('dd MMM, hh:mm a').format(notify.timestamp), style: const TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  ],
                ),
              ],
            ),
          ),
          if (!notify.isRead)
            Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primaryOrange, shape: BoxShape.circle)),
        ],
      ),
    );
  }
}

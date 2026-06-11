import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../models/tour_request_model.dart';
import 'admin_package_screen.dart';
import 'admin_package_management_screen.dart';
import 'admin_guide_management_screen.dart';
import '../models/notification_model.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final _authService = AuthService();
  List<TourRequestModel> _requests = [];
  List<TourRequestModel> _filteredRequests = [];
  bool _isLoading = true;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchRequests();
  }

  Future<void> _fetchRequests() async {
    setState(() => _isLoading = true);
    final results = await _authService.getAllTourRequests();
    if (mounted) {
      setState(() {
        _requests = results;
        _filteredRequests = results;
        _isLoading = false;
      });
    }
  }

  void _filterRequests(String query) {
    setState(() {
      _filteredRequests = _requests
          .where((r) => r.destination.toLowerCase().contains(query.toLowerCase()) || 
                       r.userName.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pending': return Colors.orange;
      case 'Package Created': return Colors.blue;
      case 'Accepted': return Colors.green;
      case 'Completed': return Colors.grey;
      default: return Colors.black;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text("Admin Dashboard", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF1A2340),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // Notification Bell with Badge
          StreamBuilder<List<NotificationModel>>(
            stream: _authService.getNotificationsStream(_authService.currentUserId ?? ""),
            builder: (context, snapshot) {
              int count = snapshot.hasData ? snapshot.data!.length : 0;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    onPressed: () => Navigator.pushNamed(context, '/notifications'),
                    icon: const Icon(Icons.notifications_rounded, color: Colors.white),
                    tooltip: 'Notifications',
                  ),
                  if (count > 0)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(6)),
                        constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                        child: Text(
                          count > 9 ? '9+' : '$count',
                          style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/dashboard'),
            icon: const Icon(Icons.analytics_rounded, color: Colors.white),
            tooltip: 'System Dashboard',
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/users'),
            icon: const Icon(Icons.manage_accounts_rounded, color: Colors.white),
            tooltip: 'User Management',
          ),
          IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminGuideManagementScreen())),
            icon: const Icon(Icons.people_alt_rounded, color: Colors.white),
            tooltip: 'Manage Guides',
          ),
          IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const AdminPackageManagementScreen())),
            icon: const Icon(Icons.inventory_2_rounded, color: Colors.white),
            tooltip: 'Global Packages',
          ),
          IconButton(
            onPressed: _fetchRequests,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
          ),
          // ... rest of actions
          IconButton(
            onPressed: () async {
              setState(() => _isLoading = true);
              try {
                final success = await _authService.seedInitialPackages();
                if (success) {
                  await _fetchRequests();
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("60 High-Quality Packages Seeded Successfully!"),
                      backgroundColor: Colors.green,
                    )
                  );
                } else {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Seeding failed. Please check console."),
                      backgroundColor: Colors.red,
                    )
                  );
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red)
                );
              } finally {
                if (mounted) setState(() => _isLoading = false);
              }
            },
            icon: const Icon(Icons.auto_fix_high_rounded, color: Colors.amber),
            tooltip: 'Seed 60 High-Quality Packages',
          ),
          IconButton(
            onPressed: () async {
              await _authService.signOut();
              if (context.mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF1A2340)))
        : Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: const Color(0xFF1A2340),
                child: TextField(
                  controller: _searchController,
                  onChanged: _filterRequests,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search by destination or user name...',
                    hintStyle: const TextStyle(color: Colors.white60),
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.white60),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.1),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _fetchRequests,
                  child: _filteredRequests.isEmpty 
                    ? const Center(child: Text("No matching requests found."))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredRequests.length,
                        itemBuilder: (context, index) {
                          final req = _filteredRequests[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            elevation: 4,
                            shadowColor: Colors.black.withValues(alpha: 0.1),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          req.destination,
                                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF1A2340)),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _getStatusColor(req.status).withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          req.status,
                                          style: TextStyle(color: _getStatusColor(req.status), fontWeight: FontWeight.bold, fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _infoRow(Icons.person_outline_rounded, "User: ${req.userName}"),
                                  const SizedBox(height: 4),
                                  _infoRow(Icons.group_outlined, "Members: ${req.members}"),
                                  const SizedBox(height: 4),
                                  _infoRow(Icons.date_range_rounded, 
                                    "Dates: ${DateFormat('dd MMM').format(req.startDate)} - ${DateFormat('dd MMM yyyy').format(req.endDate)}"),
                                  
                                  const Divider(height: 32),
                                  
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.restaurant_rounded, size: 16, color: req.foodPreference == "None" ? Colors.grey : Colors.green),
                                          const SizedBox(width: 4),
                                          Text("Food: ${req.foodPreference}", style: const TextStyle(fontSize: 12)),
                                          const SizedBox(width: 16),
                                          const Icon(Icons.directions_bus_rounded, size: 16, color: Colors.blue),
                                          const SizedBox(width: 4),
                                          Text(req.transportPreference, style: const TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                      if (req.status == 'Pending')
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF1A2340),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          ),
                                          onPressed: () async {
                                            final success = await Navigator.push(
                                              context,
                                              MaterialPageRoute(builder: (c) => AdminPackageScreen(request: req)),
                                            );
                                            if (success == true) _fetchRequests();
                                          },
                                          child: const Text("Create Package"),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                ),
              ),
            ],
          ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: Colors.grey.shade800, fontSize: 13)),
      ],
    );
  }
}

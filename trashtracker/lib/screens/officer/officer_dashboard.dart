import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'officer_complaints_page.dart';
import 'truck_monitor_page.dart';
import 'bin_monitor_page.dart';
import '../../services/auth_service.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class OfficerDashboard extends StatefulWidget {
  const OfficerDashboard({super.key});

  @override
  State<OfficerDashboard> createState() => _OfficerDashboardState();
}

class _OfficerDashboardState extends State<OfficerDashboard> {
  int selectedIndex = 0;
  int _unreadAlerts = 0;

  @override
  void initState() {
    super.initState();
    _listenUnreadAlerts();
  }

  void _listenUnreadAlerts() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // If the collection doesn't exist yet, Firestore just returns 0 docs
    // — it will NOT throw an error, so this is safe even before first alert
    FirebaseFirestore.instance
        .collection("officer_notifications")
        .where("officerId", isEqualTo: uid)
        .where("read", isEqualTo: false)
        .snapshots()
        .listen((snap) {
          if (mounted) setState(() => _unreadAlerts = snap.docs.length);
        });
  }

  // ── 4 tabs — Map Overview removed
  final List<Map<String, dynamic>> navItems = const [
    {"icon": Icons.report_rounded, "label": "View Complaints"},
    {"icon": Icons.local_shipping_rounded, "label": "Truck Tracking"},
    {"icon": Icons.delete_rounded, "label": "Bin Monitoring"},
    {"icon": Icons.notifications_rounded, "label": "Alerts"},
  ];

  List<Widget> get pages => const [
    OfficerComplaintsPage(),
    TruckMonitorPage(),
    BinMonitoringPage(),
    _OfficerAlertsPage(),
  ];

  void _logout() async {
    await AuthService().logout();
    Navigator.pushNamedAndRemoveUntil(context, "/login", (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          /// TOP BAR
          Container(
            height: 60,
            width: double.infinity,
            decoration: const BoxDecoration(
              color: _surface,
              border: Border(bottom: BorderSide(color: _border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            alignment: Alignment.centerLeft,
            child: const Text(
              "Officer Dashboard",
              style: TextStyle(
                color: _textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
          ),

          /// BODY
          Expanded(
            child: Row(
              children: [
                /// SIDEBAR
                Container(
                  width: 230,
                  color: _surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 30),

                      ...List.generate(navItems.length, (index) {
                        return _sidebarItem(
                          navItems[index]["icon"] as IconData,
                          navItems[index]["label"] as String,
                          index,
                        );
                      }),

                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Divider(color: _border),
                      ),
                      const SizedBox(height: 8),

                      /// LOGOUT
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: ListTile(
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: Color(0xFFFF6B6B),
                            size: 20,
                          ),
                          title: const Text(
                            "Logout",
                            style: TextStyle(
                              color: Color(0xFFFF6B6B),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: _logout,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),

                /// SIDEBAR BORDER
                Container(width: 1, color: _border),

                /// MAIN CONTENT
                Expanded(
                  child: Container(
                    color: _bg,
                    child: pages[selectedIndex],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(IconData icon, String title, int index) {
    final isSelected = selectedIndex == index;
    // Alerts is now index 3 (was 4)
    final bool showBadge = index == 3 && _unreadAlerts > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? _accent.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 3,
                height: 22,
                decoration: BoxDecoration(
                  color: isSelected ? _accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    color: isSelected ? _accent : _textSecondary,
                    size: 20,
                  ),
                  if (showBadge)
                    Positioned(
                      top: -5,
                      right: -7,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF6B6B),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _unreadAlerts > 9 ? "9+" : "$_unreadAlerts",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          title: Text(
            title,
            style: TextStyle(
              color: isSelected ? _accent : _textSecondary,
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
          onTap: () => setState(() => selectedIndex = index),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────
//  OFFICER ALERTS PAGE
// ─────────────────────────────────────────────────────────────────
class _OfficerAlertsPage extends StatelessWidget {
  const _OfficerAlertsPage();

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("officer_notifications")
          .where("officerId", isEqualTo: uid)
          .orderBy("timestamp", descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        // ── Still waiting for first response
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        // ── Firestore error (e.g. missing index)
        if (snapshot.hasError) {
          return _errorState(
            "Could not load alerts",
            snapshot.error.toString(),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        // ── Empty — collection may not exist yet, that's fine
        if (docs.isEmpty) {
          return _emptyState(
            Icons.notifications_none,
            "No alerts yet",
            "Alerts will appear here when a bin is full\nor a driver accepts a pickup.",
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final isUnread = !(data["read"] ?? false);
            final hasDriver = (data["driverName"] ?? "").toString().isNotEmpty;

            return Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isUnread ? _accent.withOpacity(0.3) : _border,
                  width: isUnread ? 1.5 : 1,
                ),
                boxShadow: [
                  if (isUnread)
                    BoxShadow(
                      color: _accent.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                ],
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => FirebaseFirestore.instance
                    .collection("officer_notifications")
                    .doc(docs[i].id)
                    .update({"read": true}),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isUnread ? _accent.withOpacity(0.1) : _bg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              hasDriver ? Icons.local_shipping_rounded : Icons.warning_amber_rounded,
                              color: isUnread ? _accent : _textSecondary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  data["title"] ?? "",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: isUnread ? _textPrimary : _textSecondary,
                                  ),
                                ),
                                if (data["timestamp"] != null)
                                  Text(
                                    _formatTime((data["timestamp"] as dynamic).toDate()),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _textSecondary.withOpacity(0.7),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (isUnread)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: _accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        data["body"] ?? "",
                        style: TextStyle(
                          fontSize: 14,
                          color: _textPrimary.withOpacity(0.9),
                          height: 1.5,
                        ),
                      ),
                      if (hasDriver) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _accent.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _accent.withOpacity(0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_rounded, color: _accent, size: 16),
                              const SizedBox(width: 8),
                              Text(
                                "Accepted by: ${data["driverName"]}",
                                style: const TextStyle(
                                  color: _accent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if ((data["ward"] ?? "").toString().isNotEmpty)
                            _chip(Icons.location_city_rounded, "Ward: ${data["ward"]}"),
                          if ((data["zone"] ?? "").toString().isNotEmpty)
                            _chip(Icons.grid_view_rounded, "Zone: ${data["zone"]}"),
                          if ((data["binId"] ?? "").toString().isNotEmpty)
                            _chip(Icons.delete_outline_rounded, "Bin: ${data["binId"]}"),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _textSecondary),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: _textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${diff.inDays}d ago";
  }
}

// ─────────────────────────────────────────────────────────────────
//  SHARED EMPTY / ERROR STATE WIDGETS
// ─────────────────────────────────────────────────────────────────
Widget _emptyState(IconData icon, String title, String subtitle) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _surface,
              shape: BoxShape.circle,
              border: Border.all(color: _border),
            ),
            child: Icon(icon, size: 48, color: _border),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: _textSecondary),
          ),
        ],
      ),
    ),
  );
}

Widget _errorState(String title, String detail) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 48, color: Color(0xFFFF6B6B)),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: _textSecondary),
          ),
        ],
      ),
    ),
  );
}

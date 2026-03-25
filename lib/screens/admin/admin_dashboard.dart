import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'pending_approvals_tab.dart';
import 'add_bin_tab.dart';
import 'users_tab.dart';
import 'create_trucks_tab.dart';
import 'admin_stats_tab.dart';
import 'admin_rankings_tab.dart';
import 'admin_truck_monitoring.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int selectedIndex = 0;

  final screens = const [
    PendingApprovalsTab(),
    AddBinTab(),
    UsersTab(),
    CreateTrucksTab(),
    AdminStatsTab(),
    AdminRankingsTab(),
    AdminTruckMonitoring(),
  ];

  final List<Map<String, dynamic>> navItems = const [
    {"icon": Icons.pending_actions_rounded, "label": "Approvals"},
    {"icon": Icons.delete_sweep_rounded, "label": "Bins"},
    {"icon": Icons.people_outline, "label": "User Directory"},
    {"icon": Icons.local_shipping_outlined, "label": "Fleet Setup"},
    {"icon": Icons.analytics_outlined, "label": "Performance"},
    {"icon": Icons.military_tech_outlined, "label": "Leaderboard"},
    {"icon": Icons.radar_rounded, "label": "Live Track"},
  ];

  void logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacementNamed(context, "/login");
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Row(
        children: [
          // ── SIDEBAR ────────────────────────────────────────────────────────
          _buildSidebar(),

          // ── MAIN CONTENT ───────────────────────────────────────────────────
          Expanded(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.only(topLeft: Radius.circular(32)),
                    ),
                    child: screens[selectedIndex],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      color: _bg,
      child: Row(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Control Center",
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                navItems[selectedIndex]["label"],
                style: const TextStyle(color: _textSecondary, fontSize: 12),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: const Icon(Icons.search_rounded, color: _textSecondary, size: 20),
          ),
          const SizedBox(width: 16),
          _adminProfileAvatar(),
        ],
      ),
    );
  }

  Widget _adminProfileAvatar() {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_accent, Color(0xFF238636)]),
        shape: BoxShape.circle,
      ),
      child: const CircleAvatar(
        radius: 18,
        backgroundColor: _bg,
        child: Text("AD", style: TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: _surface,
        border: Border(right: BorderSide(color: _border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 48),
          _buildLogo(),
          const SizedBox(height: 48),
          Expanded(
            child: ListView.builder(
              itemCount: navItems.length,
              itemBuilder: (context, index) {
                // Section Divider logic
                if (index == 4) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(28, 20, 28, 12),
                        child: Divider(color: _border, thickness: 1),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 28, bottom: 8),
                        child: Text(
                          "INSIGHTS",
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      _sidebarItem(index),
                    ],
                  );
                }
                return _sidebarItem(index);
              },
            ),
          ),
          _logoutButton(),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent.withOpacity(0.3)),
            ),
            child: const Icon(Icons.account_balance_rounded, color: _accent, size: 24),
          ),
          const SizedBox(width: 16),
          const Text(
            "TRASH\nTRACKER",
            style: TextStyle(
              color: _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              height: 1.1,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(int index) {
    final isSelected = selectedIndex == index;
    final item = navItems[index];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: () => setState(() => selectedIndex = index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _accent.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? _accent.withOpacity(0.3) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                item["icon"],
                color: isSelected ? _accent : _textSecondary,
                size: 20,
              ),
              const SizedBox(width: 16),
              Text(
                item["label"],
                style: TextStyle(
                  color: isSelected ? _textPrimary : _textSecondary,
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logoutButton() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: InkWell(
        onTap: logout,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, color: Color(0xFFFF6B6B), size: 18),
              SizedBox(width: 12),
              Text(
                "System Exit",
                style: TextStyle(
                  color: Color(0xFFFF6B6B),
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

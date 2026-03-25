import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import 'file_complaint_screen.dart';
import 'complaint_status_screen.dart';
import 'image_classification_screen.dart';
import '../map_overview_page.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _accentDim = Color(0xFF238636);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;

  late List<Widget> pages;

  final List<Map<String, dynamic>> navItems = const [
    {"icon": Icons.image_search_rounded, "label": "EcoScan AI"},
    {"icon": Icons.report_problem_rounded, "label": "File Complaint"},
    {"icon": Icons.history_rounded, "label": "Current Status"},
    {"icon": Icons.map_rounded, "label": "Bin Map"},
  ];

  @override
  void initState() {
    super.initState();
    pages = [
      const ImageClassificationScreen(),
      FileComplaintScreen(),
      const ComplaintStatusScreen(),
    ];
  }

  void logout() async {
    await AuthService().logout();
    Navigator.pushNamedAndRemoveUntil(context, "/login", (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Row(
        children: [
          /// SIDEBAR
          Container(
            width: 260,
            decoration: BoxDecoration(
              color: _surface,
              border: const Border(right: BorderSide(color: _border, width: 1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                /// LOGO / HEADER
                Container(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _accentDim, width: 1),
                        ),
                        child: const Icon(
                          Icons.recycling_rounded,
                          color: _accent,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        "TrashTracker",
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                /// NAV ITEMS
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: navItems.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (context, index) {
                      return _sidebarItem(
                        navItems[index]["icon"] as IconData,
                        navItems[index]["label"] as String,
                        index,
                        isMapItem: index == 3,
                      );
                    },
                  ),
                ),

                /// BOTTOM ACTIONS
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Divider(color: _border),
                      _sidebarItem(Icons.logout, "Logout", -1, isLogout: true),
                    ],
                  ),
                ),
              ],
            ),
          ),

          /// MAIN CONTENT AREA
          Expanded(
            child: Column(
              children: [
                /// TOP BAR (Simplified)
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: const BoxDecoration(
                    color: _bg,
                    border: Border(bottom: BorderSide(color: _border, width: 1)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          selectedIndex < navItems.length
                              ? navItems[selectedIndex]["label"]
                              : "Dashboard",
                          style: const TextStyle(
                            color: _textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.notifications_none_rounded,
                              color: _textSecondary,
                              size: 22,
                            ),
                            onPressed: () {
                              Navigator.pushNamed(context, "/notifications");
                            },
                          ),
                          const SizedBox(width: 8),
                          const CircleAvatar(
                            radius: 14,
                            backgroundColor: _card,
                            child: Icon(
                              Icons.person_outline_rounded,
                              color: _textSecondary,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                /// PAGES
                Expanded(
                  child: Container(
                    color: _bg,
                    child: selectedIndex < pages.length
                        ? pages[selectedIndex]
                        : const SizedBox(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(
    IconData icon,
    String title,
    int index, {
    bool isMapItem = false,
    bool isLogout = false,
  }) {
    final isSelected = selectedIndex == index;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (isLogout) {
            logout();
          } else if (isMapItem) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MapOverviewPage()),
            );
          } else {
            setState(() => selectedIndex = index);
          }
        },
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _accent.withOpacity(0.1) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? _accent : _textSecondary,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isSelected ? _textPrimary : _textSecondary,
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (isSelected)
                Container(
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

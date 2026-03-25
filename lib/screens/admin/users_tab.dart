import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

const _officerColor = Color(0xFF58A6FF);
const _residentColor = Color(0xFF39D353);
const _driverColor = Color(0xFFD29922);

// ─── ROLE CONFIG ─────────────────────────────────────────────────────────────
class _RoleConfig {
  final String role;
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _RoleConfig({
    required this.role,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

const _roles = [
  _RoleConfig(
    role: "Officer",
    label: "Officers",
    subtitle: "Command & Control",
    icon: Icons.shield_rounded,
    color: _officerColor,
  ),
  _RoleConfig(
    role: "Resident",
    label: "Residents",
    subtitle: "City Pulse",
    icon: Icons.people_rounded,
    color: _residentColor,
  ),
  _RoleConfig(
    role: "Truck Driver",
    label: "Fleet Crew",
    subtitle: "Logistics Expert",
    icon: Icons.local_shipping_rounded,
    color: _driverColor,
  ),
];

// ─── MAIN WIDGET ─────────────────────────────────────────────────────────────
class UsersTab extends StatefulWidget {
  const UsersTab({super.key});

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> with SingleTickerProviderStateMixin {
  _RoleConfig? _selected;
  String _search = "";
  String _areaFilter = "";
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  void _selectRole(_RoleConfig role) {
    setState(() {
      _selected = role;
      _search = "";
      _areaFilter = "";
    });
    _animCtrl.forward(from: 0);
  }

  void _back() {
    setState(() => _selected = null);
    _animCtrl.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: _selected == null ? _buildRoleSelector() : _buildUserList(),
      ),
    );
  }

  Widget _buildRoleSelector() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection("users").snapshots(),
      builder: (context, snap) {
        final counts = <String, int>{};
        if (snap.hasData) {
          for (final doc in snap.data!.docs) {
            final role = (doc.data() as Map<String, dynamic>)["role"] as String? ?? "";
            counts[role] = (counts[role] ?? 0) + 1;
          }
        }

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Registry Explorer",
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _textPrimary, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      "Manage and monitor multi-role personnel across the ecosystem",
                      style: TextStyle(fontSize: 14, color: _textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 400,
                mainAxisSpacing: 20,
                crossAxisSpacing: 20,
                childAspectRatio: 1.4,
              ),
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _RoleCard(
                  config: _roles[i],
                  count: counts[_roles[i].role] ?? 0,
                  onTap: () => _selectRole(_roles[i]),
                ),
                childCount: _roles.length,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildUserList() {
    final cfg = _selected!;
    return Column(
      children: [
        _buildListHeader(cfg),
        const SizedBox(height: 24),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection("users").where("role", isEqualTo: cfg.role).snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _accent));

              final users = snap.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = (data["name"] ?? "").toString().toLowerCase();
                final email = (data["email"] ?? "").toString().toLowerCase();
                final area = (data["area"] ?? "").toString().toLowerCase();
                final matchSearch = name.contains(_search) || email.contains(_search);
                final matchArea = cfg.role != "Officer" || _areaFilter.isEmpty || area.contains(_areaFilter);
                return matchSearch && matchArea;
              }).toList();

              if (users.isEmpty) return _buildEmpty(cfg);

              return GridView.builder(
                padding: const EdgeInsets.only(bottom: 40),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 380,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: 2.2,
                ),
                itemCount: users.length,
                itemBuilder: (ctx, i) => _UserCard(
                  data: users[i].data() as Map<String, dynamic>,
                  config: cfg,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildListHeader(_RoleConfig cfg) {
    return Row(
      children: [
        IconButton(
          onPressed: _back,
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _textSecondary, size: 20),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: cfg.color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(cfg.icon, color: cfg.color, size: 20),
        ),
        const SizedBox(width: 16),
        Text(cfg.label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _textPrimary)),
        const Spacer(),
        _SearchInput(hint: "Search personnel...", onChanged: (v) => setState(() => _search = v.toLowerCase())),
        if (cfg.role == "Officer") ...[
          const SizedBox(width: 12),
          _SearchInput(hint: "Filter area...", onChanged: (v) => setState(() => _areaFilter = v.toLowerCase())),
        ],
      ],
    );
  }

  Widget _buildEmpty(_RoleConfig cfg) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_search_rounded, color: _textSecondary.withOpacity(0.2), size: 64),
          const SizedBox(height: 16),
          const Text("No matches found", style: TextStyle(color: _textSecondary)),
        ],
      ),
    );
  }
}

// ─── ROLE CARD ─────────────────────────────────────────────────────────────
class _RoleCard extends StatefulWidget {
  final _RoleConfig config;
  final int count;
  final VoidCallback onTap;
  const _RoleCard({required this.config, required this.count, required this.onTap});

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _hover ? cfg.color.withOpacity(0.05) : _surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _hover ? cfg.color.withOpacity(0.5) : _border),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: cfg.color.withOpacity(0.1), borderRadius: BorderRadius.circular(16)),
                    child: Icon(cfg.icon, color: cfg.color, size: 28),
                  ),
                  Text("${widget.count}", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: cfg.color)),
                ],
              ),
              const Spacer(),
              Text(cfg.label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textPrimary)),
              Text(cfg.subtitle, style: const TextStyle(fontSize: 12, color: _textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── USER CARD ─────────────────────────────────────────────────────────────
class _UserCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final _RoleConfig config;
  const _UserCard({required this.data, required this.config});

  @override
  Widget build(BuildContext context) {
    final isOfficer = config.role == "Officer";
    final name = data["name"] ?? "Anonymous";
    final email = data["email"] ?? "N/A";

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: config.color.withOpacity(0.1),
            child: Text(name[0].toUpperCase(), style: TextStyle(color: config.color, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(name, style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13), overflow: TextOverflow.ellipsis),
                Text(email, style: const TextStyle(color: _textSecondary, fontSize: 11), overflow: TextOverflow.ellipsis),
                if (isOfficer && data["area"] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text("Sector: ${data["area"]}", style: TextStyle(color: config.color, fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── SEARCH INPUT ───────────────────────────────────────────────────────────
class _SearchInput extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const _SearchInput({required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 40,
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: _border)),
      child: TextField(
        onChanged: onChanged,
        style: const TextStyle(color: _textPrimary, fontSize: 12),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: _textSecondary, fontSize: 12),
          prefixIcon: const Icon(Icons.search_rounded, color: _textSecondary, size: 16),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}

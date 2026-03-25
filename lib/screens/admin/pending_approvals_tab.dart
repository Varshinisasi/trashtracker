import 'dart:html' as html;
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
const _success = Color(0xFF238636);
const _danger = Color(0xFFDA3633);
const _driverColor = Color(0xFF58A6FF);
const _officerColor = Color(0xFFBC8CFF);
const _driverLight = Color(0x1F58A6FF);
const _officerLight = Color(0x1FBC8CFF);
const _dangerLight = Color(0x1FDA3633);
const _accentLight = Color(0x1F39D353);

// ─── HELPERS ──────────────────────────────────────────────────────────────────
bool _isUrl(String v) => v.startsWith("http://") || v.startsWith("https://");

String _fileNameFromUrl(String url) {
  try {
    final seg = Uri.parse(url).pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => "document");
    return seg.split("?").first;
  } catch (_) {
    return "document";
  }
}

void _openUrl(String url) {
  html.window.open(url, '_blank');
}

bool _shouldHideKey(String key) {
  final k = key.toLowerCase();
  return k == "name" ||
      k == "approved" ||
      k == "lastupdated" ||
      k == "createdat" ||
      k == "joinedat" ||
      k == "timestamp" ||
      k == "updatedat";
}

// ─── MAIN WIDGET ─────────────────────────────────────────────────────────────
class PendingApprovalsTab extends StatefulWidget {
  const PendingApprovalsTab({super.key});

  @override
  State<PendingApprovalsTab> createState() => _PendingApprovalsTabState();
}

class _PendingApprovalsTabState extends State<PendingApprovalsTab>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TopBar(tabController: _tabController),
          const SizedBox(height: 24),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                _RoleList(role: "Officer"),
                _RoleList(role: "Truck Driver"),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── TOP BAR ─────────────────────────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  final TabController tabController;
  const _TopBar({required this.tabController});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _accent.withOpacity(0.3)),
              ),
              child: const Icon(Icons.verified_user_rounded, color: _accent, size: 24),
            ),
            const SizedBox(width: 20),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Review Queue",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  "Gatekeeping the TrashTracker ecosystem",
                  style: TextStyle(fontSize: 14, color: _textSecondary),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 32),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: TabBar(
            controller: tabController,
            indicator: BoxDecoration(
              color: _accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _accent.withOpacity(0.3)),
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerColor: Colors.transparent,
            labelColor: _accent,
            unselectedLabelColor: _textSecondary,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            tabs: const [
              Tab(text: "Officers"),
              Tab(text: "Truck Drivers"),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── ROLE LIST ────────────────────────────────────────────────────────────────
class _RoleList extends StatelessWidget {
  final String role;
  const _RoleList({required this.role});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("users")
          .where("approved", isEqualTo: false)
          .where("role", isEqualTo: role)
          .orderBy("name")
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator(color: _accent));
        }

        final users = snap.data!.docs;
        if (users.isEmpty) return _emptyState();

        return LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = constraints.maxWidth > 1200 ? 3 : (constraints.maxWidth > 800 ? 2 : 1);

            return GridView.builder(
              padding: const EdgeInsets.only(bottom: 40),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 20,
                mainAxisSpacing: 20,
                childAspectRatio: 1.8,
              ),
              itemCount: users.length,
              itemBuilder: (_, i) => _ApprovalCard(user: users[i], index: i),
            );
          },
        );
      },
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _surface,
              shape: BoxShape.circle,
              border: Border.all(color: _border),
            ),
            child: const Icon(Icons.done_all_rounded, color: _accent, size: 48),
          ),
          const SizedBox(height: 24),
          const Text(
            "Clear Skies",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _textPrimary),
          ),
          const SizedBox(height: 8),
          const Text(
            "No pending applications at the moment.",
            style: TextStyle(fontSize: 14, color: _textSecondary),
          ),
        ],
      ),
    );
  }
}

// ─── APPROVAL CARD ────────────────────────────────────────────────────────────
class _ApprovalCard extends StatefulWidget {
  final QueryDocumentSnapshot user;
  final int index;

  const _ApprovalCard({required this.user, required this.index});

  @override
  State<_ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<_ApprovalCard> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 400))..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _d => widget.user.data() as Map<String, dynamic>;
  String get _name => _d["name"] ?? "Unknown Identity";
  String get _email => _d["email"] ?? "No email provided";

  Future<void> _approve() async {
    setState(() => _processing = true);
    await FirebaseFirestore.instance.collection("users").doc(widget.user.id).update({"approved": true});
    if (mounted) setState(() => _processing = false);
  }

  Future<void> _reject() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(name: _name),
    );
    if (ok != true) return;
    setState(() => _processing = true);
    await FirebaseFirestore.instance.collection("users").doc(widget.user.id).delete();
    if (mounted) setState(() => _processing = false);
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: Container(
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _ProfileSheet(user: widget.user),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _accent.withOpacity(0.1),
                      child: Text(_name.isNotEmpty ? _name[0].toUpperCase() : "?",
                          style: const TextStyle(color: _accent, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_name,
                              style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text(_email,
                              style: const TextStyle(color: _textSecondary, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (_processing)
                  const Center(child: CircularProgressIndicator(color: _accent, strokeWidth: 2))
                else
                  Row(
                    children: [
                      Expanded(
                        child: _actionBtn("Accept", _success, _approve),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _actionBtn("Decline", _danger, _reject, isOutline: true),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback t, {bool isOutline = false}) {
    return ElevatedButton(
      onPressed: t,
      style: ElevatedButton.styleFrom(
        backgroundColor: isOutline ? Colors.transparent : color,
        foregroundColor: isOutline ? color : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: isOutline ? BorderSide(color: color) : BorderSide.none),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
    );
  }
}



// ─── PROFILE SHEET ────────────────────────────────────────────────────────────
class _ProfileSheet extends StatelessWidget {
  final QueryDocumentSnapshot user;
  const _ProfileSheet({required this.user});

  Map<String, dynamic> get _d => user.data() as Map<String, dynamic>;
  String get _name => _d["name"] ?? "No Name";
  String get _role => _d["role"] ?? "";
  bool get _isDriver => _role == "Truck Driver";
  Color get _roleColor => _isDriver ? _driverColor : _officerColor;
  Color get _roleLight => _isDriver ? _driverLight : _officerLight;
  IconData get _roleIcon =>
      _isDriver ? Icons.local_shipping_outlined : Icons.shield_outlined;

  String get _initials {
    final parts = _name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return _name.isNotEmpty ? _name[0].toUpperCase() : '?';
  }

  List<MapEntry<String, dynamic>> get _infoFields => _d.entries
      .where(
        (e) =>
            !_shouldHideKey(e.key) &&
            e.value != null &&
            e.value.toString().isNotEmpty &&
            !_isUrl(e.value.toString()),
      )
      .toList();

  List<MapEntry<String, dynamic>> get _docFields => _d.entries
      .where(
        (e) =>
            !_shouldHideKey(e.key) &&
            e.value != null &&
            e.value.toString().isNotEmpty &&
            _isUrl(e.value.toString()),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: _border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 22),
          // Avatar
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: _roleLight,
              shape: BoxShape.circle,
              border: Border.all(color: _roleColor.withOpacity(0.3), width: 2),
            ),
            child: Center(
              child: Text(
                _initials,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: _roleColor,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _name,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textPrimary,
              fontFamily: 'Georgia',
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(
              color: _roleLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_roleIcon, size: 12, color: _roleColor),
                const SizedBox(width: 5),
                Text(
                  _role,
                  style: TextStyle(
                    fontSize: 12,
                    color: _roleColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: _border),
          // Scrollable fields
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._infoFields.map(
                    (e) => _InfoRow(
                      label: _formatKey(e.key),
                      value: e.value.toString(),
                      icon: _iconForKey(e.key),
                    ),
                  ),
                  if (_docFields.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      "DOCUMENTS",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _textSecondary,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._docFields.map(
                      (e) => _DocumentPill(
                        label: _formatKey(e.key),
                        url: e.value.toString(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Action buttons
          Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              12,
              22,
              22 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection("users")
                          .doc(user.id)
                          .update({"approved": true});
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text("Approve"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection("users")
                          .doc(user.id)
                          .delete();
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text("Reject"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _danger,
                      side: BorderSide(color: _danger.withOpacity(0.4)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatKey(String key) {
    final r = key.replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m.group(0)}');
    return r[0].toUpperCase() + r.substring(1);
  }

  IconData _iconForKey(String key) {
    switch (key.toLowerCase()) {
      case "email":
        return Icons.email_outlined;
      case "phone":
      case "phonenumber":
        return Icons.phone_outlined;
      case "role":
        return Icons.badge_outlined;
      case "address":
        return Icons.location_on_outlined;
      case "licencenumber":
      case "licensenumber":
        return Icons.credit_card_outlined;
      case "vehiclenumber":
      case "truckid":
        return Icons.local_shipping_outlined;
      case "employeeid":
        return Icons.tag_outlined;
      case "area":
        return Icons.map_outlined;
      default:
        return Icons.info_outline_rounded;
    }
  }
}

// ─── INFO ROW ─────────────────────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _InfoRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _accentLight,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: _accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: _textSecondary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: _textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── DOCUMENT PILL ────────────────────────────────────────────────────────────
class _DocumentPill extends StatelessWidget {
  final String label;
  final String url;
  const _DocumentPill({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    final fileName = _fileNameFromUrl(url);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => _openUrl(url), // uses dart:html — no plugin needed
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: _driverLight,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: _driverColor.withOpacity(0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _driverColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.insert_drive_file_outlined,
                  color: _driverColor,
                  size: 17,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: _textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fileName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: _driverColor,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.open_in_new_rounded,
                size: 14,
                color: _driverColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── CONFIRM DIALOG ───────────────────────────────────────────────────────────
class _ConfirmDialog extends StatelessWidget {
  final String name;
  const _ConfirmDialog({required this.name});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: _dangerLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_remove_outlined,
                color: _danger,
                size: 26,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Reject Request?",
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: _textPrimary,
                fontFamily: 'Georgia',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Rejecting $name's request will permanently delete their account.",
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: _textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _border),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "Cancel",
                      style: TextStyle(
                        color: _textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _danger,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "Reject",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

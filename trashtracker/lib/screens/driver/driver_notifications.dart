import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'driver_pickups.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class DriverNotifications extends StatelessWidget {
  const DriverNotifications({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text("Alert Center",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _surface,
        foregroundColor: _textPrimary,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all_rounded, size: 20),
            onPressed: () => _markAllRead(context, uid),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("driver_notifications")
            .where("driverId", isEqualTo: uid)
            .orderBy("timestamp", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: _accent));
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              return _buildNotificationCard(context, doc.id, data);
            },
          );
        },
      ),
    );
  }

  Future<void> _markAllRead(BuildContext context, String uid) async {
    final batch = FirebaseFirestore.instance.batch();
    final snapshot = await FirebaseFirestore.instance
        .collection("driver_notifications")
        .where("driverId", isEqualTo: uid)
        .where("read", isEqualTo: false)
        .get();

    if (snapshot.docs.isEmpty) return;

    for (var doc in snapshot.docs) {
      batch.update(doc.reference, {"read": true});
    }
    await batch.commit();

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All notifications marked as read"),
          backgroundColor: _surface,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildEmptyState() {
    return Center(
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
            child: const Icon(Icons.notifications_off_outlined,
                size: 40, color: _textSecondary),
          ),
          const SizedBox(height: 16),
          const Text(
            "Nothing New",
            style: TextStyle(
                color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            "Your notification feed is empty.\nWe'll alert you when tasks arrive.",
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(
      BuildContext context, String docId, Map<String, dynamic> data) {
    final isUnread = !(data["read"] ?? false);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isUnread ? _surface : _bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isUnread ? _accent.withOpacity(0.3) : _border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          await FirebaseFirestore.instance
              .collection("driver_notifications")
              .doc(docId)
              .update({"read": true});

          if (data["requestId"] != null && context.mounted) {
            _showRequestDialog(context, data);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isUnread ? _accent.withOpacity(0.1) : _surface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isUnread ? Icons.bolt_rounded : Icons.notifications_none_rounded,
                      color: isUnread ? _accent : _textSecondary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data["title"] ?? "Notification",
                          style: TextStyle(
                            color: isUnread ? _textPrimary : _textSecondary,
                            fontWeight: isUnread ? FontWeight.bold : FontWeight.w500,
                            fontSize: 14,
                          ),
                        ),
                        if (data["timestamp"] != null)
                          Text(
                            _fmtTime(data["timestamp"] as Timestamp),
                            style: const TextStyle(color: _textSecondary, fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  if (isUnread)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: _accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                data["body"] ?? "",
                style: TextStyle(
                  color: isUnread ? _textPrimary.withOpacity(0.9) : _textSecondary,
                  fontSize: 13,
                ),
              ),
              if (data["zone"] != null || data["ward"] != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (data["zone"] != null)
                      _smallChip(Icons.map_rounded, "Zone: ${data["zone"]}"),
                    if (data["ward"] != null)
                      _smallChip(Icons.location_city_rounded, "Ward: ${data["ward"]}"),
                    if (data["binId"] != null)
                      _smallChip(Icons.delete_outline_rounded, "Bin: ${data["binId"]}"),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showRequestDialog(BuildContext context, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Pickup Request",
            style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dialogRow(Icons.delete_outline, "Bin ID", data["binId"]),
            _dialogRow(Icons.location_on_outlined, "Address", data["address"]),
            _dialogRow(Icons.map_outlined, "Location", "Zone ${data["zone"]}, Ward ${data["ward"]}"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("CLOSE", style: TextStyle(color: _textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: _bg,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DriverPickupScreen()),
              );
            },
            child: const Text("VIEW REQUESTS", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _dialogRow(IconData icon, String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: _accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: _textSecondary, fontSize: 11)),
                Text(value?.toString() ?? "N/A", style: const TextStyle(color: _textPrimary, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _textSecondary),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11, color: _textSecondary)),
        ],
      ),
    );
  }

  String _fmtTime(Timestamp ts) {
    final dt = ts.toDate();
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    return "${dt.day}/${dt.month}";
  }
}

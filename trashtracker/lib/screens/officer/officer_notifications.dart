import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class OfficerNotificationsPage extends StatelessWidget {
  const OfficerNotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text("Notifications", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _surface,
        foregroundColor: _textPrimary,
        elevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: _border, height: 1),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all_rounded, color: _accent),
            tooltip: "Mark all as read",
            onPressed: () async {
              final batch = FirebaseFirestore.instance.batch();
              final snapshot = await FirebaseFirestore.instance
                  .collection("officer_notifications")
                  .where("officerId", isEqualTo: uid)
                  .where("read", isEqualTo: false)
                  .get();

              for (var doc in snapshot.docs) {
                batch.update(doc.reference, {"read": true});
              }
              await batch.commit();

              if (context.mounted) {
                showDialog(
                  context: context,
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: _surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: _border)),
                    title: const Text("Success", style: TextStyle(color: _accent, fontWeight: FontWeight.bold)),
                    content: const Text("All notifications marked as read", style: TextStyle(color: _textPrimary)),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("OK", style: TextStyle(color: _accent, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                );
                );
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("officer_notifications")
            .where("officerId", isEqualTo: uid)
            .orderBy("timestamp", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: _accent));
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   Icon(Icons.notifications_none_rounded, size: 64, color: _border),
                  const SizedBox(height: 16),
                  const Text(
                    "No notifications yet",
                    style: TextStyle(color: _textSecondary, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              final isUnread = !(data["read"] ?? false);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isUnread ? _accent.withOpacity(0.3) : _border,
                    width: isUnread ? 1.5 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    FirebaseFirestore.instance
                        .collection("officer_notifications")
                        .doc(doc.id)
                        .update({"read": true});

                    _handleNotificationTap(context, data);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: _getTypeColor(data["type"]),
                              child: Icon(
                                _getTypeIcon(data["type"]),
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                data["title"] ?? "",
                                style: TextStyle(
                                  fontWeight: isUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (isUnread)
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: _accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          data["body"] ?? "",
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (data["binId"] != null)
                              _chip(
                                Icons.delete_outline,
                                "Bin: ${data["binId"]}",
                              ),
                            if (data["ward"] != null)
                              _chip(
                                Icons.location_city,
                                "Ward: ${data["ward"]}",
                              ),
                            if (data["zone"] != null)
                              _chip(Icons.grid_view, "Zone: ${data["zone"]}"),
                            if (data["driverName"] != null)
                              _chip(
                                Icons.person,
                                "Driver: ${data["driverName"]}",
                              ),
                            if (data["truckId"] != null)
                              _chip(
                                Icons.local_shipping,
                                "Truck: ${data["truckId"]}",
                              ),
                          ],
                        ),
                        if (data["timestamp"] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _formatTimestamp(data["timestamp"]),
                              style: const TextStyle(
                                fontSize: 10,
                                color: _textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _handleNotificationTap(BuildContext context, Map<String, dynamic> data) {
    final type = data["type"];

    if (type == "pickup_assigned" && data["truckId"] != null) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: _border)),
          title: Text(type == "pickup_assigned" ? "Pickup Assigned" : "Bin Cleared", style: const TextStyle(color: _accent, fontWeight: FontWeight.bold)),
          content: type == "pickup_assigned" 
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _dialogRow("Driver", data["driverName"]),
                  _dialogRow("Truck", data["truckId"]),
                  _dialogRow("Bin", data["binId"]),
                  _dialogRow("Ward", data["ward"]),
                ],
              )
            : Text("Bin ${data["binId"]} has been cleared", style: const TextStyle(color: _textPrimary)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("OK", style: TextStyle(color: _accent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  Widget _dialogRow(String label, dynamic value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Text("$label: ", style: const TextStyle(color: _textSecondary, fontWeight: FontWeight.bold, fontSize: 13)),
        Text("$value", style: const TextStyle(color: _textPrimary, fontSize: 13)),
      ],
    ),
  );

  Color _getTypeColor(String? type) {
    switch (type) {
      case "pickup_assigned":
        return _accent;
      case "bin_cleared":
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  IconData _getTypeIcon(String? type) {
    switch (type) {
      case "pickup_assigned":
        return Icons.local_shipping;
      case "bin_cleared":
        return Icons.check_circle;
      default:
        return Icons.notifications;
    }
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return "";
    if (timestamp is Timestamp) {
      final date = timestamp.toDate();
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays > 0) {
        return "${difference.inDays}d ago";
      } else if (difference.inHours > 0) {
        return "${difference.inHours}h ago";
      } else if (difference.inMinutes > 0) {
        return "${difference.inMinutes}m ago";
      } else {
        return "Just now";
      }
    }
    return "";
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _textSecondary),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 10, color: _textSecondary, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class DriverPickupHistoryPage extends StatelessWidget {
  const DriverPickupHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text("Deployment History",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _surface,
        foregroundColor: _textPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("pickup_tasks")
            .where("driverId", isEqualTo: uid)
            .where("status", isEqualTo: "completed")
            .orderBy("completedAt", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _accent));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyState();
          }

          final docs = snapshot.data!.docs;

          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final binLocation = d["binLocation"] as Map<String, dynamic>?;
              final completedAt = d["completedAt"] != null
                  ? (d["completedAt"] as Timestamp).toDate()
                  : null;

              return _buildHistoryCard(i, d, binLocation, completedAt);
            },
          );
        },
      ),
    );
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
            child: const Icon(Icons.history_rounded,
                size: 40, color: _textSecondary),
          ),
          const SizedBox(height: 16),
          const Text(
            "No Records Found",
            style: TextStyle(
                color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            "Your completed pickup assignments\nwill appear here.",
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(int index, Map<String, dynamic> d,
      Map<String, dynamic>? binLocation, DateTime? completedAt) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _bg,
                shape: BoxShape.circle,
                border: Border.all(color: _border),
              ),
              alignment: Alignment.center,
              child: Text(
                "${index + 1}",
                style: const TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d["binId"] ?? "Unknown Bin",
                    style: const TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    binLocation?["address"] ?? "Unknown address",
                    style: const TextStyle(
                      fontSize: 12,
                      color: _textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (binLocation?["ward"] != null) ...[
                        _smallChip(Icons.location_city, binLocation!["ward"]),
                        const SizedBox(width: 8),
                      ],
                      if (binLocation?["zone"] != null)
                        _smallChip(Icons.grid_view, binLocation!["zone"]),
                    ],
                  ),
                ],
              ),
            ),
            if (completedAt != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: _accent, size: 20),
                  const SizedBox(height: 4),
                  Text(
                    _fmtDate(completedAt),
                    style: const TextStyle(
                      fontSize: 10,
                      color: _textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _smallChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: _textSecondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 10),
          ),
        ],
      ),
    );
  }

  String _fmtDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0 && now.day == dt.day) return "Today";
    if (diff.inDays <= 1 && now.day != dt.day) return "Yesterday";
    return "${dt.day}/${dt.month}/${dt.year}";
  }
}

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

const _success = Color(0xFF39D353);
const _info = Color(0xFF58A6FF);
const _warning = Color(0xFFD29922);
const _error = Color(0xFFF85149);

class AdminStatsTab extends StatelessWidget {
  const AdminStatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection("driver_stats").snapshots(),
      builder: (context, statsSnap) {
        if (!statsSnap.hasData) return const Center(child: CircularProgressIndicator(color: _accent));

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection("users").where("role", isEqualTo: "driver").snapshots(),
          builder: (context, usersSnap) {
            if (!usersSnap.hasData) return const Center(child: CircularProgressIndicator(color: _accent));

            final statsMap = {for (final d in statsSnap.data!.docs) d.id: d.data() as Map<String, dynamic>};
            final users = usersSnap.data!.docs;

            int totalCompleted = 0, totalAccepted = 0, totalRejected = 0;
            for (final s in statsSnap.data!.docs) {
              final d = s.data() as Map<String, dynamic>;
              totalCompleted += (d["completed"] as num?)?.toInt() ?? 0;
              totalAccepted += (d["accepted"] as num?)?.toInt() ?? 0;
              totalRejected += (d["rejected"] as num?)?.toInt() ?? 0;
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Operational Analytics", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _textPrimary, letterSpacing: -0.5)),
                  const SizedBox(height: 8),
                  Text("Monitoring performance across ${users.length} active units", style: const TextStyle(fontSize: 14, color: _textSecondary)),
                  const SizedBox(height: 32),

                  // ── Summary row
                  Row(
                    children: [
                      _StatSummaryCard("Total Ops", "$totalCompleted", Icons.bolt_rounded, _success),
                      const SizedBox(width: 16),
                      _StatSummaryCard("Accepted", "$totalAccepted", Icons.check_circle_rounded, _info),
                      const SizedBox(width: 16),
                      _StatSummaryCard("Bypassed", "$totalRejected", Icons.cancel_rounded, _error),
                    ],
                  ),
                  const SizedBox(height: 40),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Fleet Breakdown", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textPrimary)),
                      TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.download_rounded, size: 16),
                        label: const Text("Export Logs", style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(foregroundColor: _info),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ── Driver List
                  ...users.map((user) => _DriverPerformanceCard(
                        uid: user.id,
                        uData: user.data() as Map<String, dynamic>,
                        stats: statsMap[user.id] ?? {},
                      )),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  final String title, value;
  final IconData icon;
  final Color color;
  const _StatSummaryCard(this.title, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: _border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle), child: Icon(icon, color: color, size: 20)),
            const SizedBox(height: 16),
            Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _textPrimary)),
            Text(title, style: const TextStyle(fontSize: 12, color: _textSecondary, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _DriverPerformanceCard extends StatelessWidget {
  final String uid;
  final Map<String, dynamic> uData, stats;
  const _DriverPerformanceCard({required this.uid, required this.uData, required this.stats});

  @override
  Widget build(BuildContext context) {
    final completed = (stats["completed"] as num?)?.toInt() ?? 0;
    final accepted = (stats["accepted"] as num?)?.toInt() ?? 0;
    final rejected = (stats["rejected"] as num?)?.toInt() ?? 0;
    final total = accepted + rejected;
    final rate = total == 0 ? 0.0 : accepted / total;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: _border)),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _info.withOpacity(0.1),
                child: Text((uData["name"] ?? "D")[0].toUpperCase(), style: const TextStyle(color: _info, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(uData["name"] ?? "Standard Unit", style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
                    Text("Zone: ${uData["zone"] ?? 'Global'} · ID: ${uid.substring(0, 6)}", style: const TextStyle(color: _textSecondary, fontSize: 11)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text("$completed", style: const TextStyle(color: _success, fontWeight: FontWeight.bold, fontSize: 20)),
                  const Text("Ops Completed", style: TextStyle(color: _textSecondary, fontSize: 10)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _StatusPill("$accepted OK", _info),
              const SizedBox(width: 8),
              _StatusPill("$rejected FAIL", _error),
              const Spacer(),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Text("Precision: ", style: TextStyle(color: _textSecondary, fontSize: 11)),
                        const SizedBox(width: 4),
                        Text("${(rate * 100).toStringAsFixed(1)}%", style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 11)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: rate, minHeight: 6, backgroundColor: _border, color: rate > 0.8 ? _success : (rate > 0.5 ? _warning : _error)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusPill(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
    );
  }
}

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

const _gold = Color(0xFFFFD700);
const _silver = Color(0xFFC0C0C0);
const _bronze = Color(0xFFCD7F32);

class AdminRankingsTab extends StatelessWidget {
  const AdminRankingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("driver_stats")
          .orderBy("completed", descending: true)
          .snapshots(),
      builder: (context, statsSnap) {
        if (!statsSnap.hasData) return const Center(child: CircularProgressIndicator(color: _accent));

        final statsDocs = statsSnap.data!.docs;

        return FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance
              .collection("users")
              .where("role", isEqualTo: "driver")
              .get(),
          builder: (context, usersSnap) {
            if (!usersSnap.hasData) return const Center(child: CircularProgressIndicator(color: _accent));

            final usersMap = {
              for (final d in usersSnap.data!.docs)
                d.id: d.data() as Map<String, dynamic>,
            };

            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Global Leaderboard", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _textPrimary, letterSpacing: -0.5)),
                  const SizedBox(height: 8),
                  const Text("Top performing units ranked by successful pickups", style: TextStyle(fontSize: 14, color: _textSecondary)),
                  const SizedBox(height: 40),

                  // ── Podium
                  if (statsDocs.length >= 3) _buildPodium(statsDocs, usersMap),

                  const SizedBox(height: 48),
                  const Text("Full Hierarchy", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _textPrimary)),
                  const SizedBox(height: 16),

                  // ── List
                  ...List.generate(statsDocs.length, (i) {
                    final doc = statsDocs[i];
                    final stats = doc.data() as Map<String, dynamic>;
                    final driver = usersMap[doc.id] ?? {};
                    final rank = i + 1;
                    
                    return _RankingCard(
                      rank: rank,
                      data: driver,
                      stats: stats,
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPodium(List<QueryDocumentSnapshot> docs, Map<String, Map<String, dynamic>> usersMap) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _PodiumPosition(rank: 2, doc: docs[1], driver: usersMap[docs[1].id] ?? {}, height: 120),
        const SizedBox(width: 20),
        _PodiumPosition(rank: 1, doc: docs[0], driver: usersMap[docs[0].id] ?? {}, height: 160),
        const SizedBox(width: 20),
        _PodiumPosition(rank: 3, doc: docs[2], driver: usersMap[docs[2].id] ?? {}, height: 90),
      ],
    );
  }
}

class _PodiumPosition extends StatelessWidget {
  final int rank;
  final QueryDocumentSnapshot doc;
  final Map<String, dynamic> driver;
  final double height;
  const _PodiumPosition({required this.rank, required this.doc, required this.driver, required this.height});

  @override
  Widget build(BuildContext context) {
    final stats = doc.data() as Map<String, dynamic>;
    final done = (stats["completed"] as num?)?.toInt() ?? 0;
    final color = rank == 1 ? _gold : (rank == 2 ? _silver : _bronze);

    return Expanded(
      child: Column(
        children: [
          CircleAvatar(
            radius: rank == 1 ? 32 : 26,
            backgroundColor: color.withOpacity(0.1),
            child: Text((driver["name"] ?? "?")[0].toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: rank == 1 ? 24 : 18)),
          ),
          const SizedBox(height: 12),
          Text(driver["name"] ?? "Unit", style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 13), textAlign: TextAlign.center, maxLines: 1),
          Text("$done", style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 12),
          Container(
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withOpacity(0.4), color.withOpacity(0.05)]),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 12),
            child: Text("#$rank", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
          ),
        ],
      ),
    );
  }
}

class _RankingCard extends StatelessWidget {
  final int rank;
  final Map<String, dynamic> data, stats;
  const _RankingCard({required this.rank, required this.data, required this.stats});

  @override
  Widget build(BuildContext context) {
    final done = (stats["completed"] as num?)?.toInt() ?? 0;
    final color = rank == 1 ? _gold : (rank == 2 ? _silver : (rank == 3 ? _bronze : _border));
    final isTop = rank <= 3;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isTop ? color.withOpacity(0.5) : _border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: isTop ? color.withOpacity(0.1) : Colors.transparent, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text("$rank", style: TextStyle(color: isTop ? color : _textSecondary, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 16),
          CircleAvatar(
            backgroundColor: _textSecondary.withOpacity(0.1),
            radius: 18,
            child: Text((data["name"] ?? "?")[0].toUpperCase(), style: const TextStyle(color: _textSecondary, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data["name"] ?? "Standard Unit", style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
                Text("Zone: ${data["zone"] ?? 'Global'}", style: const TextStyle(color: _textSecondary, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("$done", style: TextStyle(color: isTop ? color : _success, fontWeight: FontWeight.bold, fontSize: 18)),
              const Text("PICKUPS", style: TextStyle(color: _textSecondary, fontSize: 9, letterSpacing: 1)),
            ],
          ),
        ],
      ),
    );
  }
}

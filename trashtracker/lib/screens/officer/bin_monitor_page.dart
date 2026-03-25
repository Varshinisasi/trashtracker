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

class BinMonitoringPage extends StatefulWidget {
  const BinMonitoringPage({super.key});

  @override
  State<BinMonitoringPage> createState() => _BinMonitoringPageState();
}

class _BinMonitoringPageState extends State<BinMonitoringPage> {
  String? _officerArea; // your schema uses "area", not "ward"
  bool _showFullOnly = false;
  bool _areaLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadOfficerArea();
  }

  Future<void> _loadOfficerArea() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _areaLoaded = true);
      return;
    }

    final doc = await FirebaseFirestore.instance
        .collection("users")
        .doc(user.uid)
        .get();

    if (mounted) {
      // Your schema has "area" (e.g. "Ward 66"), fall back to "ward" if ever added
      final area = (doc["area"] ?? doc["ward"])?.toString().trim();
      setState(() {
        _officerArea = area;
        _areaLoaded = true;
      });

      debugPrint("[BinMonitor] uid        = ${user.uid}");
      debugPrint("[BinMonitor] area field = $_officerArea");
      debugPrint("[BinMonitor] full doc   = ${doc.data()}");
    }
  }

  // ── Original helpers
  Color getStatusColor(int level) {
    if (level > 90) return Colors.red;
    if (level > 70) return Colors.orange;
    if (level > 30) return Colors.yellow.shade700;
    return Colors.green;
  }

  String getStatusText(int level) {
    if (level > 95) return "Overflow";
    if (level > 80) return "Full";
    if (level > 50) return "Half";
    if (level > 20) return "Low";
    return "Empty";
  }

  /// Reads fill level from your actual schema:
  /// bins.subBins.organic.level / .recyclable.level / .nonrecyclable.level
  /// Falls back to top-level "level" field if subBins not present.
  int _maxFill(Map<String, dynamic> data) {
    // ── New schema: subBins map
    final subBins = data["subBins"] as Map<String, dynamic>?;
    if (subBins != null && subBins.isNotEmpty) {
      int max = 0;
      for (final sub in subBins.values) {
        final lvl =
            ((sub as Map<String, dynamic>)["level"] as num?)?.toInt() ?? 0;
        if (lvl > max) max = lvl;
      }
      return max;
    }

    // ── Legacy schema: fillLevels map
    final fillLevels = data["fillLevels"] as Map<String, dynamic>?;
    if (fillLevels != null && fillLevels.isNotEmpty) {
      return fillLevels.values
          .map((v) => (v as num).toInt())
          .fold(0, (a, b) => a > b ? a : b);
    }

    // ── Oldest schema: single "level" field
    return (data["level"] as num?)?.toInt() ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    if (!_areaLoaded) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }

    if (_officerArea == null || _officerArea!.isEmpty) {
      return _noAreaState();
    }

    return Column(
      children: [
        // ─── Filter Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: const BoxDecoration(
            color: _card,
            border: Border(bottom: BorderSide(color: _border)),
          ),
          child: Row(
            children: [
              const Icon(Icons.location_city_rounded, size: 16, color: _accent),
              const SizedBox(width: 10),
              Text(
                "AREA: ${_officerArea!.toUpperCase()}",
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: _textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
              const Spacer(),
              const Text(
                "FULL ONLY",
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 24,
                child: Switch(
                  value: _showFullOnly,
                  activeColor: _accent,
                  onChanged: (v) => setState(() => _showFullOnly = v),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection("bins").snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: _accent),
                );
              }
              if (snapshot.hasError) {
                return _errorWidget(snapshot.error.toString());
              }

              // Filter in code for more flexibility with Ward/Area naming
              final allDocs = snapshot.data?.docs ?? [];
              var bins = allDocs.where((doc) {
                final d = doc.data() as Map<String, dynamic>;
                final binWard = d["ward"]?.toString().trim().toLowerCase();
                final officerArea = _officerArea?.toLowerCase().trim();
                return binWard == officerArea ||
                    (officerArea != null &&
                        binWard != null &&
                        officerArea.contains(binWard));
              }).toList();

              if (bins.isEmpty) {
                return _noBinsState();
              }

              // Apply full-only filter
              if (_showFullOnly) {
                bins = bins.where((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return _maxFill(d) >= 90;
                }).toList();

                if (bins.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 64,
                          color: _accent,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "All bins in $_officerArea are OK 🎉",
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: bins.length,
                itemBuilder: (context, index) {
                  final data = bins[index].data() as Map<String, dynamic>;
                  final maxFill = _maxFill(data);
                  final statusColor = getStatusColor(maxFill);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: _surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: maxFill >= 90
                            ? const Color(0xFFFF6B6B).withOpacity(0.5)
                            : _border,
                        width: maxFill >= 90 ? 2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(
                            maxFill >= 90 ? 0.2 : 0.1,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Bin ${data["binId"] ?? ""}",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: _textPrimary,
                                ),
                              ),
                              _statusChip(data["status"] ?? "active"),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            data["address"] ?? "",
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 13,
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Overall progress bar (original)
                          LinearProgressIndicator(
                            value: maxFill / 100,
                            minHeight: 10,
                            backgroundColor: _bg,
                            valueColor: AlwaysStoppedAnimation(statusColor),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "$maxFill% FULL",
                                style: const TextStyle(
                                  color: _textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                getStatusText(maxFill).toUpperCase(),
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),

                          // Per-sub-bin breakdown
                          if (data["subBins"] != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              "Sub-bin Breakdown",
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._subBinBars(
                              data["subBins"] as Map<String, dynamic>,
                            ),
                          ],

                          if (maxFill >= 90) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B6B).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(
                                    0xFFFF6B6B,
                                  ).withOpacity(0.3),
                                ),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.warning_rounded,
                                    color: Color(0xFFFF6B6B),
                                    size: 16,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    "Pickup request raised",
                                    style: TextStyle(
                                      color: Color(0xFFFF6B6B),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _subBinBars(Map<String, dynamic> subBins) {
    final colorMap = {
      "organic": Colors.brown,
      "recyclable": Colors.blue,
      "nonrecyclable": Colors.orange.shade700,
    };

    return subBins.entries.map((entry) {
      final subData = entry.value as Map<String, dynamic>? ?? {};
      final level = (subData["level"] as num?)?.toInt() ?? 0;
      final color = colorMap[entry.key.toLowerCase()] ?? Colors.grey;
      final label = entry.key[0].toUpperCase() + entry.key.substring(1);

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label + Percentage Row
            Row(
              children: [
                SizedBox(
                  width: 90, // fixed width for label
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Stack(
                    children: [
                      // Background bar
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      // Filled bar
                      FractionallySizedBox(
                        widthFactor: level / 100,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: level >= 90
                                ? Colors.red
                                : level >= 70
                                ? Colors.orange
                                : color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 35,
                  child: Text(
                    "$level%",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: level >= 90
                          ? FontWeight.bold
                          : FontWeight.w600,
                      color: level >= 90
                          ? const Color(0xFFFF6B6B)
                          : _textPrimary,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _statusChip(String status) {
    final colorMap = {
      "active": Colors.green,
      "Full": Colors.red,
      "Filling": Colors.orange,
      "pickup_requested": Colors.orange,
      "accepted": Colors.blue,
      "Empty": Colors.green,
    };

    final color = colorMap[status] ?? Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Text(
        status.replaceAll("_", " ").toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _noAreaState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_city_rounded,
                size: 48,
                color: Colors.orange,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              "No area assigned",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "Your user document does not have an 'area' field.\n"
              "The admin needs to set it in Firestore.",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: _textSecondary),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 140,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.refresh_rounded),
                label: const Text("RETRY"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: _bg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: () {
                  setState(() => _areaLoaded = false);
                  _loadOfficerArea();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noBinsState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, size: 64, color: _border),
            const SizedBox(height: 16),
            const Text(
              "No bins found",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "No bins with area = \"$_officerArea\".\n\n"
              "Check that the bin's 'area' field matches exactly.",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: _textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorWidget(String detail) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              "Firestore error",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              "If this says 'requires an index', tap the link\nin your Flutter console to create it.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.orange),
            ),
          ],
        ),
      ),
    );
  }
}

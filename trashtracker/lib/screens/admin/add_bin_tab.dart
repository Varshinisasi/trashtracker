import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/location_service.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

const _organicColor = Color(0xFF39D353);
const _recyclableColor = Color(0xFF58A6FF);
const _nonRecyclableColor = Color(0xFFF85149);

// ─── SUB-BIN MODEL ────────────────────────────────────────────────────────────
class SubBin {
  final String type;
  final int level;
  const SubBin({required this.type, required this.level});

  Color get color {
    switch (type) {
      case "Organic":
        return _organicColor;
      case "Recyclable":
        return _recyclableColor;
      default:
        return _nonRecyclableColor;
    }
  }

  IconData get icon {
    switch (type) {
      case "Organic":
        return Icons.eco_rounded;
      case "Recyclable":
        return Icons.recycling_rounded;
      default:
        return Icons.delete_sweep_outlined;
    }
  }

  String get status => level >= 90 ? "Full" : (level >= 30 ? "Partial" : "Optimal");
}

// ─── HELPERS ─────────────────────────────────────────────────────────────────
List<SubBin> _extractSubBins(Map<String, dynamic> data) {
  final s = data["subBins"] as Map<String, dynamic>? ?? {};
  return [
    SubBin(type: "Organic", level: (s["organic"]?["level"] ?? 0) as int),
    SubBin(type: "Recyclable", level: (s["recyclable"]?["level"] ?? 0) as int),
    SubBin(type: "Non-Recyclable", level: (s["nonRecyclable"]?["level"] ?? 0) as int),
  ];
}

// ─── MAIN WIDGET ─────────────────────────────────────────────────────────────
class AddBinTab extends StatelessWidget {
  const AddBinTab({super.key});

  Future<void> _deleteBin(BuildContext context, String binId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteDialog(binId: binId),
    );
    if (confirmed != true) return;
    await FirebaseFirestore.instance.collection("bins").doc(binId).delete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Bin decommissioned"), backgroundColor: _surface),
      );
    }
  }

  void _openAddDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _AddBinDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection("bins").orderBy("binId").snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: _accent));
          }
          final bins = snapshot.data!.docs;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(context)),
              SliverToBoxAdapter(child: _buildStats(bins)),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
              bins.isEmpty
                  ? SliverToBoxAdapter(child: _buildEmptyState())
                  : SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 0),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 450,
                          mainAxisSpacing: 20,
                          crossAxisSpacing: 20,
                          childAspectRatio: 1.6,
                        ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          return _BinCard(
                            bin: bins[index],
                            onDelete: (id) => _deleteBin(context, id),
                          );
                        }, childCount: bins.length),
                      ),
                    ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Fleet Management",
                style: TextStyle(color: _textPrimary, fontSize: 24, fontWeight: FontWeight.bold),
              ),
              Text(
                "Monitor and deploy smart bin infrastructure",
                style: TextStyle(color: _textSecondary, fontSize: 14),
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: () => _openAddDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text("Deploy Bin"),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: _bg,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(List<QueryDocumentSnapshot> bins) {
    final total = bins.length;
    final critical = bins.where((b) {
      final subs = _extractSubBins(b.data() as Map<String, dynamic>);
      return subs.any((s) => s.level >= 90);
    }).length;

    return Row(
      children: [
        _statCard("Total Assets", "$total", Icons.inventory_2_outlined, _accent),
        const SizedBox(width: 16),
        _statCard("Critical Level", "$critical", Icons.warning_amber_rounded, _nonRecyclableColor),
        const SizedBox(width: 16),
        _statCard("Online Nodes", "$total", Icons.sensors_rounded, _recyclableColor),
      ],
    );
  }

  Widget _statCard(String label, String val, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 12),
            Text(val, style: const TextStyle(color: _textPrimary, fontSize: 24, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(color: _textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        children: [
          const SizedBox(height: 60),
          Icon(Icons.auto_delete_outlined, color: _textSecondary.withOpacity(0.3), size: 64),
          const SizedBox(height: 20),
          const Text("No infrastructure deployed", style: TextStyle(color: _textSecondary)),
        ],
      ),
    );
  }
}

// ─── ADD BIN DIALOG ───────────────────────────────────────────────────────────
class _AddBinDialog extends StatefulWidget {
  const _AddBinDialog();

  @override
  State<_AddBinDialog> createState() => _AddBinDialogState();
}

class _AddBinDialogState extends State<_AddBinDialog> {
  final _binIdCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _saving = false;

  Future<void> _submit() async {
    final binId = _binIdCtrl.text.trim();
    final address = _addressCtrl.text.trim();
    if (binId.isEmpty || address.isEmpty) return;

    setState(() => _saving = true);
    final locationService = LocationService();

    try {
      final loc = await locationService.getLocationFromAddress(address);
      await FirebaseFirestore.instance.collection("bins").doc(binId).set({
        "binId": binId,
        "address": address,
        "latitude": loc['latitude'],
        "longitude": loc['longitude'],
        "ward": loc['ward'],
        "zone": loc['zone'],
        "needsPickup": false,
        "pickupRequested": false,
        "pickupRequestId": null,
        "lastUpdated": FieldValue.serverTimestamp(),
        "subBins": {
          "organic": {"level": 0, "status": "Empty"},
          "recyclable": {"level": 0, "status": "Empty"},
          "nonRecyclable": {"level": 0, "status": "Empty"},
        },
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: _surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        padding: const EdgeInsets.all(32),
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Deploy New Node", style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            _inputField("Bin ID", _binIdCtrl, Icons.tag_rounded),
            const SizedBox(height: 16),
            _inputField("Operational Address", _addressCtrl, Icons.location_on_rounded),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: _bg,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: _bg, strokeWidth: 2)) : const Text("Deploy"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _inputField(String label, TextEditingController ctrl, IconData icon) {
    return TextField(
      controller: ctrl,
      style: const TextStyle(color: _textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _textSecondary),
        prefixIcon: Icon(icon, color: _accent, size: 20),
        filled: true,
        fillColor: _bg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      ),
    );
  }
}

// ─── BIN CARD ─────────────────────────────────────────────────────────────────
class _BinCard extends StatelessWidget {
  final QueryDocumentSnapshot bin;
  final void Function(String) onDelete;
  const _BinCard({required this.bin, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final data = bin.data() as Map<String, dynamic>;
    final binId = data["binId"] ?? "";
    final address = data["address"] ?? "";
    final subBins = _extractSubBins(data);

    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.sensors_rounded, color: _accent, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(binId, style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                      Text(address, style: const TextStyle(color: _textSecondary, fontSize: 11), maxLines: 1),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => onDelete(binId),
                  icon: const Icon(Icons.delete_outline_rounded, color: _nonRecyclableColor, size: 18),
                ),
              ],
            ),
          ),
          const Divider(color: _border, height: 1),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: subBins.map((s) => Expanded(child: _subBinTile(s))).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _subBinTile(SubBin s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(s.icon, color: s.color, size: 16),
          const SizedBox(height: 8),
          Text(s.type, style: const TextStyle(color: _textSecondary, fontSize: 9)),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: s.level / 100,
              minHeight: 4,
              backgroundColor: _bg,
              valueColor: AlwaysStoppedAnimation(s.color),
            ),
          ),
          const SizedBox(height: 4),
          Text("${s.level}%", style: TextStyle(color: s.color, fontWeight: FontWeight.bold, fontSize: 11)),
        ],
      ),
    );
  }
}

// ─── DELETE DIALOG ────────────────────────────────────────────────────────────
class _DeleteDialog extends StatelessWidget {
  final String binId;
  const _DeleteDialog({required this.binId});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text("Decommission Bin?", style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
      content: Text("Warning: Removing node $binId will erase all telemetry data.", style: const TextStyle(color: _textSecondary)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: _nonRecyclableColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text("Confirm"),
        ),
      ],
    );
  }
}

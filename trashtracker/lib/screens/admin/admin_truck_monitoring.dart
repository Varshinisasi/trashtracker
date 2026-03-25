import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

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

class AdminTruckMonitoring extends StatefulWidget {
  const AdminTruckMonitoring({super.key});

  @override
  State<AdminTruckMonitoring> createState() => _AdminTruckMonitoringState();
}

class _AdminTruckMonitoringState extends State<AdminTruckMonitoring> {
  final MapController _mapController = MapController();
  List<_TruckMarker> _trucks = [];
  List<_BinMarker> _bins = [];
  String? _selectedZone;
  List<String> _zones = [];
  StreamSubscription? _truckSub;
  StreamSubscription? _binSub;
  String? _selectedTruckId;

  @override
  void initState() {
    super.initState();
    _subscribeData();
    _loadZones();
  }

  @override
  void dispose() {
    _truckSub?.cancel();
    _binSub?.cancel();
    super.dispose();
  }

  Future<void> _loadZones() async {
    final snap = await FirebaseFirestore.instance.collection("trucks").where("shiftStarted", isEqualTo: true).get();
    final zones = snap.docs.map((d) => (d.data()["zone"] ?? "").toString()).where((z) => z.isNotEmpty).toSet().toList()..sort();
    if (mounted) setState(() => _zones = zones);
  }

  void _subscribeData() {
    Query truckQuery = FirebaseFirestore.instance.collection("trucks").where("shiftStarted", isEqualTo: true);
    if (_selectedZone != null && _selectedZone!.isNotEmpty) truckQuery = truckQuery.where("zone", isEqualTo: _selectedZone);

    _truckSub = truckQuery.snapshots().listen((snap) {
      final list = <_TruckMarker>[];
      for (final doc in snap.docs) {
        final d = doc.data() as Map<String, dynamic>;
        final lat = (d["latitude"] as num?)?.toDouble();
        final lng = (d["longitude"] as num?)?.toDouble();
        if (lat == null || lng == null) continue;
        list.add(_TruckMarker(
          id: doc.id,
          truckNumber: d["truckNumber"] ?? "",
          driverName: d["driverName"] ?? "Unit",
          zone: d["zone"] ?? "Global",
          ward: d["ward"] ?? "–",
          position: LatLng(lat, lng),
          isOnPickup: d["currentRequestId"] != null,
        ));
      }
      if (mounted) setState(() => _trucks = list);
    });

    Query binQuery = FirebaseFirestore.instance.collection("bins");
    if (_selectedZone != null && _selectedZone!.isNotEmpty) binQuery = binQuery.where("zone", isEqualTo: _selectedZone);

    _binSub = binQuery.snapshots().listen((snap) {
      final list = <_BinMarker>[];
      for (final doc in snap.docs) {
        final d = doc.data() as Map<String, dynamic>;
        final lat = (d["latitude"] as num?)?.toDouble();
        final lng = (d["longitude"] as num?)?.toDouble();
        if (lat == null || lng == null) continue;

        final subBins = d["subBins"] as Map<String, dynamic>? ?? {};
        int maxFill = 0;
        subBins.forEach((key, value) {
          final level = (value["level"] as num?)?.toInt() ?? 0;
          if (level > maxFill) maxFill = level;
        });

        String status = d["status"] ?? "active";
        if (d["pickupRequested"] == true) status = "pickup_requested";

        list.add(_BinMarker(
          binId: d["binId"] ?? doc.id,
          ward: d["ward"] ?? "–",
          zone: d["zone"] ?? "–",
          address: d["address"] ?? "",
          status: status,
          maxFill: maxFill,
          position: LatLng(lat, lng),
        ));
      }
      if (mounted) setState(() => _bins = list);
    });
  }

  void _applyZoneFilter(String? zone) {
    _truckSub?.cancel();
    _binSub?.cancel();
    setState(() => _selectedZone = zone);
    _subscribeData();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // ── Toolbar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: const BoxDecoration(color: _bg, border: Border(bottom: BorderSide(color: _border))),
          child: Row(
            children: [
              const Icon(Icons.sensors_rounded, color: _success, size: 20),
              const SizedBox(width: 12),
              const Text("Tactical Overview", style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(width: 24),
              Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: _border)),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _selectedZone,
                    dropdownColor: _surface,
                    style: const TextStyle(color: _textPrimary, fontSize: 12),
                    items: [
                      const DropdownMenuItem(value: null, child: Text("All Sectors")),
                      ..._zones.map((z) => DropdownMenuItem(value: z, child: Text(z))),
                    ],
                    onChanged: _applyZoneFilter,
                  ),
                ),
              ),
              const Spacer(),
              _LegendItem(_info, "Idle"),
              const SizedBox(width: 16),
              _LegendItem(_success, "Active"),
              const SizedBox(width: 16),
              _LegendItem(_error, "Critical"),
            ],
          ),
        ),

        // ── Map + Panel
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: const MapOptions(initialCenter: LatLng(11.0168, 76.9558), initialZoom: 13),
                children: [
                   TileLayer(
                      urlTemplate: "https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png",
                      subdomains: const ['a', 'b', 'c', 'd'],
                    ),
                  MarkerLayer(
                    markers: _bins.map((bin) => Marker(
                      point: bin.position,
                      width: 50,
                      height: 50,
                      child: GestureDetector(
                        onTap: () => _showBinInfo(bin),
                        child: _BinMarkerWidget(fill: bin.maxFill, requested: bin.status == "pickup_requested"),
                      ),
                    )).toList(),
                  ),
                  MarkerLayer(
                    markers: _trucks.map((truck) => Marker(
                      point: truck.position,
                      width: 60,
                      height: 60,
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTruckId = truck.id),
                        child: _TruckMarkerWidget(isActive: truck.isOnPickup),
                      ),
                    )).toList(),
                  ),
                ],
              ),
              if (_selectedTruckId != null)
                Positioned(
                  right: 20,
                  top: 20,
                  bottom: 20,
                  child: _TruckDetailPanel(
                    truck: _trucks.firstWhere((t) => t.id == _selectedTruckId, orElse: () => _trucks.first),
                    onClose: () => setState(() => _selectedTruckId = null),
                  ),
                ),
            ],
          ),
        ),

        // ── Bottom status bar
        _BottomStatusBar(trucks: _trucks, bins: _bins),
      ],
    );
  }

  void _showBinInfo(_BinMarker bin) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: _border)),
        title: Row(
          children: [
            const Icon(Icons.delete_sweep_rounded, color: _success),
            const SizedBox(width: 12),
            Text("Terminal: ${bin.binId}", style: const TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DialogRow("Location", bin.address),
            _DialogRow("Sector", bin.zone),
            _DialogRow("Load Status", "${bin.maxFill}%"),
            _DialogRow("Operational State", bin.status.toUpperCase()),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CLOSE", style: TextStyle(color: _success, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem(this.color, this.label);
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withOpacity(0.5), blurRadius: 4)])),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: _textSecondary, fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _TruckMarkerWidget extends StatelessWidget {
  final bool isActive;
  const _TruckMarkerWidget({required this.isActive});
  @override
  Widget build(BuildContext context) {
    final color = isActive ? _success : _info;
    return Container(
      decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
      child: Center(child: Icon(Icons.local_shipping_rounded, color: color, size: 20)),
    );
  }
}

class _BinMarkerWidget extends StatelessWidget {
  final int fill;
  final bool requested;
  const _BinMarkerWidget({required this.fill, required this.requested});
  @override
  Widget build(BuildContext context) {
    final color = requested || fill >= 90 ? _error : (fill >= 70 ? _warning : _success);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6), boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 6)]),
          child: Text("$fill%", style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
        ),
        Icon(Icons.location_on_rounded, color: color, size: 24),
      ],
    );
  }
}

class _DialogRow extends StatelessWidget {
  final String label, value;
  const _DialogRow(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: _textSecondary, fontSize: 13)),
          Text(value, style: const TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _TruckDetailPanel extends StatelessWidget {
  final _TruckMarker truck;
  final VoidCallback onClose;
  const _TruckDetailPanel({required this.truck, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final statusColor = truck.isOnPickup ? _success : _info;
    return Container(
      width: 300,
      decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: _border), boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 40)]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
            child: Row(
              children: [
                Icon(Icons.local_shipping_rounded, color: statusColor),
                const SizedBox(width: 12),
                Text(truck.truckNumber, style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.close_rounded, color: _textSecondary), onPressed: onClose),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailItem("Operator", truck.driverName, Icons.person_rounded),
                _DetailItem("Sector", truck.zone, Icons.grid_view_rounded),
                _DetailItem("Precision", "Optimal", Icons.bolt_rounded),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: _border)),
                  child: Column(
                    children: [
                      Text(truck.isOnPickup ? "ACTIVE MISSION" : "STANDBY", style: TextStyle(color: statusColor, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1.5)),
                      const SizedBox(height: 8),
                      Text(truck.isOnPickup ? "Unit is currently en route to a collection point" : "Unit is awaiting new coordinates", textAlign: TextAlign.center, style: const TextStyle(color: _textSecondary, fontSize: 12)),
                    ],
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

class _DetailItem extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _DetailItem(this.label, this.value, this.icon);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Icon(icon, color: _textSecondary, size: 18),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _textSecondary, fontSize: 11)),
              Text(value, style: const TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomStatusBar extends StatelessWidget {
  final List<_TruckMarker> trucks;
  final List<_BinMarker> bins;
  const _BottomStatusBar({required this.trucks, required this.bins});

  @override
  Widget build(BuildContext context) {
    final active = trucks.where((t) => t.isOnPickup).length;
    final critical = bins.where((b) => b.maxFill >= 90).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(color: _bg, border: Border(top: BorderSide(color: _border))),
      child: Row(
        children: [
          _StatusStat(Icons.local_shipping_rounded, "${trucks.length} UNITS", _info),
          const SizedBox(width: 24),
          _StatusStat(Icons.bolt_rounded, "$active DEPLOYED", _success),
          const Spacer(),
          _StatusStat(Icons.delete_sweep_rounded, "${bins.length} NODES", _textSecondary),
          const SizedBox(width: 24),
          _StatusStat(Icons.warning_rounded, "$critical ALERT", _error),
        ],
      ),
    );
  }
}

class _StatusStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _StatusStat(this.icon, this.label, this.color);
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 14),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
      ],
    );
  }
}

class _TruckMarker {
  final String id, truckNumber, driverName, zone, ward;
  final LatLng position;
  final bool isOnPickup;
  _TruckMarker({required this.id, required this.truckNumber, required this.driverName, required this.zone, required this.ward, required this.position, required this.isOnPickup});
}

class _BinMarker {
  final String binId, ward, zone, address, status;
  final int maxFill;
  final LatLng position;
  _BinMarker({required this.binId, required this.ward, required this.zone, required this.address, required this.status, required this.maxFill, required this.position});
}

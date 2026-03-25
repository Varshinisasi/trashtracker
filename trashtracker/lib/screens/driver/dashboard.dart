import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'driver_pickups.dart';
import 'driver_notifications.dart';
import 'driver_pickup_history_page.dart';
import '../../services/location_service.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _accentDim = Color(0xFF238636);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);
const _error = Color(0xFFFF6B6B);
const _warning = Color(0xFFE3B341);

class DriverDashboard extends StatefulWidget {
  const DriverDashboard({super.key});

  @override
  State<DriverDashboard> createState() => _DriverDashboardState();
}

class _DriverDashboardState extends State<DriverDashboard> {
  int completed = 0, accepted = 0, rejected = 0;
  int stateRank = 0;
  bool shiftStarted = false;
  String? activeTruckId;

  List<DocumentSnapshot> trucks = [];
  String? selectedTruckId;

  Map<String, dynamic>? _locationData;
  LatLng? currentLatLng;
  String driverName = "Driver";

  final LocationService _locationService = LocationService();
  final MapController _mapController = MapController();
  StreamSubscription? _statsSub;

  @override
  void initState() {
    super.initState();
    _loadDriverInfo();
    _detectLocationAndTrucks();
    _subscribeStats();
    _checkForActiveTask();
  }

  @override
  void dispose() {
    _locationService.stopLiveTracking();
    _statsSub?.cancel();
    super.dispose();
  }

  Future<void> _checkForActiveTask() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final taskSnapshot = await FirebaseFirestore.instance
        .collection("pickup_tasks")
        .where("driverId", isEqualTo: uid)
        .where("status", whereIn: ["assigned", "in_progress"])
        .limit(1)
        .get();

    if (taskSnapshot.docs.isNotEmpty && mounted) {
      final task = taskSnapshot.docs.first;
      final data = task.data() as Map<String, dynamic>;
      final binLocation = data["binLocation"] as Map<String, dynamic>?;

      if (binLocation != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => DriverActiveTaskScreen(
                taskId: task.id,
                binId: data["binId"] ?? "",
                binLocation: LatLng(
                  (binLocation["latitude"] as num).toDouble(),
                  (binLocation["longitude"] as num).toDouble(),
                ),
                address: binLocation["address"] ?? "",
              ),
            ),
          );
        });
      }
    }
  }

  Future<void> _loadDriverInfo() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final doc =
        await FirebaseFirestore.instance.collection("users").doc(uid).get();
    if (doc.exists && mounted) {
      setState(() => driverName = doc["name"] ?? "Driver");
    }
  }

  Future<void> _detectLocationAndTrucks() async {
    final loc = await _locationService.getLocationData();
    if (loc == null || !mounted) return;

    setState(() {
      _locationData = loc;
      currentLatLng = LatLng(
        (loc["latitude"] as num).toDouble(),
        (loc["longitude"] as num).toDouble(),
      );
    });
    await _loadTrucks(loc);
  }

  Future<void> _loadTrucks(Map<String, dynamic> loc) async {
    final city = (loc["city"] as String?)?.trim() ?? "";
    final state = (loc["state"] as String?)?.trim() ?? "";

    var snap = await FirebaseFirestore.instance
        .collection("trucks")
        .where("city", isEqualTo: city)
        .where("shiftStarted", isEqualTo: false)
        .get();

    if (snap.docs.isEmpty && state.isNotEmpty) {
      snap = await FirebaseFirestore.instance
          .collection("trucks")
          .where("state", isEqualTo: state)
          .where("shiftStarted", isEqualTo: false)
          .get();
    }

    if (snap.docs.isEmpty) {
      snap = await FirebaseFirestore.instance
          .collection("trucks")
          .where("shiftStarted", isEqualTo: false)
          .get();
    }

    if (mounted) setState(() => trucks = snap.docs);
  }

  void _subscribeStats() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _statsSub = FirebaseFirestore.instance
        .collection("driver_stats")
        .doc(uid)
        .snapshots()
        .listen((doc) async {
      if (!doc.exists || !mounted) return;
      final c = (doc["completed"] as num?)?.toInt() ?? 0;
      final a = (doc["accepted"] as num?)?.toInt() ?? 0;
      final r = (doc["rejected"] as num?)?.toInt() ?? 0;
      final rank = await _calcRank(uid);
      if (mounted) {
        setState(() {
          completed = c;
          accepted = a;
          rejected = r;
          stateRank = rank;
        });
      }
    });
  }

  Future<int> _calcRank(String uid) async {
    final snap = await FirebaseFirestore.instance
        .collection("driver_stats")
        .orderBy("completed", descending: true)
        .get();
    for (int i = 0; i < snap.docs.length; i++) {
      if (snap.docs[i].id == uid) return i + 1;
    }
    return snap.docs.length + 1;
  }

  Future<void> _startShift() async {
    if (selectedTruckId == null) {
      _showCustomDialog(
        title: "Action Required",
        message: "Please select a disposal vehicle to begin your assignment.",
        isError: true,
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final driverDoc =
        await FirebaseFirestore.instance.collection("users").doc(uid).get();
    final locData = await _locationService.getLocationData();

    await FirebaseFirestore.instance
        .collection("trucks")
        .doc(selectedTruckId)
        .update({
      "driverId": uid,
      "driverName": driverDoc["name"],
      "shiftStarted": true,
      "zone": locData?["zone"],
      "ward": locData?["ward"],
      "latitude": locData?["latitude"],
      "longitude": locData?["longitude"],
      "lastUpdated": FieldValue.serverTimestamp(),
    });

    _locationService.startLiveTracking(selectedTruckId!);
    setState(() {
      shiftStarted = true;
      activeTruckId = selectedTruckId;
    });

    _showCustomDialog(
      title: "Operation Active",
      message: "Shift started successfully. Real-time telemetry is now active.",
    );
  }

  Future<void> _endShift() async {
    if (activeTruckId == null) return;

    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Terminate Shift",
            style: TextStyle(color: _textPrimary)),
        content: const Text("Confirm session termination and stop tracking?",
            style: TextStyle(color: _textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text("CANCEL", style: TextStyle(color: _textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("END SHIFT", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (shouldEnd != true) return;

    _locationService.stopLiveTracking();
    await FirebaseFirestore.instance
        .collection("trucks")
        .doc(activeTruckId)
        .update({
      "driverId": null,
      "driverName": null,
      "shiftStarted": false,
      "latitude": null,
      "longitude": null,
      "zone": null,
      "ward": null,
      "lastUpdated": FieldValue.serverTimestamp(),
    });

    setState(() {
      shiftStarted = false;
      activeTruckId = null;
      selectedTruckId = null;
    });

    if (_locationData != null) _loadTrucks(_locationData!);
    _showCustomDialog(
      title: "Session Terminated",
      message: "Shift concluded and systems deactivated.",
    );
  }

  Future<void> _logout() async {
    if (shiftStarted) {
      final shouldEnd = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Active Shift", style: TextStyle(color: _textPrimary)),
          content: const Text("You have an active shift. Please end it before logging out.",
              style: TextStyle(color: _textSecondary)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("CANCEL", style: TextStyle(color: _textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _error),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("END SHIFT & LOGOUT", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (shouldEnd == true) {
        // We end the shift without showing another dialog (refactor needed if _endShift prompts again)
        // For simplicity, let's call the signOut logic if confirmed.
        await _performLogout(endShift: true);
      }
    } else {
      await _performLogout(endShift: false);
    }
  }

  Future<void> _performLogout({required bool endShift}) async {
    if (endShift && activeTruckId != null) {
      _locationService.stopLiveTracking();
      await FirebaseFirestore.instance
          .collection("trucks")
          .doc(activeTruckId)
          .update({
        "driverId": null,
        "driverName": null,
        "shiftStarted": false,
        "latitude": null,
        "longitude": null,
        "zone": null,
        "ward": null,
        "lastUpdated": FieldValue.serverTimestamp(),
      });
    }
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, "/login", (route) => false);
    }
  }

  void _showCustomDialog({
    required String title,
    required String message,
    bool isError = false,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: TextStyle(color: isError ? _error : _accent, fontSize: 18)),
        content: Text(message, style: const TextStyle(color: _textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("OK", style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: RefreshIndicator(
        onRefresh: _detectLocationAndTrucks,
        color: _accent,
        backgroundColor: _surface,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildStatsGrid(),
              _buildRankSection(),
              _buildMapSection(),
              if (!shiftStarted) _buildTruckSelectionSection(),
              _buildActionButtons(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 60, 24, 24),
      decoration: const BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Command Center",
                    style: TextStyle(
                      color: _accent,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Hello, $driverName",
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              _buildHeaderActions(),
            ],
          ),
          const SizedBox(height: 20),
          _buildStatusBanner(),
        ],
      ),
    );
  }

  Widget _buildHeaderActions() {
    return Row(
      children: [
        _headerBadgeButton(
          Icons.assignment_turned_in_rounded,
          _pendingPickupCount(),
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DriverPickupScreen(truckId: activeTruckId),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _headerIconButton(
          Icons.history_rounded,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DriverPickupHistoryPage()),
          ),
        ),
        const SizedBox(width: 8),
        _headerIconButton(
          Icons.notifications_none_rounded,
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DriverNotifications()),
          ),
        ),
        const SizedBox(width: 8),
        _headerIconButton(
          Icons.logout_rounded,
          _logout,
          color: _error,
        ),
      ],
    );
  }

  Widget _headerIconButton(IconData icon, VoidCallback onTap, {Color? color}) {
    return Container(
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: IconButton(
        icon: Icon(icon, color: color ?? _textPrimary, size: 20),
        onPressed: onTap,
      ),
    );
  }

  Widget _headerBadgeButton(
    IconData icon,
    Stream<int> countStream,
    VoidCallback onTap, {
    Color? color,
  }) {
    return StreamBuilder<int>(
      stream: countStream,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            _headerIconButton(icon, onTap, color: color),
            if (count > 0)
              Positioned(
                right: 2,
                top: 2,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: _error,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: _surface, width: 1),
                  ),
                  constraints: const BoxConstraints(minWidth: 18),
                  child: Text(
                    count > 9 ? "9+" : "$count",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Stream<int> _pendingPickupCount() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return FirebaseFirestore.instance
        .collection("pickup_requests")
        .where("notifiedDriverId", isEqualTo: uid)
        .where("status", isEqualTo: "pending")
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Widget _buildStatusBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: shiftStarted ? _accent.withOpacity(0.1) : _bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: shiftStarted ? _accent.withOpacity(0.3) : _border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            shiftStarted ? Icons.sensors : Icons.sensors_off_rounded,
            color: shiftStarted ? _accent : _textSecondary,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            shiftStarted ? "SYSTEM ONLINE • TRACKING ACTIVE" : "SYSTEM STANDBY",
            style: TextStyle(
              color: shiftStarted ? _accent : _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Performance Overview",
            style: TextStyle(
              color: _textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statCard("Completed", completed.toString(), Icons.done_all_rounded,
                  _accent),
              const SizedBox(width: 12),
              _statCard("Accepted", accepted.toString(), Icons.handshake_outlined,
                  Colors.blue),
              const SizedBox(width: 12),
              _statCard("Rejected", rejected.toString(), Icons.close_rounded,
                  _error),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(
                color: _textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: _textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankSection() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_accentDim, _accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _accent.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.emoji_events_rounded,
                    color: Colors.white, size: 30),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Statewide Rank",
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "#$stateRank",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Icon(Icons.arrow_forward_ios_rounded,
              color: Colors.white54, size: 16),
        ],
      ),
    );
  }

  Widget _buildMapSection() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Current Deployment",
            style: TextStyle(
              color: _textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 250,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _border),
              color: _surface,
            ),
            clipBehavior: Clip.antiAlias,
            child: currentLatLng == null
                ? const Center(
                    child: CircularProgressIndicator(color: _accent))
                : Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: currentLatLng!,
                          initialZoom: 15,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                "https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png",
                            subdomains: const ['a', 'b', 'c', 'd'],
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: currentLatLng!,
                                width: 50,
                                height: 50,
                                child: _buildDriverMarker(),
                              ),
                            ],
                          ),
                        ],
                      ),
                      _buildLocationOverlay(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverMarker() {
    return Container(
      decoration: BoxDecoration(
        color: _accent.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          color: _accent,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: _accent.withOpacity(0.5),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: const Icon(Icons.local_shipping, color: _bg, size: 18),
      ),
    );
  }

  Widget _buildLocationOverlay() {
    return Positioned(
      bottom: 16,
      left: 16,
      right: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: _bg.withOpacity(0.9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            const Icon(Icons.location_on_rounded, color: _accent, size: 16),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _locationData?["address"] ?? "Detecting telemetry...",
                style: const TextStyle(color: _textPrimary, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                if (currentLatLng != null) {
                  _mapController.move(currentLatLng!, 15);
                }
              },
              child: const Icon(Icons.my_location_rounded,
                  color: _accent, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTruckSelectionSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Deployment Vehicle",
            style: TextStyle(
              color: _textSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border),
            ),
            child: DropdownButtonFormField<String>(
              value: selectedTruckId,
              dropdownColor: _surface,
              style: const TextStyle(color: _textPrimary),
              decoration: const InputDecoration(
                border: InputBorder.none,
                prefixIcon: Icon(Icons.local_shipping_outlined, color: _accent),
              ),
              hint: const Text("Select Truck",
                  style: TextStyle(color: _textSecondary)),
              items: trucks.map((t) {
                final d = t.data() as Map<String, dynamic>;
                return DropdownMenuItem(
                  value: t.id,
                  child: Text(d["truckNumber"] ?? t.id),
                );
              }).toList(),
              onChanged: (val) => setState(() => selectedTruckId = val),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 60,
            child: ElevatedButton(
              onPressed: shiftStarted ? _endShift : _startShift,
              style: ElevatedButton.styleFrom(
                backgroundColor: shiftStarted ? _error : _accent,
                foregroundColor: shiftStarted ? Colors.white : _bg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(shiftStarted
                      ? Icons.power_settings_new_rounded
                      : Icons.play_arrow_rounded),
                  const SizedBox(width: 12),
                  Text(
                    shiftStarted ? "TERMINATE SHIFT" : "INITIALIZE SHIFT",
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


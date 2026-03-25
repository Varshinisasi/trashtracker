import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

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
const _info = Color(0xFF388BFD);

class DriverPickupScreen extends StatelessWidget {
  final String? truckId;
  const DriverPickupScreen({super.key, this.truckId});

  Future<void> _navigate(double lat, double lng) async {
    final url =
        "https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _accept(
    BuildContext context,
    String requestId,
    Map<String, dynamic> data,
  ) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final batch = FirebaseFirestore.instance.batch();

    final driverDoc = await FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .get();
    final driverName = driverDoc["name"] ?? "Driver";

    String? actualTruckId = truckId;
    if (actualTruckId == null) {
      final truckQuery = await FirebaseFirestore.instance
          .collection("trucks")
          .where("driverId", isEqualTo: uid)
          .where("shiftStarted", isEqualTo: true)
          .limit(1)
          .get();
      if (truckQuery.docs.isNotEmpty) {
        actualTruckId = truckQuery.docs.first.id;
      }
    }

    final taskId =
        FirebaseFirestore.instance.collection("pickup_tasks").doc().id;

    batch.set(
      FirebaseFirestore.instance.collection("pickup_tasks").doc(taskId),
      {
        "taskId": taskId,
        "binId": data["binId"],
        "driverId": uid,
        "driverName": driverName,
        "truckId": actualTruckId,
        "status": "assigned",
        "assignedAt": FieldValue.serverTimestamp(),
        "binLocation": {
          "latitude": data["latitude"],
          "longitude": data["longitude"],
          "address": data["address"],
          "ward": data["ward"],
          "zone": data["zone"],
        },
        "pickupRequestId": requestId,
      },
    );

    batch.update(
      FirebaseFirestore.instance.collection("pickup_requests").doc(requestId),
      {
        "status": "assigned",
        "assignedDriver": uid,
        "assignedDriverName": driverName,
        "taskId": taskId,
        "acceptedAt": FieldValue.serverTimestamp(),
      },
    );

    if (actualTruckId != null) {
      batch.update(
        FirebaseFirestore.instance.collection("trucks").doc(actualTruckId),
        {
          "currentTaskId": taskId,
          "status": "on_pickup",
          "destinationLat": data["latitude"],
          "destinationLng": data["longitude"],
        },
      );
    }

    batch.set(
      FirebaseFirestore.instance.collection("driver_stats").doc(uid),
      {"accepted": FieldValue.increment(1)},
      SetOptions(merge: true),
    );

    await batch.commit();

    final ward = data["ward"] ?? "";
    final officerSnap = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "officer")
        .where("ward", isEqualTo: ward)
        .limit(1)
        .get();

    if (officerSnap.docs.isNotEmpty) {
      await FirebaseFirestore.instance.collection("officer_notifications").add({
        "officerId": officerSnap.docs.first.id,
        "title": "🚛 Pickup Assigned",
        "body": "Driver $driverName assigned to Bin ${data["binId"]}",
        "binId": data["binId"],
        "taskId": taskId,
        "driverName": driverName,
        "truckId": actualTruckId,
        "ward": ward,
        "timestamp": FieldValue.serverTimestamp(),
        "read": false,
        "type": "pickup_assigned",
      });
    }

    if (context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DriverActiveTaskScreen(
            taskId: taskId,
            binId: data["binId"],
            binLocation: LatLng(
              (data["latitude"] as num).toDouble(),
              (data["longitude"] as num).toDouble(),
            ),
            address: data["address"],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text("Pickup Requests",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _surface,
        foregroundColor: _textPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("pickup_requests")
            .where("status", isEqualTo: "pending")
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: _accent));
          }

          final docs = snapshot.data!.docs
              .where(
                (d) => !List<String>.from(
                  d["rejectedDrivers"] ?? [],
                ).contains(uid),
              )
              .toList();

          if (docs.isEmpty) {
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              return _buildRequestCard(context, doc.id, data);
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
            child: const Icon(Icons.inventory_2_outlined,
                size: 40, color: _textSecondary),
          ),
          const SizedBox(height: 16),
          const Text(
            "All Clear",
            style: TextStyle(
                color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            "No pending pickup requests\nin your current deployment zone.",
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(
      BuildContext context, String requestId, Map<String, dynamic> data) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _chip(data["binId"] ?? "Bin", _accent),
                const Spacer(),
                const Icon(Icons.access_time_rounded,
                    color: _textSecondary, size: 14),
                const SizedBox(width: 4),
                const Text("Just now",
                    style: TextStyle(color: _textSecondary, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _border),
                  ),
                  child:
                      const Icon(Icons.location_on_rounded, color: _accent, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data["address"] ?? "Unknown Location",
                        style: const TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Ward: ${data["ward"] ?? "–"}  •  Zone: ${data["zone"] ?? "–"}",
                        style: const TextStyle(color: _textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _actionButton(
                    onPressed: () => _accept(context, requestId, data),
                    icon: Icons.check_circle_outline_rounded,
                    label: "Accept",
                    color: _accent,
                    isOutline: false,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _actionButton(
                    onPressed: () => _showRejectDialog(context, requestId, data),
                    icon: Icons.close_rounded,
                    label: "Decline",
                    color: _error,
                    isOutline: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required Color color,
    required bool isOutline,
  }) {
    return SizedBox(
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        style: ElevatedButton.styleFrom(
          backgroundColor: isOutline ? Colors.transparent : color,
          foregroundColor: isOutline ? color : _bg,
          elevation: 0,
          side: isOutline ? BorderSide(color: color.withOpacity(0.5)) : null,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Future<void> _showRejectDialog(
    BuildContext context,
    String requestId,
    Map<String, dynamic> data,
  ) async {
    String? selectedReason;
    const reasons = [
      "Truck Capacity Reached",
      "Route Optimization Required",
      "Vehicle Under Maintenance",
      "Processing Active Assignment",
      "Other",
    ];

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text("Decline Request",
              style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Specify reason for declination:",
                  style: TextStyle(color: _textSecondary, fontSize: 14)),
              const SizedBox(height: 16),
              ...reasons.map(
                (r) => Theme(
                  data: ThemeData.dark(),
                  child: RadioListTile<String>(
                    value: r,
                    groupValue: selectedReason,
                    activeColor: _error,
                    title: Text(r,
                        style: const TextStyle(color: _textPrimary, fontSize: 13)),
                    dense: true,
                    onChanged: (v) => setS(() => selectedReason = v),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child:
                  const Text("CANCEL", style: TextStyle(color: _textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _error,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: selectedReason == null
                  ? null
                  : () => Navigator.pop(ctx, selectedReason),
              child: const Text("CONFIRM"),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      await _reject(context, requestId, data, result);
    }
  }

  Future<void> _reject(
    BuildContext context,
    String requestId,
    Map<String, dynamic> data,
    String reason,
  ) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .update({
      "rejectedDrivers": FieldValue.arrayUnion([uid]),
      "rejectionReasons.$uid": reason,
    });

    await FirebaseFirestore.instance.collection("driver_stats").doc(uid).set({
      "rejected": FieldValue.increment(1),
    }, SetOptions(merge: true));

    final zone = data["zone"] ?? "";
    final rejectedList = List<String>.from(data["rejectedDrivers"] ?? [])
      ..add(uid);

    final driversSnap = await FirebaseFirestore.instance
        .collection("trucks")
        .where("zone", isEqualTo: zone)
        .where("shiftStarted", isEqualTo: true)
        .get();

    for (final truck in driversSnap.docs) {
      final dId = truck["driverId"];
      if (dId != null && !rejectedList.contains(dId)) {
        await FirebaseFirestore.instance
            .collection("driver_notifications")
            .add({
          "driverId": dId,
          "title": "New Bin Pickup Request",
          "body": "Bin ${data["binId"]} needs pickup at ${data["address"]}",
          "requestId": requestId,
          "binId": data["binId"],
          "address": data["address"],
          "zone": zone,
          "ward": data["ward"],
          "latitude": data["latitude"],
          "longitude": data["longitude"],
          "timestamp": FieldValue.serverTimestamp(),
          "read": false,
        });
        break;
      }
    }
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class DriverActiveTaskScreen extends StatefulWidget {
  final String taskId;
  final String binId;
  final LatLng binLocation;
  final String address;

  const DriverActiveTaskScreen({
    super.key,
    required this.taskId,
    required this.binId,
    required this.binLocation,
    required this.address,
  });

  @override
  State<DriverActiveTaskScreen> createState() => _DriverActiveTaskScreenState();
}

class _DriverActiveTaskScreenState extends State<DriverActiveTaskScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _markAsInProgress();
  }

  Future<void> _markAsInProgress() async {
    await FirebaseFirestore.instance
        .collection("pickup_tasks")
        .doc(widget.taskId)
        .update({
      "status": "in_progress",
      "startedAt": FieldValue.serverTimestamp(),
    });
  }

  Future<void> _navigateToBin() async {
    final url =
        "https://www.google.com/maps/dir/?api=1&destination=${widget.binLocation.latitude},${widget.binLocation.longitude}&travelmode=driving";
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _markAsCleared() async {
    setState(() => _isLoading = true);

    final uid = FirebaseAuth.instance.currentUser!.uid;
    final batch = FirebaseFirestore.instance.batch();

    try {
      batch.update(
        FirebaseFirestore.instance
            .collection("pickup_tasks")
            .doc(widget.taskId),
        {"status": "completed", "completedAt": FieldValue.serverTimestamp()},
      );

      final truckQuery = await FirebaseFirestore.instance
          .collection("trucks")
          .where("driverId", isEqualTo: uid)
          .where("shiftStarted", isEqualTo: true)
          .limit(1)
          .get();

      if (truckQuery.docs.isNotEmpty) {
        final truckId = truckQuery.docs.first.id;
        batch.update(
          FirebaseFirestore.instance.collection("trucks").doc(truckId),
          {
            "currentTaskId": null,
            "status": "idle",
            "destinationLat": null,
            "destinationLng": null,
          },
        );
      }

      batch.set(
        FirebaseFirestore.instance.collection("driver_stats").doc(uid),
        {"completed": FieldValue.increment(1)},
        SetOptions(merge: true),
      );

      await batch.commit();

      final taskDoc = await FirebaseFirestore.instance
          .collection("pickup_tasks")
          .doc(widget.taskId)
          .get();
      final taskData = taskDoc.data() as Map<String, dynamic>;
      final ward = taskData["binLocation"]?["ward"] ?? "";

      final officerSnap = await FirebaseFirestore.instance
          .collection("users")
          .where("role", isEqualTo: "officer")
          .where("ward", isEqualTo: ward)
          .limit(1)
          .get();

      if (officerSnap.docs.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection("officer_notifications")
            .add({
          "officerId": officerSnap.docs.first.id,
          "title": "✅ Bin Cleared",
          "body": "Bin ${widget.binId} has been cleared",
          "binId": widget.binId,
          "taskId": widget.taskId,
          "timestamp": FieldValue.serverTimestamp(),
          "read": false,
          "type": "bin_cleared",
        });
      }

      if (mounted) {
        _showSuccessDialog();
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog(e.toString());
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Column(
          children: [
            Icon(Icons.check_circle_rounded, color: _accent, size: 48),
            SizedBox(height: 16),
            Text("Operation Complete",
                style: TextStyle(color: _textPrimary, fontSize: 18)),
          ],
        ),
        content: const Text("Bin deployment has been marked as cleared.",
            textAlign: TextAlign.center,
            style: TextStyle(color: _textSecondary, fontSize: 14)),
        actions: [
          Center(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: _bg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.popUntil(context, (route) => route.isFirst);
              },
              child: const Text("RETURN TO DASHBOARD",
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _showErrorDialog(String error) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text("Error", style: TextStyle(color: _error)),
        content: Text(error, style: const TextStyle(color: _textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("OK", style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text("Active Deployment",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: _surface,
        foregroundColor: _textPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusHeader(),
            const SizedBox(height: 30),
            _buildLocationCard(),
            const SizedBox(height: 40),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: _info.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _info.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: _info,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                "MISSION IN PROGRESS",
                style: TextStyle(
                    color: _info,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          "Waste Collection Required",
          style: TextStyle(
              color: _textPrimary, fontSize: 28, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }

  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _border),
                ),
                child: const Icon(Icons.delete_sweep_rounded,
                    color: _accent, size: 24),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Bin ID: ${widget.binId}",
                      style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text("Pickup Point",
                        style: TextStyle(color: _textSecondary, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(color: _border, height: 1),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_rounded, color: _accent, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.address,
                  style: const TextStyle(
                      color: _textPrimary, fontSize: 14, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      children: [
        _largeButton(
          onPressed: _navigateToBin,
          icon: Icons.navigation_rounded,
          label: "LAUNCH NAVIGATION",
          color: _accent,
          textColor: _bg,
        ),
        const SizedBox(height: 16),
        _largeButton(
          onPressed: _isLoading ? null : _markAsCleared,
          icon: _isLoading ? null : Icons.check_circle_rounded,
          label: _isLoading ? "PROCESSING..." : "CONFIRM CLEARANCE",
          color: _surface,
          textColor: _accent,
          hasBorder: true,
          isLoading: _isLoading,
        ),
      ],
    );
  }

  Widget _largeButton({
    required VoidCallback? onPressed,
    IconData? icon,
    required String label,
    required Color color,
    required Color textColor,
    bool hasBorder = false,
    bool isLoading = false,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: hasBorder ? BorderSide(color: _accent.withOpacity(0.5)) : BorderSide.none),
        ),
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: _accent))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 12),
                  ],
                  Text(label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          letterSpacing: 1)),
                ],
              ),
      ),
    );
  }
}

// lib/services/bin_monitor_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class BinMonitorService {
  static const int BIN_THRESHOLD = 80; // Trigger at 80% full

  /// Call this function periodically or whenever bin levels update
  static Future<void> checkBinLevels() async {
    final snapshot = await FirebaseFirestore.instance
        .collection("bins")
        .where("needsPickup", isEqualTo: false)
        .get();

    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subBins = data["subBins"] as Map<String, dynamic>? ?? {};

      // Check if any sub-bin exceeds threshold
      bool needsPickup = false;
      String fullCategory = "";
      int maxLevel = 0;

      subBins.forEach((key, value) {
        final level = (value["level"] as num?)?.toInt() ?? 0;
        if (level >= BIN_THRESHOLD) {
          needsPickup = true;
          if (level > maxLevel) {
            maxLevel = level;
            fullCategory = key;
          }
        }
      });

      if (needsPickup && !(data["pickupRequested"] ?? false)) {
        await _createPickupRequest(doc.id, data, fullCategory, maxLevel);
      }
    }
  }

  static Future<void> _createPickupRequest(
    String binId,
    Map<String, dynamic> binData,
    String category,
    int level,
  ) async {
    final requestId = FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc()
        .id;

    // Create pickup request
    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .set({
          "binId": binId,
          "address": binData["address"] ?? "",
          "latitude": binData["latitude"] ?? 0.0,
          "longitude": binData["longitude"] ?? 0.0,
          "ward": binData["ward"] ?? "",
          "zone": binData["zone"] ?? "",
          "category": category,
          "fillLevel": level,
          "status": "pending",
          "rejectedDrivers": [],
          "rejectionReasons": {},
          "createdAt": FieldValue.serverTimestamp(),
          "expiresAt": Timestamp.fromDate(
            DateTime.now().add(const Duration(hours: 2)),
          ),
        });

    // Mark bin as having a pickup requested
    await FirebaseFirestore.instance.collection("bins").doc(binId).update({
      "pickupRequested": true,
      "pickupRequestId": requestId,
      "needsPickup": true,
      "lastPickupRequest": FieldValue.serverTimestamp(),
    });

    // Notify available drivers in the same zone
    await _notifyDriversInZone(binData["zone"] ?? "", requestId, binData);

    // Notify officer of this zone
    await _notifyOfficer(
      binData["zone"] ?? "",
      binData["ward"] ?? "",
      requestId,
      binId,
    );
  }

  static Future<void> _notifyDriversInZone(
    String zone,
    String requestId,
    Map<String, dynamic> binData,
  ) async {
    final drivers = await FirebaseFirestore.instance
        .collection("trucks")
        .where("zone", isEqualTo: zone)
        .where("shiftStarted", isEqualTo: true)
        .get();

    for (final truck in drivers.docs) {
      final driverId = truck["driverId"];
      if (driverId != null) {
        await FirebaseFirestore.instance.collection("driver_notifications").add(
          {
            "driverId": driverId,
            "title": "🚛 New Bin Pickup Request",
            "body":
                "Bin ${binData["binId"]} needs pickup at ${binData["address"]}",
            "requestId": requestId,
            "binId": binData["binId"],
            "address": binData["address"],
            "zone": zone,
            "ward": binData["ward"],
            "latitude": binData["latitude"],
            "longitude": binData["longitude"],
            "timestamp": FieldValue.serverTimestamp(),
            "read": false,
            "type": "pickup_request",
          },
        );
      }
    }
  }

  static Future<void> _notifyOfficer(
    String zone,
    String ward,
    String requestId,
    String binId,
  ) async {
    // Try to find officer by zone first, if none, try by ward/area
    final officersByZone = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "officer")
        .where("zone", isEqualTo: zone)
        .get();

    final officersByWard = await FirebaseFirestore.instance
        .collection("users")
        .where("role", isEqualTo: "officer")
        .where("area", isEqualTo: ward)
        .get();

    final officerDocs = {...officersByZone.docs, ...officersByWard.docs};

    for (final officer in officerDocs) {
      await FirebaseFirestore.instance.collection("officer_notifications").add({
        "officerId": officer.id,
        "title": "🚮 Bin Full Alert",
        "body": "Bin $binId in Ward $ward needs pickup",
        "binId": binId,
        "requestId": requestId,
        "zone": zone,
        "ward": ward,
        "timestamp": FieldValue.serverTimestamp(),
        "read": false,
        "status": "pending",
      });
    }
  }
}

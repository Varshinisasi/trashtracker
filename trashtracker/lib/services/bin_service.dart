// lib/services/bin_monitor_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'pickup_assignment_service.dart';

class BinMonitorService {
  static const int BIN_THRESHOLD = 80; // Trigger when the bin is almost full/full

  /// Call this function periodically or whenever bin levels update
  static Future<void> checkBinLevels() async {
    final snapshot =
        await FirebaseFirestore.instance.collection("bins").get();

    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final subBins = data["subBins"] as Map<String, dynamic>? ?? {};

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
      } else if (needsPickup && (data["pickupRequested"] ?? false)) {
        final pickupRequestId = data["pickupRequestId"] as String?;
        if (pickupRequestId != null) {
          final requestDoc = await FirebaseFirestore.instance
              .collection("pickup_requests")
              .doc(pickupRequestId)
              .get();

          final requestData = requestDoc.data() as Map<String, dynamic>?;
          if (requestDoc.exists &&
              requestData != null &&
              (requestData["status"] ?? "") == "pending" &&
              requestData["notifiedDriverId"] == null) {
            await assignToNextDriver(pickupRequestId);
          }
        }
      } else if (!needsPickup && (data["pickupRequested"] ?? false)) {
        await FirebaseFirestore.instance.collection("bins").doc(doc.id).update({
          "needsPickup": false,
          "pickupRequested": false,
          "pickupRequestId": null,
        });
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
          "notifiedDriverId": null,
          "rejectedDrivers": [],
          "rejectionReasons": {},
          "createdAt": FieldValue.serverTimestamp(),
          "expiresAt": Timestamp.fromDate(
            DateTime.now().add(const Duration(hours: 2)),
          ),
        });

    await FirebaseFirestore.instance.collection("bins").doc(binId).update({
      "pickupRequested": true,
      "pickupRequestId": requestId,
      "needsPickup": true,
      "lastPickupRequest": FieldValue.serverTimestamp(),
    });

    await _notifyOfficer(
      binData["zone"] ?? "",
      binData["ward"] ?? "",
      requestId,
      binId,
      level,
    );
    await assignToNextDriver(requestId);
  }

  static Future<void> _notifyOfficer(
    String zone,
    String ward,
    String requestId,
    String binId,
    int level,
  ) async {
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
    final alertLevel = _alertLevelForFill(level);

    for (final officer in officerDocs) {
      await FirebaseFirestore.instance.collection("officer_notifications").add({
        "officerId": officer.id,
        "title": "Bin $alertLevel Alert",
        "body": "Bin $binId in Ward $ward is $alertLevel at ${level}%",
        "binId": binId,
        "requestId": requestId,
        "zone": zone,
        "ward": ward,
        "fillLevel": level,
        "alertLevel": alertLevel,
        "type": "bin_level",
        "timestamp": FieldValue.serverTimestamp(),
        "read": false,
        "status": "pending",
      });
    }
  }

  static String _alertLevelForFill(int level) {
    if (level > 95) return "Overflow";
    return "Full";
  }
}

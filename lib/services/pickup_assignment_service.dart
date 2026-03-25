import 'package:cloud_firestore/cloud_firestore.dart';

/// This service handles assigning rejected pickup requests to the next available driver
Future<void> assignToNextDriver(String requestId) async {
  final requestDoc = await FirebaseFirestore.instance
      .collection("pickup_requests")
      .doc(requestId)
      .get();

  if (!requestDoc.exists) return;

  final requestData = requestDoc.data() as Map<String, dynamic>;
  final zone = requestData["zone"] ?? "";
  final rejectedDrivers = List<String>.from(
    requestData["rejectedDrivers"] ?? [],
  );

  // Find all active drivers in the same zone who haven't rejected this request
  final driversSnap = await FirebaseFirestore.instance
      .collection("trucks")
      .where("zone", isEqualTo: zone)
      .where("shiftStarted", isEqualTo: true)
      .get();

  String? nextDriverId;

  for (final truck in driversSnap.docs) {
    final driverId = truck["driverId"] as String?;
    if (driverId != null && !rejectedDrivers.contains(driverId)) {
      nextDriverId = driverId;
      break;
    }
  }

  if (nextDriverId != null) {
    // Send notification to the next driver
    await FirebaseFirestore.instance.collection("driver_notifications").add({
      "driverId": nextDriverId,
      "title": "New Bin Pickup Request",
      "body":
          "Bin ${requestData["binId"]} needs pickup at ${requestData["address"]}",
      "requestId": requestId,
      "binId": requestData["binId"],
      "address": requestData["address"],
      "zone": zone,
      "ward": requestData["ward"],
      "latitude": requestData["latitude"],
      "longitude": requestData["longitude"],
      "timestamp": FieldValue.serverTimestamp(),
      "read": false,
    });
  } else {
    // No drivers available - mark request as expired
    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .update({"status": "expired"});
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math';

/// This service assigns pickup requests to the nearest active driver.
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
  final requestLat = (requestData["latitude"] as num?)?.toDouble();
  final requestLng = (requestData["longitude"] as num?)?.toDouble();

  if (requestLat == null || requestLng == null) {
    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .update({"status": "expired"});
    return;
  }

  final driversSnap = await FirebaseFirestore.instance
      .collection("trucks")
      .where("shiftStarted", isEqualTo: true)
      .get();

  final candidates = <MapEntry<String, double>>[];

  for (final truck in driversSnap.docs) {
    final driverId = truck["driverId"] as String?;
    final driverLat = (truck["latitude"] as num?)?.toDouble();
    final driverLng = (truck["longitude"] as num?)?.toDouble();

    if (driverId == null || rejectedDrivers.contains(driverId)) {
      continue;
    }

    if (driverLat == null || driverLng == null) {
      continue;
    }

    candidates.add(
      MapEntry(
        driverId,
        _distanceMeters(requestLat, requestLng, driverLat, driverLng),
      ),
    );
  }

  candidates.sort((a, b) => a.value.compareTo(b.value));

  final nextDriverId =
      candidates.isNotEmpty ? candidates.first.key : null;

  if (nextDriverId != null) {
    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .update({
          "notifiedDriverId": nextDriverId,
          "notifiedAt": FieldValue.serverTimestamp(),
        });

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
      "type": "pickup_request",
    });
  } else {
    await FirebaseFirestore.instance
        .collection("pickup_requests")
        .doc(requestId)
        .update({"status": "expired"});
  }
}

double _distanceMeters(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const earthRadius = 6371000.0;
  final dLat = _degToRad(lat2 - lat1);
  final dLon = _degToRad(lon2 - lon1);
  final a = pow(sin(dLat / 2), 2) +
      cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * pow(sin(dLon / 2), 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c;
}

double _degToRad(double deg) => deg * pi / 180;

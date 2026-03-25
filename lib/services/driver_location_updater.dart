import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'location_service.dart';

class DriverLocationUpdater {
  final String truckId;
  final LocationService _locationService = LocationService();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  Timer? _timer;

  DriverLocationUpdater(this.truckId);

  void startUpdating({int intervalSeconds = 5}) {
    _timer = Timer.periodic(Duration(seconds: intervalSeconds), (_) async {
      final locationData = await _locationService.getLocationData();
      if (locationData != null) {
        await _db.collection("trucks").doc(truckId).update({
          "latitude": locationData["latitude"],
          "longitude": locationData["longitude"],
          "address": locationData["address"],
          "area": locationData["area"],
          "city": locationData["city"],
          "state": locationData["state"],
          "country": locationData["country"],
          "lastUpdated": FieldValue.serverTimestamp(),
        });
        print("DEBUG: Location updated for truck $truckId");
      }
    });
  }

  void stopUpdating() {
    _timer?.cancel();
  }
}

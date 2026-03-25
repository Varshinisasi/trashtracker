import 'package:geolocator/geolocator.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

class LocationService {
  StreamSubscription<Position>? _positionStream;
  Future<Map<String, dynamic>> getLocationFromAddress(String address) async {
    try {
      final encoded = Uri.encodeComponent(address);
      final url =
          "https://nominatim.openstreetmap.org/search?q=$encoded&format=json&addressdetails=1&limit=1";

      final response = await http.get(
        Uri.parse(url),
        headers: {"User-Agent": "waste-management-app"},
      );

      final data = jsonDecode(response.body) as List<dynamic>;
      if (data.isEmpty) throw "Address not found";

      final firstResult = data[0];
      final lat = double.tryParse(firstResult['lat'] ?? '0') ?? 0.0;
      final lon = double.tryParse(firstResult['lon'] ?? '0') ?? 0.0;

      final addr = firstResult['address'] ?? {};

      return {
        "latitude": lat,
        "longitude": lon,
        "ward":
            addr['ward'] ??
            addr['suburb'] ??
            addr['neighbourhood'] ??
            firstResult['display_name']?.split(',').first ??
            "Unknown Ward",
        "zone":
            addr['city_district'] ??
            addr['district'] ??
            addr['county'] ??
            "Unknown Zone",
        "city": addr['city'] ?? addr['town'] ?? addr['village'] ?? "",
        "state": addr['state'] ?? "",
        "country": addr['country'] ?? "",
        "pincode": addr['postcode'] ?? "",
      };
    } catch (e) {
      print("FORWARD GEOCODE ERROR: $e");
      return {
        "latitude": 0.0,
        "longitude": 0.0,
        "ward": "Unknown",
        "zone": "Unknown",
        "city": "",
        "state": "",
        "country": "",
        "pincode": "",
      };
    }
  }

  /// Get current location and extract address details
  Future<Map<String, dynamic>?> getLocationData() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) return null;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      return await _getLocationWithGeocoding(
        position.latitude,
        position.longitude,
      );
    } catch (e) {
      print("LOCATION ERROR: $e");
      return null;
    }
  }

  void startLiveTracking(String truckId) {
    _positionStream?.cancel();
    _positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen((Position position) {
          FirebaseFirestore.instance.collection("trucks").doc(truckId).update({
            "latitude": position.latitude,
            "longitude": position.longitude,
            "lastUpdated": FieldValue.serverTimestamp(),
          });
        });
  }

  void stopLiveTracking() {
    _positionStream?.cancel();
    _positionStream = null;
  }

  /// Reverse geocode latitude & longitude using OpenStreetMap Nominatim
  Future<Map<String, dynamic>> _getLocationWithGeocoding(
    double latitude,
    double longitude,
  ) async {
    try {
      final url =
          "https://nominatim.openstreetmap.org/reverse?lat=$latitude&lon=$longitude&format=json&addressdetails=1";

      final response = await http.get(
        Uri.parse(url),
        headers: {"User-Agent": "waste-management-app"},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final addressData = data["address"] ?? {};

        // Convert all keys to lowercase for safe extraction
        final lowerCaseAddress = <String, dynamic>{};
        addressData.forEach((key, value) {
          lowerCaseAddress[key.toString().toLowerCase()] = value;
        });

        // Text-based extraction: try multiple fields for each required property
        String ward =
            lowerCaseAddress['ward'] ??
            lowerCaseAddress['suburb'] ??
            lowerCaseAddress['neighbourhood'] ??
            "Unknown Ward";

        String zone =
            lowerCaseAddress['city_district'] ??
            lowerCaseAddress['district'] ??
            lowerCaseAddress['county'] ??
            "Unknown Zone";

        String city =
            lowerCaseAddress['city'] ??
            lowerCaseAddress['town'] ??
            lowerCaseAddress['village'] ??
            "";

        String state = lowerCaseAddress['state'] ?? "";
        String country = lowerCaseAddress['country'] ?? "";
        String pincode = lowerCaseAddress['postcode'] ?? "";

        String address = data["display_name"] ?? "";

        return {
          "latitude": latitude,
          "longitude": longitude,
          "ward": ward,
          "zone": zone,
          "city": city,
          "state": state,
          "country": country,
          "pincode": pincode,
          "area": ward != "Unknown Ward" ? ward : (zone != "Unknown Zone" ? zone : city),
          "address": address,
        };
      }
    } catch (e) {
      print("REVERSE GEOCODE ERROR: $e");
    }

    // Fallback if reverse geocoding fails
    return {
      "latitude": latitude,
      "longitude": longitude,
      "ward": "Unknown",
      "zone": "Unknown",
      "city": "",
      "state": "",
      "country": "",
      "pincode": "",
    };
  }

  /// Save location data to Firestore (bins collection)
  Future<void> saveBinLocation(Map<String, dynamic> locationData) async {
    try {
      final binId = DateTime.now().millisecondsSinceEpoch.toString();
      await FirebaseFirestore.instance.collection("bins").doc(binId).set({
        "binId": binId,
        "latitude": locationData["latitude"],
        "longitude": locationData["longitude"],
        "ward": locationData["ward"],
        "zone": locationData["zone"],
        "city": locationData["city"],
        "state": locationData["state"],
        "country": locationData["country"],
        "pincode": locationData["pincode"],
        "lastUpdated": FieldValue.serverTimestamp(),
      });
      print("Bin location saved successfully: $binId");
    } catch (e) {
      print("FIRESTORE SAVE ERROR: $e");
    }
  }
}

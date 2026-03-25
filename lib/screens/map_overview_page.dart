import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MapOverviewPage extends StatelessWidget {
  const MapOverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Area Map")),

      body: StreamBuilder(
        stream: FirebaseFirestore.instance.collection("trucks").snapshots(),

        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var docs = snapshot.data!.docs;

          List<Marker> markers = docs.map((doc) {
            return Marker(
              point: LatLng(doc["latitude"], doc["longitude"]),

              width: 40,
              height: 40,

              child: const Icon(
                Icons.local_shipping,
                color: Colors.green,
                size: 30,
              ),
            );
          }).toList();

          return FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(11.0168, 76.9558),
              initialZoom: 13,
            ),

            children: [
              TileLayer(
                urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
              ),

              MarkerLayer(markers: markers),
            ],
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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

class CreateTrucksTab extends StatefulWidget {
  const CreateTrucksTab({super.key});

  @override
  State<CreateTrucksTab> createState() => _CreateTrucksTabState();
}

class _CreateTrucksTabState extends State<CreateTrucksTab> {
  final _formKey = GlobalKey<FormState>();
  final truckController = TextEditingController();
  final stateController = TextEditingController();
  final districtController = TextEditingController();
  final cityController = TextEditingController();
  final zoneController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    truckController.dispose();
    stateController.dispose();
    districtController.dispose();
    cityController.dispose();
    zoneController.dispose();
    super.dispose();
  }

  Future<void> createTruck() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await FirebaseFirestore.instance.collection("trucks").add({
        "truckNumber": truckController.text.trim().toUpperCase(),
        "state": stateController.text.trim(),
        "district": districtController.text.trim(),
        "city": cityController.text.trim(),
        "zone": zoneController.text.trim(),
        "driverId": null,
        "driverName": null,
        "latitude": null,
        "longitude": null,
        "ward": null,
        "shiftStarted": false,
        "lastUpdated": null,
        "currentRequestId": null,
      });
      _formKey.currentState!.reset();
      [
        truckController,
        stateController,
        districtController,
        cityController,
        zoneController,
      ].forEach((c) => c.clear());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Logistic unit deployed successfully", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            backgroundColor: _success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Deployment failed: $e"), backgroundColor: _error, behavior: SnackBarBehavior.floating),
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: _border, width: 1.5),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 40, offset: const Offset(0, 20)),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.add_road_rounded, color: _accent, size: 28),
                    SizedBox(width: 16),
                    Text(
                      "Deploy New Unit",
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: _textPrimary, letterSpacing: -0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  "Register a new logistics unit into the active fleet database.",
                  style: TextStyle(color: _textSecondary, fontSize: 14),
                ),
                const SizedBox(height: 40),
                _inputField(truckController, "Unit Serial Number", Icons.tag_rounded, hint: "e.g. TN 37 AB 2045"),
                _inputField(stateController, "Operational State", Icons.map_rounded),
                _inputField(districtController, "District Command", Icons.location_city_rounded),
                _inputField(cityController, "Target City", Icons.location_on_rounded),
                _inputField(zoneController, "Sector / Zone", Icons.grid_view_rounded, hint: "e.g. North Sector"),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: _bg,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                    ),
                    onPressed: _loading ? null : createTruck,
                    child: _loading
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: _bg, strokeWidth: 3))
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Icon(Icons.rocket_launch_rounded, size: 20),
                              SizedBox(width: 12),
                              Text("INITIALIZE DEPLOYMENT"),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputField(TextEditingController controller, String label, IconData icon, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            style: const TextStyle(color: _textPrimary, fontSize: 15),
            decoration: InputDecoration(
              filled: true,
              fillColor: _bg,
              hintText: hint,
              hintStyle: TextStyle(color: _textSecondary.withOpacity(0.3)),
              prefixIcon: Icon(icon, color: _accent, size: 20),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _accent, width: 1.5)),
              errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _error)),
              errorStyle: const TextStyle(color: _error, fontSize: 11),
            ),
            validator: (v) => (v == null || v.trim().isEmpty) ? "$label required" : null,
          ),
        ],
      ),
    );
  }
}

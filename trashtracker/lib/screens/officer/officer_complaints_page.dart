import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);

class OfficerComplaintsPage extends StatefulWidget {
  const OfficerComplaintsPage({super.key});

  @override
  State<OfficerComplaintsPage> createState() => _OfficerComplaintsPageState();
}

class _OfficerComplaintsPageState extends State<OfficerComplaintsPage> {
  String selectedStatus = "pending";

  String _normalizeStatus(String value) {
    switch (value) {
      case "in_progress":
        return "ongoing";
      default:
        return value;
    }
  }

  Future<String> getOfficerArea() async {
    final user = FirebaseAuth.instance.currentUser;

    final doc = await FirebaseFirestore.instance
        .collection("users")
        .doc(user!.uid)
        .get();

    return doc["area"];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,

      body: FutureBuilder<String>(
        future: getOfficerArea(),

        builder: (context, areaSnapshot) {
          if (!areaSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final officerArea = areaSnapshot.data!;

          return Column(
            children: [
              /// STATUS FILTER TABS
              Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    statusCard("pending"),
                    statusCard("ongoing"),
                    statusCard("resolved"),
                  ],
                ),
              ),

              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection("complaints")
                      .orderBy("timestamp", descending: true)
                      .snapshots(),

                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final complaints = snapshot.data!.docs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final complaintStatus = _normalizeStatus(
                        (data["status"] ?? "").toString(),
                      );

                      return data["area"] == officerArea &&
                          complaintStatus == selectedStatus;
                    }).toList();

                    if (complaints.isEmpty) {
                      return const Center(child: Text("No complaints"));
                    }

                    return ListView.builder(
                      itemCount: complaints.length,
                      padding: const EdgeInsets.all(20),
                      itemBuilder: (context, index) {
                        final doc = complaints[index];
                        final data = doc.data() as Map<String, dynamic>;

                        final imageUrl = data["imageUrl"];
                        final category = data["category"];
                        final description = data["description"];
                        final address = data["address"];
                        final status = data["status"];
                        final displayStatus = _normalizeStatus(
                          (status ?? "").toString(),
                        );

                        return Container(
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: _surface,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: _border),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              /// IMAGE
                              if (imageUrl != null)
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                                  child: Container(
                                    height: 220,
                                    width: double.infinity,
                                    color: _bg,
                                    child: Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),

                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: _accent.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            category.toUpperCase(),
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: _accent,
                                              letterSpacing: 1,
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          displayStatus.replaceAll("_", " ").toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: displayStatus == "pending"
                                                ? const Color(0xFFFF6B6B)
                                                : _accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      description,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on_rounded, color: _textSecondary, size: 14),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            address,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: _textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),

                                    /// STATUS BUTTONS
                                    if (displayStatus != "resolved")
                                      Row(
                                        children: [
                                          if (displayStatus == "pending")
                                            Expanded(
                                              child: ElevatedButton(
                                                onPressed: () => updateStatus(doc.id, "ongoing"),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: _accent,
                                                  foregroundColor: _bg,
                                                  elevation: 0,
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                                ),
                                                child: const Text("START WORK", style: TextStyle(fontWeight: FontWeight.bold)),
                                              ),
                                            ),
                                          if (displayStatus == "pending") const SizedBox(width: 12),
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: () => updateStatus(doc.id, "resolved"),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: _accent,
                                                side: const BorderSide(color: _accent),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                                padding: const EdgeInsets.symmetric(vertical: 16),
                                              ),
                                              child: const Text("MARK RESOLVED", style: TextStyle(fontWeight: FontWeight.bold)),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget statusCard(String status) {
    bool selected = selectedStatus == status;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedStatus = status),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _accent : _surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? _accent : _border),
          ),
          alignment: Alignment.center,
          child: Text(
            status.replaceAll("_", " ").toUpperCase(),
            style: TextStyle(
              color: selected ? _bg : _textSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> updateStatus(String complaintId, String status) async {
    final complaintRef = FirebaseFirestore.instance
        .collection("complaints")
        .doc(complaintId);

    /// Get complaint data
    final complaintDoc = await complaintRef.get();
    final data = complaintDoc.data() as Map<String, dynamic>;

    final userId = data["userId"];
    final normalizedStatus = _normalizeStatus(status);

    /// 1️⃣ Update complaint status
    await complaintRef.update({"status": normalizedStatus});

    /// 2️⃣ Prepare notification message
    String message = "";

    if (normalizedStatus == "ongoing") {
      message = "Your complaint is now being worked on.";
    }

    if (normalizedStatus == "resolved") {
      message = "Your complaint has been resolved.";
    }

    /// 3️⃣ Add notification document
    await FirebaseFirestore.instance.collection("notifications").add({
      "userId": userId,
      "complaintId": complaintId,
      "message": message,
      "timestamp": FieldValue.serverTimestamp(),
      "read": false,
    });
  }
}

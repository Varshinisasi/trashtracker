import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';

import '../../services/cloudinary_service.dart';

// ─────────────────────────────────────────────
// MAIN SCREEN
// ─────────────────────────────────────────────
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

class ComplaintStatusScreen extends StatelessWidget {
  const ComplaintStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Activity Tracker",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: _textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Monitor the progress of your waste reports",
                  style: TextStyle(fontSize: 13, color: _textSecondary),
                ),
                const SizedBox(height: 20),
                TabBar(
                  labelColor: _accent,
                  unselectedLabelColor: _textSecondary,
                  indicatorColor: _accent,
                  indicatorWeight: 2,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                  dividerColor: _border,
                  indicatorSize: TabBarIndicatorSize.label,
                  tabs: const [
                    Tab(text: "Pending"),
                    Tab(text: "Ongoing"),
                    Tab(text: "Resolved"),
                  ],
                ),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                ComplaintList(status: "pending"),
                ComplaintList(status: "ongoing"),
                ComplaintList(status: "resolved"),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ComplaintList extends StatelessWidget {
  final String status;
  const ComplaintList({super.key, required this.status});

  String _normalizeStatus(String value) {
    switch (value) {
      case "in_progress":
        return "ongoing";
      default:
        return value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final normalizedStatus = _normalizeStatus(status);

    Query<Map<String, dynamic>> query = FirebaseFirestore.instance
        .collection("complaints")
        .where("userId", isEqualTo: user!.uid);

    if (normalizedStatus == "ongoing") {
      query = query.where("status", whereIn: ["ongoing", "in_progress"]);
    } else {
      query = query.where("status", isEqualTo: normalizedStatus);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: _accent));
        }

        final complaints = snapshot.data?.docs ?? [];

        if (complaints.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inbox_outlined, size: 48, color: _border),
                const SizedBox(height: 16),
                Text(
                  "No ${normalizedStatus.replaceAll(RegExp(r'[-_]'), ' ')} reports",
                  style: const TextStyle(color: _textSecondary, fontSize: 14),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(24),
          itemCount: complaints.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = complaints[index];
            final data = doc.data() as Map<String, dynamic>;
            return _ComplaintCard(
              docId: doc.id,
              data: data,
              status: normalizedStatus,
            );
          },
        );
      },
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  final String docId;
  final Map<String, dynamic> data;
  final String status;

  const _ComplaintCard({
    required this.docId,
    required this.data,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = data["imageUrl"] as String?;
    final description = (data["description"] ?? "") as String;
    final timestamp = data["timestamp"] as Timestamp?;
    final category = data["category"] as String? ?? "General";
    final addr = data["address"] as String? ?? "Location not specified";
    final displayStatus = status == "in_progress" ? "ongoing" : status;

    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category & Date
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _accent.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              category,
                              style: const TextStyle(
                                color: _accent,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (timestamp != null)
                            Text(
                              _formatDate(timestamp.toDate()),
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: displayStatus == "resolved"
                                ? _accent.withOpacity(0.1)
                                : (displayStatus == "ongoing"
                                    ? Colors.orange.withOpacity(0.1)
                                    : _error.withOpacity(0.1)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              displayStatus.replaceAll('_', ' ').toUpperCase(),
                              style: TextStyle(
                                color: displayStatus == "resolved"
                                    ? _accent
                                    : (displayStatus == "ongoing"
                                        ? Colors.orange
                                        : _error),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        description.isNotEmpty
                            ? description
                            : "No detailed description provided.",
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: _textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              addr,
                              style: const TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (imageUrl != null) ...[
                  const SizedBox(width: 16),
                  _buildImagePreview(context, imageUrl),
                ],
              ],
            ),
          ),
          if (status == "pending") ...[
            const Divider(color: _border, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: TextButton.icon(
                onPressed: () => _showEditDialog(context),
                icon: const Icon(Icons.edit_outlined, size: 16, color: _accent),
                label: const Text(
                  "Update Report",
                  style: TextStyle(color: _accent, fontSize: 13),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImagePreview(BuildContext context, String url) {
    return GestureDetector(
      onTap: () => _openImageViewer(context, url),
      child: Hero(
        tag: url,
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
            image: DecorationImage(image: NetworkImage(url), fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => _EditComplaintDialog(
        docId: docId,
        oldDescription: data["description"] ?? "",
        imageUrl: data["imageUrl"],
        publicId: data["publicId"],
      ),
    );
  }

  void _openImageViewer(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.9),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: InteractiveViewer(child: Image.network(imageUrl)),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: IconButton(
                    icon: const CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, color: Colors.white),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return "${dt.day}/${dt.month}/${dt.year}";
  }
}

class _EditComplaintDialog extends StatefulWidget {
  final String docId;
  final String oldDescription;
  final String? imageUrl;
  final String? publicId;

  const _EditComplaintDialog({
    required this.docId,
    required this.oldDescription,
    this.imageUrl,
    this.publicId,
  });

  @override
  State<_EditComplaintDialog> createState() => _EditComplaintDialogState();
}

class _EditComplaintDialogState extends State<_EditComplaintDialog> {
  late TextEditingController controller;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.oldDescription);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        "Update Report",
        style: TextStyle(color: _textPrimary, fontSize: 18),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            maxLines: 4,
            style: const TextStyle(color: _textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: _bg,
              hintText: "Edit description...",
              hintStyle: const TextStyle(color: _textSecondary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _border),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel", style: TextStyle(color: _textSecondary)),
        ),
        ElevatedButton(
          onPressed: loading ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: _bg,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: _bg),
                )
              : const Text("Save Changes"),
        ),
      ],
    );
  }

  Future<void> _save() async {
    setState(() => loading = true);
    try {
      await FirebaseFirestore.instance
          .collection("complaints")
          .doc(widget.docId)
          .update({"description": controller.text.trim()});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
}

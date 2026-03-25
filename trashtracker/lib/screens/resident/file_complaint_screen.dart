import 'dart:io';
import 'dart:convert';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../services/location_service.dart';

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

class FileComplaintScreen extends StatefulWidget {
  const FileComplaintScreen({super.key});

  @override
  State<FileComplaintScreen> createState() => _FileComplaintScreenState();
}

class _FileComplaintScreenState extends State<FileComplaintScreen> {
  File? _selectedImage;
  Uint8List? _webImage;

  final picker = ImagePicker();
  final TextEditingController descriptionController = TextEditingController();

  bool isLoading = false;
  String selectedCategory = "Garbage Overflow";

  double? latitude;
  double? longitude;
  String address = "Click to fetch location";
  String area = "";

  final List<String> categories = [
    "Garbage Overflow",
    "Illegal Dumping",
    "Broken Bin",
    "Missed Pickup",
    "Other",
  ];

  Future<void> pickImage() async {
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      if (kIsWeb) {
        _webImage = await pickedFile.readAsBytes();
      } else {
        _selectedImage = File(pickedFile.path);
      }
      setState(() {});
    }
  }

  Future<String?> uploadToCloudinary(Uint8List imageBytes) async {
    const cloudName = "dh1ls0psw";
    const uploadPreset = "trash_tracker_upload";
    final url = Uri.parse(
      "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
    );
    var request = http.MultipartRequest("POST", url)
      ..fields['upload_preset'] = uploadPreset
      ..fields['folder'] = "complaints"
      ..files.add(
        http.MultipartFile.fromBytes('file', imageBytes, filename: "file.jpg"),
      );

    var response = await request.send();
    if (response.statusCode == 200) {
      var responseData = await response.stream.bytesToString();
      return json.decode(responseData)["secure_url"];
    }
    return null;
  }

  Future<void> submitComplaint() async {
    if ((_selectedImage == null && _webImage == null) &&
        descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please provide a photo or description")),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("User not logged in");

      debugPrint("Fetching location...");
      final locationData = await LocationService().getLocationData();
      if (locationData == null) throw Exception("Could not fetch location");
      debugPrint("Location fetched: $locationData");

      latitude = locationData["latitude"];
      longitude = locationData["longitude"];
      address = locationData["address"] ?? "Unknown address";
      area = locationData["area"] ?? "Unknown area";

      String? imageUrl;
      if (_webImage != null) {
        debugPrint("Uploading web image to Cloudinary...");
        imageUrl = await uploadToCloudinary(_webImage!);
        debugPrint("Image uploaded: $imageUrl");
      } else if (_selectedImage != null) {
        debugPrint("Uploading file image to Cloudinary...");
        imageUrl = await uploadToCloudinary(await _selectedImage!.readAsBytes());
        debugPrint("Image uploaded: $imageUrl");
      }

      debugPrint("Adding complaint to Firestore...");
      await FirebaseFirestore.instance.collection("complaints").add({
        "userId": user.uid,
        "category": selectedCategory,
        "description": descriptionController.text.trim(),
        "imageUrl": imageUrl,
        "status": "pending",
        "latitude": latitude,
        "longitude": longitude,
        "address": address,
        "area": area,
        "timestamp": FieldValue.serverTimestamp(),
      });
      debugPrint("Complaint added successfully.");

      debugPrint("Adding notification to Firestore...");
      await FirebaseFirestore.instance.collection("notifications").add({
        "userId": user.uid,
        "title": "Complaint Submitted",
        "message": "Your complaint has been submitted successfully.",
        "timestamp": FieldValue.serverTimestamp(),
        "isRead": false,
      });
      debugPrint("Notification added successfully.");

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: _surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text("Success", style: TextStyle(color: _accent)),
          content: const Text(
            "Your complaint has been logged successfully.",
            style: TextStyle(color: _textPrimary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK", style: TextStyle(color: _accent)),
            ),
          ],
        ),
      );

      setState(() {
        _selectedImage = null;
        _webImage = null;
        descriptionController.clear();
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  void dispose() {
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent, // Inherit from dashboard
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader("Reporting Details"),
                const SizedBox(height: 16),
                _buildCategoryDropdown(),
                const SizedBox(height: 16),
                _buildDescriptionField(),
                const SizedBox(height: 24),
                _buildSectionHeader("Evidence (Optional)"),
                const SizedBox(height: 16),
                _buildImagePickerArea(),
                const SizedBox(height: 32),
                _buildSubmitButton(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: _textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedCategory,
          isExpanded: true,
          dropdownColor: _surface,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _accent),
          style: const TextStyle(color: _textPrimary, fontSize: 14),
          items: categories.map((c) {
            return DropdownMenuItem(value: c, child: Text(c));
          }).toList(),
          onChanged: (v) => setState(() => selectedCategory = v!),
        ),
      ),
    );
  }

  Widget _buildDescriptionField() {
    return TextField(
      controller: descriptionController,
      maxLines: 5,
      style: const TextStyle(color: _textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: "Tell us more about the issue...",
        hintStyle: const TextStyle(color: _textSecondary),
        filled: true,
        fillColor: _surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _accentDim),
        ),
      ),
    );
  }

  Widget _buildImagePickerArea() {
    return InkWell(
      onTap: pickImage,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border, width: 1.5),
        ),
        child: _selectedImage != null || _webImage != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: kIsWeb
                        ? Image.memory(_webImage!, fit: BoxFit.cover)
                        : Image.file(_selectedImage!, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: IconButton(
                      icon: const CircleAvatar(
                        backgroundColor: _error,
                        radius: 12,
                        child: Icon(Icons.close, color: Colors.white, size: 14),
                      ),
                      onPressed: () => setState(() {
                        _selectedImage = null;
                        _webImage = null;
                      }),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_a_photo_outlined,
                    color: _accent,
                    size: 32,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Upload a photo",
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Help us identify the problem faster",
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : submitComplaint,
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: _bg,
          disabledBackgroundColor: _accentDim.withOpacity(0.3),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: _bg),
              )
            : const Text(
                "Submit Report",
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
      ),
    );
  }
}

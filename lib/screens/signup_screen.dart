import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../services/auth_service.dart';
import 'login_screen.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);
const _error = Color(0xFFFF6B6B);

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final usernameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final phoneController = TextEditingController();
  final locationController = TextEditingController();

  final employeeIdController = TextEditingController();
  final areaController = TextEditingController();

  final truckController = TextEditingController();

  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  String role = "Resident";
  bool isLoading = false;

  final picker = ImagePicker();

  XFile? licenseImageFile;
  Uint8List? licenseImageBytes;

  String? licenseUrl;

  String? mandatoryValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return "$fieldName is required";
    }
    return null;
  }

  void showError(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Error", style: TextStyle(color: _error)),
        content: Text(message, style: const TextStyle(color: _textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK", style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }

  Future pickLicense() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);

    if (picked != null) {
      licenseImageFile = picked;

      if (kIsWeb) {
        licenseImageBytes = await picked.readAsBytes();
      }

      setState(() {});

      licenseUrl = await uploadToCloudinary(picked);
    }
  }

  Future<bool> emailAlreadyExists(String email) async {
    final query = await FirebaseFirestore.instance
        .collection("users")
        .where("email", isEqualTo: email)
        .get();

    return query.docs.isNotEmpty;
  }

  Future<String?> uploadToCloudinary(XFile file) async {
    const cloudName = "dh1ls0psw";
    const uploadPreset = "trash_tracker_upload";

    final url = Uri.parse(
      "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
    );

    var request = http.MultipartRequest("POST", url);

    request.fields["upload_preset"] = uploadPreset;

    if (kIsWeb) {
      var bytes = await file.readAsBytes();
      request.files.add(
        http.MultipartFile.fromBytes("file", bytes, filename: file.name),
      );
    } else {
      request.files.add(await http.MultipartFile.fromPath("file", file.path));
    }

    var response = await request.send();

    if (response.statusCode == 200) {
      var responseData = await response.stream.bytesToString();
      var jsonData = json.decode(responseData);

      return jsonData["secure_url"];
    }

    return null;
  }

  void signUp() async {
    if (!_formKey.currentState!.validate()) return;

    if (role == "Truck Driver" && licenseUrl == null) {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text("Missing Document"),
          content: const Text("Please upload Driver License to continue."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => isLoading = true);

    final email = emailController.text.trim();

    bool exists = await emailAlreadyExists(email);

    if (exists) {
      showError("An account with this email already exists");
      setState(() => isLoading = false);
      return;
    }

    Map<String, dynamic> extraData = {};

    if (role == "Resident") {
      extraData = {
        "name": usernameController.text,
        "location": locationController.text,
        "phone": phoneController.text,
      };
    }

    if (role == "Officer") {
      extraData = {
        "name": usernameController.text,
        "employeeId": employeeIdController.text,
        "area": areaController.text,
        "phone": phoneController.text,
      };
    }

    if (role == "Truck Driver") {
      extraData = {
        "name": usernameController.text,
        "truckNumber": truckController.text,
        "phone": phoneController.text,
        "licenseImage": licenseUrl,
      };
    }

    try {
      final user = await _authService.signUp(
        email: emailController.text,
        password: passwordController.text,
        role: role,
        extraData: extraData,
      );

      setState(() => isLoading = false);

      if (user != null) {
        await user.sendEmailVerification();

        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text("Verify Email"),
            content: const Text(
              "A verification email has been sent. Please verify your email before logging in.",
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                child: const Text("OK"),
              ),
            ],
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => isLoading = false);

      if (e.code == 'email-already-in-use') {
        showError("Email already registered");
      } else if (e.code == 'invalid-email') {
        showError("Invalid email format");
      } else {
        showError(e.message ?? "Signup failed");
      }
    }
  }

  void googleLogin() async {
    setState(() => isLoading = true);
    try {
      final user = await _authService.signInWithGoogle();
      if (user != null) {
        final doc = await FirebaseFirestore.instance.collection("users").doc(user.uid).get();
        if (doc.exists) {
          if (mounted) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
              (route) => false,
            );
          }
        }
      }
    } catch (e) {
      showError("Google sign in failed");
    }
    setState(() => isLoading = false);
  }

  InputDecoration _inputStyle(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _textSecondary, fontSize: 13),
      prefixIcon: Icon(icon, color: _accent, size: 18),
      filled: true,
      fillColor: _bg,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _accent, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _error, width: 2),
      ),
    );
  }

  Widget licenseUploadField() {
    return GestureDetector(
      onTap: pickLicense,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: licenseImageFile == null ? _border : _accent),
        ),
        child: Row(
          children: [
            Icon(Icons.badge_outlined,
                color: licenseImageFile == null ? _textSecondary : _accent, size: 20),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                licenseImageFile == null
                    ? "Upload Driver License"
                    : licenseImageFile!.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: licenseImageFile == null ? _textSecondary : _textPrimary,
                  fontSize: 14,
                ),
              ),
            ),
            if (licenseImageFile != null)
              const Icon(Icons.check_circle_rounded, color: _accent, size: 20),
          ],
        ),
      ),
    );
  }

  Widget roleFields() {
    if (role == "Truck Driver") {
      return Column(
        children: [
          const SizedBox(height: 20),
          TextFormField(
            controller: truckController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Truck Number", Icons.local_shipping_outlined),
            validator: (v) => mandatoryValidator(v, "Truck Number"),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: phoneController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Phone Number", Icons.phone_outlined),
            validator: (v) => mandatoryValidator(v, "Phone"),
          ),
          const SizedBox(height: 20),
          licenseUploadField(),
        ],
      );
    }

    if (role == "Officer") {
      return Column(
        children: [
          const SizedBox(height: 20),
          TextFormField(
            controller: employeeIdController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Employee ID", Icons.badge_outlined),
            validator: (v) => mandatoryValidator(v, "Employee ID"),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: areaController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Assigned Area", Icons.map_outlined),
            validator: (v) => mandatoryValidator(v, "Area"),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: phoneController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Phone Number", Icons.phone_outlined),
            validator: (v) => mandatoryValidator(v, "Phone"),
          ),
        ],
      );
    }

    if (role == "Resident") {
      return Column(
        children: [
          const SizedBox(height: 20),
          TextFormField(
            controller: locationController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Residential Location", Icons.home_work_outlined),
            validator: (v) => mandatoryValidator(v, "Location"),
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: phoneController,
            style: const TextStyle(color: _textPrimary),
            decoration: _inputStyle("Phone Number", Icons.phone_outlined),
            validator: (v) => mandatoryValidator(v, "Phone"),
          ),
        ],
      );
    }

    return const SizedBox();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // Background Decoration
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(40),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: _border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _accent.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_add_rounded,
                            color: _accent, size: 40),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        "Join TrashTracker",
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Create your carbon-neutral account",
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 48),
                      TextFormField(
                        controller: usernameController,
                        style: const TextStyle(color: _textPrimary),
                        decoration: _inputStyle("Full Name", Icons.person_outline_rounded),
                        validator: (v) => v!.isEmpty ? "Enter full name" : null,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: emailController,
                        style: const TextStyle(color: _textPrimary),
                        decoration: _inputStyle("Email Address", Icons.email_outlined),
                        validator: (v) => v!.isEmpty ? "Enter email" : null,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: passwordController,
                        obscureText: true,
                        style: const TextStyle(color: _textPrimary),
                        decoration: _inputStyle("Password", Icons.lock_outline_rounded),
                        validator: (v) => v!.isEmpty ? "Enter password" : null,
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField(
                        value: role,
                        dropdownColor: _surface,
                        style: const TextStyle(color: _textPrimary),
                        decoration: _inputStyle("Account Role", Icons.assignment_ind_outlined),
                        items: const [
                          DropdownMenuItem(value: "Resident", child: Text("Resident")),
                          DropdownMenuItem(value: "Officer", child: Text("Officer")),
                          DropdownMenuItem(value: "Truck Driver", child: Text("Truck Driver")),
                        ],
                        onChanged: (v) => setState(() => role = v!),
                      ),
                      roleFields(),
                      const SizedBox(height: 40),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: isLoading ? null : signUp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: _bg,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(color: _bg, strokeWidth: 2))
                              : const Text(
                                  "CREATE ACCOUNT",
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      letterSpacing: 1),
                                ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(child: Divider(color: _border)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text("OR", style: TextStyle(color: _textSecondary, fontSize: 12)),
                          ),
                          const Expanded(child: Divider(color: _border)),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: OutlinedButton(
                          onPressed: isLoading ? null : googleLogin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textPrimary,
                            side: const BorderSide(color: _border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 24,
                                width: 24,
                                child: Image.network(
                                  "https://www.gstatic.com/images/branding/product/2x/googleg_48dp.png",
                                  errorBuilder: (context, error, stackTrace) => const Icon(Icons.account_circle, color: _accent),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Flexible(
                                child: Text(
                                  "Continue with Google",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text("Already have an account?",
                              style: TextStyle(color: _textSecondary, fontSize: 14)),
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text("Sign In",
                                style: TextStyle(
                                    color: _accent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


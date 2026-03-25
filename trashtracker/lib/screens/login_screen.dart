import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'admin/admin_dashboard.dart';
import 'driver/dashboard.dart';
import 'officer/officer_dashboard.dart';
import 'resident/dashboard_screen.dart';
import 'signup_screen.dart';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);
const _error = Color(0xFFFF6B6B);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final AuthService _authService = AuthService();

  final _formKey = GlobalKey<FormState>();

  bool isLoading = false;

  void showError(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Login Error", style: TextStyle(color: _error)),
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

  /// EMAIL LOGIN
  void login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      final user = await _authService.login(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      if (user != null) {
        await navigateByRole(user.uid);
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        showError("No account found with this email.");
      } else if (e.code == 'wrong-password') {
        showError("Incorrect password.");
      } else if (e.code == 'invalid-email') {
        showError("Invalid email format.");
      } else {
        showError(e.message ?? "Login failed");
      }
    }

    setState(() => isLoading = false);
  }

  /// GOOGLE LOGIN
  Future<void> googleLogin() async {
    setState(() => isLoading = true);

    try {
      final user = await _authService.signInWithGoogle();

      if (user != null) {
        /// check if user exists in firestore
        final doc = await FirebaseFirestore.instance
            .collection("users")
            .doc(user.uid)
            .get();

        if (!doc.exists) {
          /// new google user -> create record
          await FirebaseFirestore.instance
              .collection("users")
              .doc(user.uid)
              .set({
                "name": user.displayName,
                "email": user.email,
                "role": "Resident",
                "approved": true,
              });
        }

        await navigateByRole(user.uid);
      }
    } catch (e) {
      showError("Google sign in failed");
    }

    setState(() => isLoading = false);
  }

  /// NAVIGATE BASED ON ROLE
  Future<void> navigateByRole(String uid) async {
    final user = FirebaseAuth.instance.currentUser;

    await user?.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;

    /// 1️⃣ Get user data from Firestore first
    final doc = await FirebaseFirestore.instance
        .collection("users")
        .doc(uid)
        .get();

    String role = doc["role"];
    bool approved = doc["approved"];

    /// 2️⃣ Skip email verification for Admin
    if (role != "Admin") {
      if (!(refreshedUser?.emailVerified ?? false)) {
        showError("Please verify your email before logging in.");
        return;
      }
    }

    /// 3️⃣ Check admin approval (except Admin)
    if (role != "Admin" && role != "Resident" && !approved) {
      showError("Your account is waiting for admin approval.");
      return;
    }

    Widget nextScreen;

    /// 4️⃣ Navigate based on role
    if (role == "Officer") {
      nextScreen = const OfficerDashboard();
    } else if (role == "Admin") {
      nextScreen = const AdminDashboard();
    } else if (role == "Resident") {
      nextScreen = const DashboardScreen();
    } else {
      nextScreen = const DriverDashboard();
    }

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  InputDecoration inputStyle(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.grey.shade100,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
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
            right: -100,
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
                width: 450,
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
                        child: const Icon(Icons.recycling_rounded,
                            color: _accent, size: 40),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        "TrashTracker",
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Clean City, Green Future",
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 14,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 48),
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
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: _bg,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            "SIGN IN",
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
                          onPressed: googleLogin,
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
                          const Text("Don't have an account?",
                              style: TextStyle(color: _textSecondary, fontSize: 14)),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SignUpScreen()),
                              );
                            },
                            child: const Text("Sign Up",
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
          if (isLoading)
            Container(
              color: Colors.black.withOpacity(0.7),
              child: const Center(
                  child: CircularProgressIndicator(color: _accent)),
            ),
        ],
      ),
    );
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
}

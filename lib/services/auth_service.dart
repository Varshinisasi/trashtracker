import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email'],
    clientId: kIsWeb
        ? "559301514250-84sl5j3o582i8oonhvorji1u9fcibh8g.apps.googleusercontent.com"
        : null,
  );

  // SIGNUP
  Future<User?> signUp({
    required String email,
    required String password,
    required String role,
    required Map<String, dynamic> extraData,
  }) async {
    UserCredential cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    bool approved = role == "Resident";

    await _db.collection("users").doc(cred.user!.uid).set({
      "email": email,
      "role": role,
      "approved": approved,
      "createdAt": FieldValue.serverTimestamp(),
      ...extraData,
    });

    return cred.user;
  }

  // LOGIN
  Future<User?> login(String email, String password) async {
    UserCredential credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return credential.user;
  }

  // GOOGLE SIGNIN
  Future<User?> signInWithGoogle() async {
    try {
      print("Google Sign-In started");

      UserCredential userCredential;

      if (kIsWeb) {
        // ✅ Web: use popup flow — avoids the infinite loading issue
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.setCustomParameters({'prompt': 'select_account'});

        userCredential = await _auth.signInWithPopup(googleProvider);
        print("Web popup sign-in success: ${userCredential.user?.uid}");
      } else {
        // ✅ Mobile: use the standard GoogleSignIn flow
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

        if (googleUser == null) {
          print("User cancelled Google sign-in");
          return null;
        }

        print("Google user selected: ${googleUser.email}");

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        userCredential = await _auth.signInWithCredential(credential);
        print("Mobile sign-in success: ${userCredential.user?.uid}");
      }

      final user = userCredential.user!;

      // Save to Firestore if new user
      final doc = await _db.collection("users").doc(user.uid).get();

      if (!doc.exists) {
        print("New Google user → creating Firestore document");
        await _db.collection("users").doc(user.uid).set({
          "email": user.email,
          "name": user.displayName,
          "role": "Resident",
          "approved": true,
          "createdAt": FieldValue.serverTimestamp(),
        });
      } else {
        print("Existing user found in Firestore");
      }

      print("Google Sign-In completed");
      return user;
    } catch (e) {
      print("GOOGLE SIGN-IN ERROR: $e");
      return null;
    }
  }

  // GET USER DATA
  Future<DocumentSnapshot> getUser(String uid) async {
    return await _db.collection("users").doc(uid).get();
  }

  // LOGOUT
  Future<void> logout() async {
    await _auth.signOut();
    if (!kIsWeb) {
      await _googleSignIn.signOut();
    }
  }
}

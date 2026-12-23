// Accounts through Firebase Auth: email, Google and Apple. Passwords go straight to Firebase over
// TLS and are never stored by ReelCast. Without Firebase config the app stays in guest mode.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_options.dart';
import 'store.dart';

class AuthService extends ChangeNotifier {
  AuthService._();
  static final instance = AuthService._();

  static const minPasswordLength = 8;

  bool available = false;
  User? user;
  String? _activeUid;

  /// True while account data is loading or guest data is moving across.
  bool syncing = false;

  /// Guest items copied into the account at the last sign-in.
  int movedFromGuest = 0;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  bool get googleEnabled => DefaultFirebaseOptions.googleWebClientId.isNotEmpty;
  bool get appleEnabled => DefaultFirebaseOptions.appleSignIn;
  bool get usesPassword => user?.providerData.any((p) => p.providerId == 'password') ?? false;

  Future<void> init() async {
    if (!DefaultFirebaseOptions.configured) return Store.instance.useLocal();
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      const host = DefaultFirebaseOptions.emulatorHost;
      if (host.isNotEmpty) {
        await _auth.useAuthEmulator(host, 9099);
        FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
      }
      available = true;
    } catch (e) {
      debugPrint('Firebase failed to start, using guest mode: $e');
      return Store.instance.useLocal();
    }
    final first = Completer<void>();
    _auth.authStateChanges().listen((u) async {
      try {
        await _activate(u);
      } finally {
        if (!first.isCompleted) first.complete();
      }
    });
    await first.future.timeout(const Duration(seconds: 12), onTimeout: () async {
      if (_activeUid == null) await Store.instance.useLocal();
    });
  }

  Future<void> _activate(User? u) async {
    user = u;
    if (u == null) {
      _activeUid = null;
      await Store.instance.useLocal();
    } else if (u.uid != _activeUid) {
      _activeUid = u.uid;
      syncing = true;
      notifyListeners();
      try {
        movedFromGuest = await Store.instance.useCloud(u.uid);
      } finally {
        syncing = false;
        notifyListeners(); // Also after a failure, so the screen never sticks on loading.
      }
    }
    notifyListeners();
  }

  Future<void> signUp({required String name, required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await cred.user!.updateDisplayName(name.trim());
    await refresh();
    // The account works without this; a mail hiccup must not look like a failed sign-up.
    await cred.user!.sendEmailVerification().catchError((Object e) => debugPrint('Verification mail: $e'));
  }

  Future<void> signIn(String email, String password) => _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
    } else {
      await _auth.signInWithCredential(await _googleCredential());
    }
  }

  Future<OAuthCredential> _googleCredential() async {
    final account = await GoogleSignIn(scopes: ['email'], serverClientId: DefaultFirebaseOptions.googleWebClientId).signIn();
    if (account == null) throw FirebaseAuthException(code: 'cancelled');
    final g = await account.authentication;
    return GoogleAuthProvider.credential(idToken: g.idToken, accessToken: g.accessToken);
  }

  /// Native sheet on iPhone/iPad/Mac; Apple's web flow on Android.
  Future<void> signInWithApple() async {
    final provider = AppleAuthProvider()..addScope('email')..addScope('name');
    kIsWeb ? await _auth.signInWithPopup(provider) : await _auth.signInWithProvider(provider);
  }

  Future<void> resetPassword(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> resendVerification() async => user?.sendEmailVerification();

  /// Re-reads name and email-verified state from the server.
  Future<void> refresh() async {
    await _auth.currentUser?.reload();
    user = _auth.currentUser;
    notifyListeners();
  }

  Future<void> rename(String name) async {
    await user?.updateDisplayName(name.trim());
    await refresh();
  }

  Future<void> changePassword(String current, String next) async {
    await _reauthenticate(current);
    await user!.updatePassword(next);
  }

  /// Deletes the cloud data first, then the login. Needs a fresh sign-in.
  Future<void> deleteAccount({String? password}) async {
    await _reauthenticate(password);
    await Store.instance.deleteCloudData();
    await user!.delete();
  }

  Future<void> _reauthenticate(String? password) async {
    final u = user!;
    if (usesPassword) {
      await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: password ?? ''));
    } else if (u.providerData.any((p) => p.providerId == 'google.com')) {
      kIsWeb ? await u.reauthenticateWithPopup(GoogleAuthProvider()) : await u.reauthenticateWithCredential(await _googleCredential());
    } else {
      kIsWeb ? await u.reauthenticateWithPopup(AppleAuthProvider()) : await u.reauthenticateWithProvider(AppleAuthProvider());
    }
  }

  Future<void> signOut() async {
    if (!kIsWeb && googleEnabled) await GoogleSignIn().signOut().catchError((_) => null);
    await _auth.signOut();
  }

  /// Null when acceptable, otherwise what to fix.
  static String? passwordProblem(String p) {
    if (p.length < minPasswordLength) return 'Use at least $minPasswordLength characters';
    if (!p.contains(RegExp('[A-Za-z]')) || !p.contains(RegExp('[0-9]'))) return 'Use letters and at least one number';
    return null;
  }

  static bool looksLikeEmail(String e) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e.trim());

  static String friendly(Object e) {
    if (e is! FirebaseAuthException) return 'Something went wrong. Check your connection and try again.';
    return switch (e.code) {
      'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-login-credentials' => 'Wrong email or password',
      'email-already-in-use' => 'That email already has an account. Sign in instead.',
      'invalid-email' => 'Check the email address',
      'weak-password' => 'Choose a stronger password',
      'too-many-requests' => 'Too many tries. Wait a few minutes.',
      'network-request-failed' => 'No connection. Try again when online.',
      'operation-not-allowed' => 'This sign-in method is not switched on yet',
      'requires-recent-login' => 'Sign out, sign in again, then retry',
      'cancelled' || 'canceled' || 'popup-closed-by-user' => 'Sign-in cancelled',
      _ => e.message ?? 'Sign-in failed (${e.code})',
    };
  }
}

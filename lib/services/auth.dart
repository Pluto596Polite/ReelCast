// Accounts: Apple, Google and email through Firebase Auth. Without Firebase config the app
// stays in guest mode and keeps data on the device.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase_options.dart';
import 'store.dart';

class AuthService extends ChangeNotifier {
  AuthService._();
  static final instance = AuthService._();

  bool available = false;
  User? user;

  Future<void> init() async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      available = true;
    } catch (e) {
      debugPrint('Firebase not configured — guest mode ($e)');
      await Store.instance.useLocal();
      return;
    }
    user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await Store.instance.useCloud(user!.uid);
    } else {
      await Store.instance.useLocal();
    }
    FirebaseAuth.instance.authStateChanges().skip(1).listen((u) async {
      user = u;
      if (u != null) {
        await Store.instance.useCloud(u.uid);
      } else {
        await Store.instance.useLocal();
      }
      notifyListeners();
    });
  }

  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
      return;
    }
    final account = await GoogleSignIn(scopes: ['email']).signIn();
    if (account == null) throw FirebaseAuthException(code: 'cancelled', message: 'Sign-in cancelled');
    final g = await account.authentication;
    await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: g.idToken, accessToken: g.accessToken));
  }

  /// Native sheet on iPhone/iPad/Mac; Apple's web flow on Android.
  Future<void> signInWithApple() async {
    final provider = AppleAuthProvider()..addScope('email')..addScope('name');
    if (kIsWeb) {
      await FirebaseAuth.instance.signInWithPopup(provider);
    } else {
      await FirebaseAuth.instance.signInWithProvider(provider);
    }
  }

  Future<void> signInWithEmail(String email, String password, {bool create = false}) async {
    if (create) {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
    } else {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
    }
  }

  Future<void> resetPassword(String email) => FirebaseAuth.instance.sendPasswordResetEmail(email: email);

  Future<void> signOut() async {
    if (!kIsWeb) await GoogleSignIn().signOut().catchError((_) => null);
    await FirebaseAuth.instance.signOut();
  }

  static String friendly(Object e) {
    if (e is FirebaseAuthException) {
      return {
            'invalid-credential': 'Wrong email or password',
            'wrong-password': 'Wrong email or password',
            'email-already-in-use': 'Account exists — sign in instead',
            'weak-password': 'Password needs 6+ characters',
            'operation-not-allowed': 'This sign-in method is not enabled in Firebase yet',
            'cancelled': 'Sign-in cancelled',
            'canceled': 'Sign-in cancelled',
          }[e.code] ??
          e.message ??
          e.code;
    }
    return e.toString();
  }
}

// Firebase client settings. These identify the project and are public by design: access is
// controlled by firestore.rules, not by hiding them. Leave empty to run in guest mode only.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static const _apiKey = String.fromEnvironment('FB_API_KEY', defaultValue: '');
  static const _projectId = String.fromEnvironment('FB_PROJECT_ID', defaultValue: '');
  static const _senderId = String.fromEnvironment('FB_SENDER_ID', defaultValue: '');
  static const _androidAppId = String.fromEnvironment('FB_ANDROID_APP_ID', defaultValue: '');
  static const _appleAppId = String.fromEnvironment('FB_APPLE_APP_ID', defaultValue: '');
  static const _webAppId = String.fromEnvironment('FB_WEB_APP_ID', defaultValue: '');

  /// Web client ID from Firebase > Authentication > Google. Empty hides the Google button.
  static const googleWebClientId = String.fromEnvironment('FB_GOOGLE_CLIENT_ID', defaultValue: '');

  /// Needs a paid Apple Developer account, so it is off until that is set up.
  static const appleSignIn = bool.fromEnvironment('FB_APPLE_SIGN_IN');

  /// Local test server, e.g. 127.0.0.1. Never set in release builds.
  static const emulatorHost = String.fromEnvironment('FB_EMULATOR', defaultValue: '');

  static String get _appId => kIsWeb
      ? _webAppId
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => _androidAppId,
          TargetPlatform.iOS || TargetPlatform.macOS => _appleAppId,
          _ => '',
        };

  static bool get configured => _apiKey.isNotEmpty && _projectId.isNotEmpty && _appId.isNotEmpty;

  static FirebaseOptions get currentPlatform => FirebaseOptions(
        apiKey: _apiKey, appId: _appId, messagingSenderId: _senderId, projectId: _projectId,
        authDomain: '$_projectId.firebaseapp.com', iosBundleId: 'com.adriaanvanwyk.reelcast',
      );
}

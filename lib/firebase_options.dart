import 'package:firebase_core/firebase_core.dart';

/// Web settings for the school Firebase project.
///
/// The API key and app id are not kept in the code. They are passed at build time from
/// firebase.env.json (not committed; copy firebase.env.example.json):
///   flutter run -d chrome --dart-define-from-file=firebase.env.json
///   flutter build web --release --dart-define-from-file=firebase.env.json
/// or use scripts/deploy_web.sh, which builds both sites and deploys them.
///
/// The key only works from the school's own websites (and localhost): it is restricted in
/// Google Cloud > APIs & Services > Credentials. Data access is protected by sign-in and the
/// rules in firestore.rules / storage.rules.
const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');

/// True when the build was given the Firebase keys.
const bool firebaseConfigured = _apiKey != '' && _appId != '';

const FirebaseOptions firebaseOptions = FirebaseOptions(
  apiKey: _apiKey,
  appId: _appId,
  messagingSenderId: '249250130457',
  projectId: 'my-school-platform-86c34',
  authDomain: 'my-school-platform-86c34.firebaseapp.com',
  storageBucket: 'my-school-platform-86c34.firebasestorage.app',
);

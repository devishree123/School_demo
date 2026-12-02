import 'package:firebase_core/firebase_core.dart';

/// Web settings for the "School Platform Free" Firebase project.
/// These values are public identifiers, not secrets. Access is protected by
/// the sign-in and by the rules in firestore.rules.
const FirebaseOptions firebaseOptions = FirebaseOptions(
  apiKey: 'test',
  appId: 'test',
  messagingSenderId: '249250130457',
  projectId: 'my-school-platform-86c34',
  authDomain: 'my-school-platform-86c34.firebaseapp.com',
  storageBucket: 'my-school-platform-86c34.firebasestorage.app',
);

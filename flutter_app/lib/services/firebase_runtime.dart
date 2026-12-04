import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

/// Opt-in local environment. A demo project cannot access production resources.
class FirebaseRuntime {
  static const useEmulators = bool.fromEnvironment('USE_FIREBASE_EMULATORS');
  static const host = String.fromEnvironment('FIREBASE_EMULATOR_HOST', defaultValue: '127.0.0.1');

  static Future<void> initialize() async {
    await Firebase.initializeApp(
      options: useEmulators
          ? const FirebaseOptions(
              apiKey: 'demo-movea-local-key',
              appId: '1:123456789:web:demo-movea',
              messagingSenderId: '123456789',
              projectId: 'demo-movea',
              authDomain: 'demo-movea.firebaseapp.com',
            )
          : DefaultFirebaseOptions.currentPlatform,
    );
    if (!useEmulators) return;
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
  }
}

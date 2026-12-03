import 'package:firebase_core/firebase_core.dart';

/// Web Firebase settings are supplied at build time from the Firebase Console.
/// Example: flutter build web --dart-define=FIREBASE_API_KEY=...
class DefaultFirebaseOptions {
  static String _required(String name, String value) {
    if (value.isEmpty) {
      throw StateError(
        'Missing $name. Build WiseSell Web with the Firebase web configuration '
        'values from Firebase Console (see WEB_DEPLOYMENT.md).',
      );
    }
    return value;
  }

  static FirebaseOptions get web {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const measurementId = String.fromEnvironment('FIREBASE_MEASUREMENT_ID');

    return FirebaseOptions(
      apiKey: _required('FIREBASE_API_KEY', apiKey),
      appId: _required('FIREBASE_APP_ID', appId),
      messagingSenderId: _required('FIREBASE_MESSAGING_SENDER_ID', messagingSenderId),
      projectId: _required('FIREBASE_PROJECT_ID', projectId),
      authDomain: authDomain.isEmpty ? null : authDomain,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
      measurementId: measurementId.isEmpty ? null : measurementId,
    );
  }
}

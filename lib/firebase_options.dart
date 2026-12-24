import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// Placeholder: this repository ships without a Firebase project.
///
/// `Cloud.start` catches the error below, so the app runs normally with
/// analytics, push messages and online sync off. To use your own project, run
/// `flutterfire configure`, which replaces this file.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      throw UnsupportedError('Firebase is not configured. Run `flutterfire configure` to use your own project.');
}

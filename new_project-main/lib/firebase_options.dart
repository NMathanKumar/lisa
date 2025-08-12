import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Web not configured - reconfigure with flutterfire configure',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
  apiKey: 'AIzaSyD_abSCk1u6RBEJiHK0cbdJw4LhoOYQOKA',
  appId: '1:165330264713:android:7fcab510aa09530918dc58',
  messagingSenderId: '165330264713',
  projectId: 'thozhantechnician',
  storageBucket: 'thozhantechnician.appspot.com',
  androidClientId: '165330264713-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.apps.googleusercontent.com',
);

  static const FirebaseOptions ios = FirebaseOptions(
  apiKey: 'AIzaSyD_abSCk1u6RBEJiHK0cbdJw4LhoOYQOKA',
  appId: '1:165330264713:ios:7fcab510aa09530918dc58',
  messagingSenderId: '165330264713',
  projectId: 'thozhantechnician',
  storageBucket: 'thozhantechnician.appspot.com',
  iosClientId: '165330264713-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.apps.googleusercontent.com',
  iosBundleId: 'com.example.new_project',
);
}
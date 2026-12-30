import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError(
      'Firebase ayarları şu anda yalnızca Android için tanımlı.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDxsTHZmMFB-AKqF97uhKBx_7XdwmKDn1Y',
    appId: '1:50872983246:web:38c7d085f5deac8df2fa9f',
    messagingSenderId: '50872983246',
    projectId: 'kariyer-app-d5a6f',
    authDomain: 'kariyer-app-d5a6f.firebaseapp.com',
    storageBucket: 'kariyer-app-d5a6f.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDxsTHZmMFB-AKqF97uhKBx_7XdwmKDn1Y',
    appId: '1:50872983246:android:ac54d1aa61581551f2fa9f',
    messagingSenderId: '50872983246',
    projectId: 'kariyer-app-d5a6f',
    storageBucket: 'kariyer-app-d5a6f.firebasestorage.app',
  );
}

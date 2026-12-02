# WiseSell AI Flutter Mobile

A Flutter 3.x mobile foundation for WiseSell AI social commerce.

## Project setup
1. Install Flutter 3.x and Android Studio.
2. Generate the Android platform with `flutter create . --platforms=android`.
3. Run `flutter pub get`.
4. Place the Firebase Android client configuration at `android/app/google-services.json` (do not commit private service-account credentials).
5. Follow `FIREBASE_SETUP.md` for Firebase and Android configuration.
6. Validate with `flutter analyze`, `flutter test`, and a debug build.

The Firebase project is `wisesell-ai-app` and the Android application ID is `wisesell.ai.app`. Firebase Console providers, Storage rules, messaging, analytics consent, and backend authorization still require configuration and testing. Never embed OpenAI keys, service-account private keys, or backend secrets in the mobile app.

This repository foundation is not yet a complete or production-validated marketplace.
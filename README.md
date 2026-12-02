# WiseSell AI

Flutter mobile foundation for a social-commerce application.

## Current implementation
- Flutter Material 3 application shell
- Firebase initialization using native platform configuration
- Firebase Authentication: email/password registration, sign-in, password reset and sign-out
- Signed-in workspace landing page
- Seller product catalog screen with Firestore-backed product listing and draft creation
- Buyer marketplace with published-product discovery, client-side name/description search, and a read-only product detail view
- Initial Firestore security rules for user profiles and seller-owned product records
- Orders denied to mobile clients pending trusted backend implementation

## Local setup
1. Install Flutter 3.x and Android Studio.
2. From the repository root, run `flutter create . --platforms=android` if the Android platform folder is absent.
3. Add Firebase Android configuration at `android/app/google-services.json` (never commit it).
4. Configure the Google Services Gradle plugin for the generated Gradle template.
5. Enable Email/Password in Firebase Authentication.
6. Run `flutter pub get`, `flutter analyze`, `flutter test`, then `flutter run`.

## Firestore
Review `firestore.rules`, test with the Firebase Emulator Suite, then deploy with `firebase deploy --only firestore:rules`. Rules are a starting point, not a security certification.

## Not implemented yet
Product editing/deletion/publishing, checkout, payments, push notifications, analytics events, social network integrations and AI orchestration are not implemented. Campaign, analytics and AI tiles are UI placeholders. No build or automated tests have been run in this environment.

Never place service-account credentials, private keys, payment secrets or AI API keys in the mobile app. Use a trusted backend for privileged operations.

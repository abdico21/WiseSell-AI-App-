# WiseSell AI

Flutter mobile foundation for a social-commerce application.

## Current implementation
- Flutter Material 3 application shell
- Firebase initialization using native platform configuration
- Firebase Authentication: email/password registration, sign-in, password reset and sign-out
- Signed-in workspace landing page
- Seller product catalog with Firestore-backed listing, create/edit/delete, draft publishing controls and product photo uploads to Firebase Storage
- Buyer marketplace with published-product discovery, client-side name/description search, product detail view and add-to-cart flow
- Owner-scoped Firestore shopping cart storing product IDs and quantities only; product prices are re-read from Firestore
- Firestore and Storage rules for user profiles, seller-owned products and owner-scoped product images
- Orders denied to mobile clients pending trusted backend implementation

## Local setup
1. Install Flutter 3.x and Android Studio.
2. From the repository root, run `flutter create . --platforms=android` if the Android platform folder is absent.
3. Add Firebase Android configuration at `android/app/google-services.json` (never commit it).
4. Configure the Google Services Gradle plugin for the generated Gradle template.
5. Enable Email/Password in Firebase Authentication.
6. Run `flutter pub get`, `flutter analyze`, `flutter test`, then `flutter run`.

## Firestore
Review `firestore.rules` and `storage.rules`, test both with the Firebase Emulator Suite, then deploy with `firebase deploy --only firestore:rules,storage`. Rules are a starting point, not a security certification.

## Not implemented yet
Checkout, order creation, payments, push notifications, analytics events, social network integrations and AI orchestration are not implemented. Campaign, analytics and AI tiles are UI placeholders. No build or automated tests have been run in this environment.

Never place service-account credentials, private keys, payment secrets or AI API keys in the mobile app. Use a trusted backend for privileged operations.

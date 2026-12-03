# Firebase setup checklist

## Android app identity
- Firebase project: `wisesell-ai-app`
- Android application ID: `wisesell.ai.app`
- Config file location: `android/app/google-services.json`

## Gradle integration
Generate the Android platform with `flutter create . --platforms=android`. Verify the Google Services plugin is applied using the current Firebase Android setup instructions for the generated Gradle version. Do not blindly replace generated Gradle files because plugin DSL versions vary by Flutter template.

## Firebase Console

Use the existing Firebase project `wisesell-ai-app`.

1. **Android app registration is already complete.** The supplied `google-services.json` identifies project `wisesell-ai-app`, project number `633643100669`, Android package `wisesell.ai.app`, and Firebase Android app ID `1:633643100669:android:00cea2f19c1d664da49194`.
2. In **Authentication → Sign-in method**, enable **Email/Password** and save. Do not enable Email link/passwordless unless that is a separate product requirement.
3. In **Firestore Database**, create the database if it does not already exist. Choose the database location carefully based on your users and latency needs; the location cannot be changed after creation. Start in production/locked mode.
4. Deploy the repository's Firestore security rules and indexes from the project root:
   ```bash
   firebase use wisesell-ai-app
   firebase deploy --only firestore:rules,firestore:indexes
   ```
   Review the rules before deployment; they restrict user profiles to their owner and keep trusted order/payment records server-managed.
5. The app uses Firebase Authentication email/password for registration, sign-in, password reset, and sign-out. New registrations also create `users/{uid}` in Firestore with a buyer profile and server timestamps.
6. Create Firebase Storage and apply restrictive authenticated-user rules before enabling product image uploads.
7. Configure Cloud Messaging for Android and notification channel `wisesell_general`.
8. Enable Analytics only as appropriate for the privacy policy and user consent requirements.
9. Add SHA-1 and SHA-256 signing fingerprints for debug and release builds where required.

## Security
- Firebase client API keys identify the Firebase project; they are not substitutes for authorization.
- Enforce access with Firebase Auth, Firestore/Storage security rules, and backend authorization.
- Never commit service-account JSON, private signing keys, OpenAI API keys, or backend secrets.
- Send FCM from a trusted backend or Cloud Functions using server-side credentials.
- Obtain user consent for analytics and messaging where applicable.

## Build validation
Run `flutter pub get`, `flutter analyze`, and `flutter test`, then build a debug APK. A successful archive creation does not mean the app has been compiled or tested; those steps require Flutter and Android SDK tooling.

# Firebase setup checklist

## Android app identity
- Firebase project: `wisesell-ai-app`
- Android application ID: `wisesell.ai.app`
- Config file location: `android/app/google-services.json`

## Gradle integration
Generate the Android platform with `flutter create . --platforms=android`. Verify the Google Services plugin is applied using the current Firebase Android setup instructions for the generated Gradle version. Do not blindly replace generated Gradle files because plugin DSL versions vary by Flutter template.

## Firebase Console
1. Enable Email/Password in Authentication → Sign-in method.
2. Enable Phone only after configuring a supported SMS region and any required billing.
3. Create Firebase Storage and apply restrictive authenticated-user rules.
4. Configure Cloud Messaging for Android and notification channel `wisesell_general`.
5. Enable Analytics only as appropriate for the privacy policy and user consent requirements.
6. Add SHA-1 and SHA-256 signing fingerprints for debug and release builds where required.

## Security
- Firebase client API keys identify the Firebase project; they are not substitutes for authorization.
- Enforce access with Firebase Auth, Firestore/Storage security rules, and backend authorization.
- Never commit service-account JSON, private signing keys, OpenAI API keys, or backend secrets.
- Send FCM from a trusted backend or Cloud Functions using server-side credentials.
- Obtain user consent for analytics and messaging where applicable.

## Build validation
Run `flutter pub get`, `flutter analyze`, and `flutter test`, then build a debug APK. A successful archive creation does not mean the app has been compiled or tested; those steps require Flutter and Android SDK tooling.

# Firebase setup

## Project identity
- Firebase project: `wisesell-ai-app`
- Android application ID: `wisesell.ai.app`
- Android client config location: `android/app/google-services.json` (keep out of Git)

## Android setup
Generate the Android platform with `flutter create . --platforms=android` if needed. Apply the Google Services Gradle plugin according to the versions in the generated Gradle files and the current Firebase Android setup guide. Avoid copying stale Gradle snippets across Flutter versions.

## Console checklist
1. Open Firebase Authentication and enable Email/Password.
2. Create the Cloud Firestore database in the intended region.
3. Test `firestore.rules` in the Firebase Emulator Suite before deployment.
4. Add debug/release SHA fingerprints if later enabling Google sign-in or other fingerprint-dependent features.
5. Configure Storage separately before enabling uploads; no Storage rules are included yet.

## Deploy Firestore rules
After installing Firebase CLI and authenticating:
```sh
firebase use wisesell-ai-app
firebase deploy --only firestore:rules
```

## Security notes
- Firebase client configuration is not a substitute for authorization.
- Never commit service-account JSON, private signing keys, backend secrets or AI API keys.
- Orders are intentionally denied to clients until a trusted backend owns order creation and state transitions.
- Account type stored in a user document is not proof of verified seller status.

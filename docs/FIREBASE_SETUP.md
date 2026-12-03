# Firebase setup

## Verified project identity

The supplied Android Firebase client configuration identifies:

- Firebase project ID: `wisesell-ai-app`
- Firebase project number: `633643100669`
- Android application ID: `wisesell.ai.app`
- Android Firebase App ID: `1:633643100669:android:00cea2f19c1d664da49194`
- Client configuration path: `android/app/google-services.json`

The client configuration is intentionally excluded from Git. Do not commit it, service-account credentials, signing keys, or backend secrets.

## Android platform and Firebase Gradle integration

The Android platform is checked into this development branch. The Google Services Gradle plugin is declared in `android/settings.gradle.kts` at version `4.6.0`. The app module applies it only when `android/app/google-services.json` exists, allowing CI to build without exposing the private client configuration.

For a local Firebase-enabled build:

1. Download the Android client configuration for package `wisesell.ai.app` from the Firebase project.
2. Place it at `android/app/google-services.json`.
3. Confirm the file's `project_info.project_id` is `wisesell-ai-app` and its Android client package is `wisesell.ai.app`.
4. Run:

   ```sh
   flutter clean
   flutter pub get
   flutter build apk --debug
   ```

5. Install the APK on an Android device and verify Firebase initializes and Email/Password authentication reaches the intended project.

The Google Services plugin generates Android resources from the client configuration during the build. A successful CI build without that file validates Flutter/Android compilation only; it does not prove Firebase runtime initialization.

## Firebase Console checklist

1. In Authentication, enable Email/Password.
2. Confirm the Cloud Firestore database exists in the intended region.
3. Configure Cloud Storage and verify the bucket is `wisesell-ai-app.firebasestorage.app`.
4. Test Firestore and Storage rules with the Firebase Emulator Suite before deployment.
5. Add SHA fingerprints if enabling fingerprint-dependent sign-in providers.
6. Configure App Check for Android and validate the Play Integrity provider on a real app installation before enforcing it.
7. Configure FCM and test foreground/background notification delivery.

## Deploy security configuration

After reviewing emulator tests, installing Firebase CLI, and authenticating to the intended project:

```sh
firebase use wisesell-ai-app
firebase deploy --only firestore:rules,firestore:indexes,storage
```

Deploy Functions separately only after confirming the billing plan, runtime configuration, required secrets, and any scheduled-function billing implications:

```sh
firebase deploy --only functions
```

Do not run production deployment until the project owner explicitly approves it.

## Security notes

- Firebase client configuration is not a substitute for authorization.
- Never embed service-account credentials, private signing keys, Chapa secrets, or AI API keys in the mobile app.
- Orders, payment records, checkout requests, and administrative transitions must remain server-authorized.
- A user-editable account type is not proof of verified seller or administrator status.
- Confirm that the admin custom claim is issued only through a trusted Admin SDK process.

## Firebase-enabled GitHub Actions build

The Flutter CI job can consume the Android client configuration without committing it to the repository.

1. In the GitHub repository, open **Settings → Secrets and variables → Actions**.
2. Create a repository secret named `GOOGLE_SERVICES_JSON`.
3. Set its value to the complete contents of the Firebase Console's `google-services.json` for the Android package `wisesell.ai.app`.
4. Push a commit to `feature/flutter-firebase-foundation` (or rerun the workflow) to start CI.

When the secret is present, CI writes the file to `android/app/google-services.json`, validates the Firebase project ID and Android package, then builds the Android debug APK with the Google Services Gradle plugin enabled. When the secret is absent, CI reports that Firebase configuration was skipped and performs a normal Android build instead.

The secret value is not printed by the workflow and the generated JSON file is ignored by Git. Do not paste service-account private keys or other backend secrets into this setting.

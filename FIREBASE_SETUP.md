# Firebase setup — Spark (no-billing) mode

WiseSell is configured to target the Firebase Spark plan. Do not link a Cloud Billing account, upgrade to Blaze, or enable paid Google Cloud services. Spark requires no payment method. This guide intentionally excludes paid-service deployment.

## Project identity

- Firebase project: `wisesell-ai-app`
- Android application ID: `wisesell.ai.app`
- Firebase Android app ID: `1:633643100669:android:00cea2f19c1d664da49194`
- Android config file: `android/app/google-services.json`

The supplied Android configuration is already registered for this Firebase project. Keep `google-services.json` out of Git; CI may use the repository secret `GOOGLE_SERVICES_JSON`.

## Spark-compatible services

Use only these services for the no-billing configuration:

- **Firebase Authentication:** Email/password sign-in, registration, password reset, and sign-out. In Authentication → Sign-in method, enable Email/Password.
- **Cloud Firestore:** User profiles, products, seller applications, carts, and other client-accessible data, within the Spark free quota. Spark includes one free Firestore database per project, 1 GiB stored data, 50,000 document reads/day, 20,000 writes/day, 20,000 deletes/day, and 10 GiB/month outbound transfer. Quotas are shared at project level and reset on the documented schedule. Exceeding Spark quotas can make the affected service unavailable until the quota resets.
- **Firebase Hosting:** Static Flutter Web hosting within Spark's no-cost quotas. Build the web app first, then deploy Hosting only after reviewing the build output and target project.
- **Firebase Cloud Messaging, Analytics, and App Check:** These are no-cost Firebase products/features, subject to their individual limitations and responsible privacy/consent configuration.

Official plan and quota details:
- https://firebase.google.com/docs/projects/billing/firebase-pricing-plans
- https://firebase.google.com/docs/firestore/pricing
- https://firebase.google.com/docs/hosting/usage-quotas-pricing

## Services intentionally disabled in Spark mode

- **Cloud Storage for Firebase:** Not accessible on Spark. Firebase Storage API calls will fail on Spark. Do not initialize or use Storage uploads in the app. Product images must use externally hosted image URLs or another separately reviewed no-cost image host; do not store image bytes in Firestore.
- **Cloud Functions:** Deployment is not available on Spark. Keep Functions source for local development, CI compilation, and emulator tests only. Do not run `firebase deploy --only functions`.
- **Cloud Scheduler, Pub/Sub, Cloud Run, Secret Manager, and other paid Google Cloud services:** Do not enable or deploy these for this project under the no-billing requirement.
- **Phone/SMS Authentication:** Do not enable; SMS is billed.

Official restrictions:
- https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024
- https://firebase.google.com/docs/projects/billing/firebase-pricing-plans

## Firestore database and rules

1. In Firebase Console → Firestore Database, create the single default database if it does not already exist. Choose its location carefully; it cannot be changed after creation. Use production/locked mode.
2. Review `firestore.rules` and `firestore.indexes.json` before deployment.
3. After explicit project-owner approval, deploy only Firestore rules and indexes:
   ```bash
   firebase use wisesell-ai-app
   firebase deploy --only firestore:rules,firestore:indexes
   ```
4. New app registrations create `users/{uid}` with a buyer profile and server timestamps. The user profile rules restrict access to its owner.

Do not deploy Storage rules or Functions in Spark mode. Do not deploy Firestore rules to a live project without reviewing the diff and obtaining approval.

## Hosting (static web only)

The repository's `firebase.json` points Hosting at `build/web`. Build with Flutter before deploying. After confirming the Firebase Console still shows the Spark plan and reviewing the target project, Hosting can be deployed separately:

```bash
flutter build web --release
firebase use wisesell-ai-app
firebase deploy --only hosting
```

Hosting usage remains subject to Spark quotas. Do not add Cloud Functions rewrites or other server-backed Hosting features.

## App behavior under Spark

- Keep Authentication and direct Firestore client operations.
- Do not rely on callable Functions for checkout, payments, admin workflows, scheduled jobs, or AI orchestration. Those features must remain unavailable or be redesigned around a separately reviewed Spark-compatible approach before being presented as operational.
- Do not rely on Firebase Storage for product images. Use validated HTTPS image URLs.
- Keep privileged operations (seller approval, trusted order creation, payment verification, and admin claims) unavailable unless a secure trusted backend is provided. Never move service-account credentials or privileged secrets into the client.
- Do not store API secrets such as OpenAI or Chapa keys in Flutter code, Firestore client documents, or Git.

## CI and local validation

GitHub Actions may continue to run Flutter analysis/tests, Web compilation, Android debug compilation, and Firebase Functions TypeScript tests/builds. These are build checks only; they do not deploy Firebase services or prove live Firebase Console configuration.

Run local emulators for Firestore/Storage/Functions development where appropriate. Emulator tests do not create billable production resources.

## Billing safety checklist

- [ ] Firebase Console → Project settings / Usage and billing shows **Spark**.
- [ ] No Cloud Billing account is linked to this Google Cloud project.
- [ ] No paid Google Cloud APIs/services are enabled for this project.
- [ ] No Cloud Storage SDK uploads or Cloud Functions calls are enabled in the Spark app flow.
- [ ] Monitor Firestore and Hosting usage in Firebase Console.
- [ ] Reconfirm Spark status before any deployment.

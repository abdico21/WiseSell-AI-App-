# WiseSell Web build and Firebase Hosting

The Flutter Web entry point and Firebase Hosting target are configured. A real Firebase
Web app configuration is still required before the app can initialize Firebase in a browser.

## 1. Register the Web app

In Firebase Console for project `wisesell-ai-app`, open Project settings → Your apps.
Register a Web app named `WiseSell AI Web` if one is not already registered, then copy
the values from the Firebase SDK configuration object.

## 2. Build the web app

From the repository root, run the following command with the values from that config:

```sh
flutter build web --release \
  --dart-define=FIREBASE_API_KEY="YOUR_API_KEY" \
  --dart-define=FIREBASE_APP_ID="YOUR_WEB_APP_ID" \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID="633643100669" \
  --dart-define=FIREBASE_PROJECT_ID="wisesell-ai-app" \
  --dart-define=FIREBASE_AUTH_DOMAIN="YOUR_AUTH_DOMAIN" \
  --dart-define=FIREBASE_STORAGE_BUCKET="YOUR_STORAGE_BUCKET" \
  --dart-define=FIREBASE_MEASUREMENT_ID="YOUR_MEASUREMENT_ID"
```

Use the exact values in your Web app config. If the config does not include an optional
measurement ID, omit that define. The API key and other Firebase client settings are
browser-visible application configuration, not service-account credentials.

## 3. Deploy Hosting

After a successful build, authenticate the Firebase CLI and deploy Hosting only:

```sh
firebase login
firebase use wisesell-ai-app
firebase deploy --only hosting
```

The Hosting target serves `build/web` and rewrites application routes to `index.html`.
This configuration does not enable billing or deploy Cloud Functions. Confirm the Firebase
project and Hosting site before deploying.

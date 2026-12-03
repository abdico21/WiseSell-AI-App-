# WiseSell AI

Flutter mobile foundation for a social-commerce application.

## Current implementation
- Flutter Material 3 application shell
- Firebase initialization using native platform configuration
- Firebase Authentication: email/password registration, sign-in, password reset and sign-out
- Signed-in workspace landing page
- Seller verification application flow with immutable user submissions and administrator-controlled approval
- Seller product catalog with Firestore-backed listing, create/edit/delete, draft publishing controls and product photo uploads to Firebase Storage
- Buyer marketplace with published-product discovery, client-side name/description search, product detail view and add-to-cart flow
- Owner-scoped Firestore shopping cart storing product IDs and quantities only; product prices are re-read from Firestore
- Trusted Firebase callable checkout: authenticated mobile invocation, Android Play Integrity App Check initialization, current product-price snapshots, seller/currency order grouping, idempotency, cart clearing and tracked-stock reservations
- Optional seller inventory tracking with available-stock validation at checkout and a 30-minute unpaid-order reservation window
- Scheduled expiry function that releases reserved stock for unpaid orders after the reservation window
- Chapa v2 hosted checkout session creation from buyer order history, with server-only API secrets
- HMAC-SHA256 authenticated Chapa webhook, server-side payment verification and amount/currency/reference matching before marking an order paid
- Late payment quarantine for orders whose stock reservation has expired
- Twelve-agent collaboration registry, deterministic handoff planner and guarded OpenAI-powered text supervisor callable (Buyer Concierge, Seller Growth, Catalog & Merchandising, Social Commerce, Orders & Fulfillment, Insights/Quality/Trust, Digital Marketing, Social Media Marketing, Content Marketing, SEO, Video Marketing, Audio Marketing)
- Initial five-language registry for Amharic, Afaan Oromo, Tigrinya, Somali and Afar
- Eight-channel social-commerce registry for WhatsApp, Telegram, TikTok, Facebook, Instagram, X/Twitter, LinkedIn and YouTube
- Buyer purchase and seller sales history with order detail expansion and status display
- Seller fulfillment controls for paid orders, with server-enforced `processing` → `shipped` → `delivered` transitions, seller ownership checks and optional buyer-visible carrier/tracking details
- Firestore and Storage rules for user profiles, seller-owned products, approved-seller publishing and image uploads, seller applications, owner-scoped product images and buyer/seller order reads
- Checkout backend verifies seller approval before creating orders
- Mobile clients cannot directly create or modify orders

## Local setup
1. Install Flutter 3.x, Android Studio, Node.js 20 and Firebase CLI.
2. From the repository root, run `flutter create . --platforms=android` if the Android platform folder is absent.
3. Add Firebase Android configuration at `android/app/google-services.json` (never commit it).
4. Configure the Google Services Gradle plugin for the generated Gradle template.
5. Enable Email/Password in Firebase Authentication and register the Android app with Firebase App Check, configure Play Integrity, and add required signing fingerprints.
6. Run `flutter pub get`, `flutter analyze`, `flutter test`, then `flutter run`.
7. Install backend dependencies with `cd functions && npm install`, then build with `npm run build`.

## Seller approval workflow
1. A signed-in user submits one seller application at `sellerApplications/{uid}`. The application is readable by its owner and cannot be edited or deleted by the mobile client.
2. An administrator reviews the application outside the mobile app.
3. To approve a seller, an administrator creates `sellerProfiles/{uid}` with at least `{ status: 'approved', approvedAt: <server timestamp> }` using a trusted Firebase Admin SDK or Firebase Console.
4. The administrator may update the application document status to `approved` for the applicant's status screen. Client rules prohibit changing this document.
5. Product creation, publishing and new image uploads require an approved `sellerProfiles` record. Checkout also rejects orders from sellers without approval.

Existing sellers must be provisioned in `sellerProfiles` before they can create products, publish drafts or upload new product images after these rules are deployed. Never let the mobile client write seller profile approval records.

## Firebase deployment
Review `firestore.rules` and `storage.rules`, test both with the Firebase Emulator Suite, then deploy rules, indexes, Storage rules, callable checkout and the scheduled expiry function from the repository root with `firebase deploy --only firestore:rules,firestore:indexes,storage,functions`. Scheduled Functions may require the Firebase project to use the Blaze billing plan; confirm current billing requirements before deployment. The checkout and payment callables enforce App Check, so configure App Check before invoking them. Configure `CHAPA_SECRET_KEY` and `CHAPA_WEBHOOK_SECRET` using Firebase Functions secrets before deploying payment functions; see `functions/CHAPA_SETUP.md`. Configure `OPENAI_API_KEY` before deploying the AI supervisor; see `functions/README.md`.

## Not implemented yet
Chapa hosted checkout and verified payment webhooks are implemented in code but are not yet configured or deployed. The twelve-agent architecture, five-language registry and eight social-channel registry are implemented as authenticated backend configuration and deterministic routing foundations; the server-side text supervisor is implemented but requires the `OPENAI_API_KEY` Firebase Functions secret and deployment; translated UI/model outputs and external social account connections are not yet operational. Merchant onboarding, live payment acceptance, refunds, seller settlement, tax/shipping, push notifications, analytics events, social network integrations and autonomous external-action workflows are not implemented. Payment requires Chapa merchant credentials and Firebase secrets; see `functions/CHAPA_SETUP.md`. Late payments require manual reconciliation and are not fulfilled automatically. Product search is client-side. Campaign, analytics and AI tiles are UI placeholders. Social-channel account connections and publishing are not operational; see `docs/AGENT_AND_SOCIAL_COMMERCE_ARCHITECTURE.md` for the twelve-agent design, supported languages, channel requirements and rollout plan. No build or automated tests have been run in this environment.

Prices in the checkout function are rounded to two decimal places; currency-specific minor-unit handling needs a pricing policy. Never place service-account credentials, private keys, payment secrets or AI API keys in the mobile app. Use a trusted backend for privileged operations.

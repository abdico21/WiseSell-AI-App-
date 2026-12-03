# WiseSell administrator access

The administrator issue-review screen is visible only to authenticated users whose Firebase ID token contains the boolean custom claim `admin: true`. The callables `updateOrderIssueReview` and `reviewSellerApplication` independently check this claim on the server. Firestore rules grant administrators read access to order issues, issue event history, and seller applications. Seller profile writes remain server-only. Client applications cannot grant administrator access or write issue-review records.

## Provision an administrator

1. Confirm the person's identity and obtain their Firebase Authentication UID from the Firebase Console (Authentication → Users).
2. Use a trusted, access-controlled administrative environment with Firebase Admin SDK credentials for the **`wisesell-ai-app`** project. Do not put a service-account private key in the Flutter app, repository, chat, or a client-accessible file.
3. Run the following one-off Node.js script in that trusted environment, replacing the UID with the reviewed account UID:

```js
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

initializeApp({
  credential: applicationDefault(),
  projectId: 'wisesell-ai-app',
});

async function grantAdmin(uid) {
  const user = await getAuth().getUser(uid);
  const existingClaims = user.customClaims ?? {};
  await getAuth().setCustomUserClaims(uid, {
    ...existingClaims,
    admin: true,
  });
  console.log(`Administrator claim granted to UID: ${uid}`);
}

const uid = process.argv[2];
if (!uid) throw new Error('Usage: node grant-admin.js FIREBASE_AUTH_UID');
grantAdmin(uid).catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
```

4. Ask the administrator to sign out and sign back in, or refresh their ID token. The WiseSell dashboard refreshes the token before deciding whether to display the administrator entry.
5. Verify that the administrator can open **Administrator review**, while an ordinary account cannot.

## Revoke administrator access

In the same trusted environment, remove only the `admin` claim while preserving other custom claims:

```js
const user = await getAuth().getUser(uid);
const claims = { ...(user.customClaims ?? {}) };
delete claims.admin;
await getAuth().setCustomUserClaims(uid, claims);
```

The affected user must refresh their ID token for the client UI to reflect the change. The server callable and Firestore rules enforce the claim independently of the UI.

## Seller verification review

Administrators can open **Seller verification review** from the WiseSell dashboard. The screen lists pending applications and supports approval or rejection with a required 10–1000 character review note. The `reviewSellerApplication` callable enforces the admin claim and only reviews applications in `pending` status. Approval creates the server-owned `sellerProfiles/{uid}` record required for seller product publishing and checkout eligibility. Rejection records the decision and note without creating a seller profile. Applicants can see the outcome and rejection note in their Seller verification screen.

## Operational boundaries

- Grant the claim only to individually approved staff accounts; custom claims are privileged access.
- Keep Admin SDK credentials outside the repository and client application.
- Review actions require a note of 10–1000 characters and are recorded in the issue's `events` subcollection.
- Resolving an issue records the administrative decision only. It does not refund a payment, cancel an order, or adjust inventory.
- This document does not provision an administrator or deploy any Firebase resources. No account has been granted access by committing this setup guide.

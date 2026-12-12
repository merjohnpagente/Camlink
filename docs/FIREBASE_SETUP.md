# Firebase setup

CamLink uses Firebase for **Authentication**, **Firestore** (camera registry, pairing codes, WebRTC signaling text) and **Cloud Messaging**. The free Spark plan is enough. No video or audio goes through Firebase.

## 1. Create the project

1. Open <https://console.firebase.google.com> → **Add project** (Analytics optional).
2. **Build → Authentication → Get started → Sign-in method → Email/Password → Enable.**
3. **Authentication → Sign-in method → Google → Enable** (pick a support email, **Save**). This turns on "Continue with Google". No SHA-1 is needed because the app uses Firebase's browser sign-in flow.
4. **Build → Firestore Database → Create database** (production mode, any region near you).

## 2. Deploy the security rules

The rules in [`firestore.rules`](../firestore.rules) are required. They make sure that:

- only the camera owner can change a camera or approve viewers,
- only approved viewers can read a camera or open a signaling session,
- pairing codes are unlistable, expire, and can be claimed once.

```bash
npm i -g firebase-tools
firebase login
firebase use --add            # pick your project
firebase deploy --only firestore:rules
```

Or paste the file into **Firestore → Rules** in the console and **Publish**.

## 3. Connect the app (`flutterfire configure`)

```bash
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android --android-package-name=com.camlink.camlink
```

This overwrites `lib/firebase_options.dart` and registers the Android app. (You do not need `google-services.json` or the Gradle Google-services plugin because options are passed from Dart.)

Until you do this, CamLink shows a **Firebase is not configured** screen instead of pretending to work.

### Debug signing / SHA-1

Email/password auth and Firestore do not require SHA-1 fingerprints. Add them only if you later enable Google sign-in or phone auth.

## 4. Cloud Messaging (optional alerts)

Devices register their FCM token in `users/{uid}.fcmTokens` once notifications are allowed. **Receiving** needs nothing more. **Sending** (e.g. "viewer asked to pair") must come from a trusted server. A minimal Cloud Function example (requires the Blaze plan):

```js
// functions/index.js
const { onDocumentUpdated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
admin.initializeApp();

exports.pairingRequested = onDocumentUpdated("pairingSessions/{id}", async (event) => {
  const after = event.data.after.data();
  const before = event.data.before.data();
  if (before.status === "pending" && after.status === "requested") {
    const user = await admin.firestore().doc(`users/${after.ownerUid}`).get();
    const tokens = (user.data() || {}).fcmTokens || [];
    if (tokens.length) {
      await admin.messaging().sendEachForMulticast({
        tokens,
        notification: {
          title: "Pairing request",
          body: `${after.viewerName} wants to watch ${after.cameraName}`,
        },
      });
    }
  }
});
```

The app works without this; pairing requests still appear in-app.

## 5. Fully local (no internet) with the Firebase Emulator Suite

Streaming itself is peer-to-peer, but Firestore signaling needs a reachable backend. To run everything on your Wi-Fi:

```bash
firebase emulators:start      # uses firebase.json (auth :9099, firestore :8080, bound to 0.0.0.0)
```

On **both phones**: **Settings → Streaming preferences → Firebase Emulator host** = the LAN IP of the computer (e.g. `192.168.1.20`), save, and **restart the app**. Create accounts inside the emulator (they are separate from your real project). Android must allow cleartext traffic to the emulator host; for a debug build add `android:usesCleartextTraffic="true"` to `<application>` in `android/app/src/main/AndroidManifest.xml`.

The emulator is for development and LAN demos only — it has no real security.

## Data model

```
users/{uid}                    displayName, email, fcmTokens[]
cameras/{cameraId}             ownerUid, name, status, heartbeat, lastActive,
                               authorizedViewers[], viewerNames{uid:name}
cameras/{id}/sessions/{sid}    viewerUid, viewerName, state, offer, answer
cameras/{id}/sessions/{sid}/candidates/{auto}   from, candidate, sdpMid, sdpMLineIndex
pairingSessions/{id}           cameraId, cameraName, ownerUid, status, expiresAt,
                               viewerUid, viewerName     (id = 192-bit secret in the QR)
```

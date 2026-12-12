# CamLink

Turn Android phones you own into live security cameras. One phone is the **Camera**, another is the **Viewer**. Pair with a QR code, watch live video, listen, talk back, record and take snapshots.

- Flutter / Dart, Android only
- WebRTC (`flutter_webrtc`) for real-time audio and video, peer-to-peer
- Firebase **Auth**, **Firestore** (registry + signaling text only) and **FCM**
- QR pairing (`qr_flutter`, `mobile_scanner`)
- Local recording, playback, export
- Free / open-source dependencies only, no paid SDKs

> Firebase never carries video or audio. It only stores accounts, camera registry, short-lived pairing codes and WebRTC offer/answer/ICE text.

## Features

| Area | What it does |
|---|---|
| Auth + onboarding | 3-step onboarding, email/password sign-in, register, password reset |
| Camera mode | Rear camera by default, front/rear switch, mic mute, visible **STREAMING** badge, always-visible **Stop streaming**, connected-viewer list, battery + storage, Android foreground service (camera + microphone types) with a persistent notification |
| Viewer mode | Real WebRTC video + audio, speaker mute, **two-way talk**, record, snapshot, remote camera switch, full screen, connection quality from real stats, graceful offline / reconnect states |
| Pairing | Camera shows a single-use QR code (5 min, 192-bit random id). Viewer scans it; the camera owner must **approve** on the camera phone |
| Recordings | Chronological list, thumbnails, playback, export (share), delete, storage usage |
| Settings | Account, camera permissions, video quality, streaming preferences (STUN / TURN / LAN emulator), storage, authorized viewers, active sessions, disconnect all, theme, notifications, about |
| Design | `design.md` system: Inter, dark default + light theme, 8-pt spacing, Lucide line icons, 12–18 px radii, 150–250 ms motion |

Honesty rules enforced in code: no fake feeds (video only renders when the peer connection is really `connected`), online status comes from a heartbeat that goes stale, camera/mic never start without the user tapping **Start streaming**, the viewer's mic is only opened while **Talk** is on.

## Architecture

```
lib/
  core/            design tokens, theme, icons, config (STUN/TURN, quality), utils
  domain/models/   CameraDevice, PairingSession, StreamSession, RecordingItem, ...
  data/
    repositories/  Auth, Camera, Pairing, Signaling, Recording, Activity (Firestore / disk)
    services/      CameraPublisher + ViewerConnection (WebRTC), foreground service,
                   permissions, notifications (FCM), device info, live recorder
  presentation/
    state/         ChangeNotifier controllers (Provider)
    widgets/       reusable UI (buttons, tiles, status, states, controls)
    screens/       auth, shell, home, cameras, camera_mode, live, recordings, settings
```

### Streaming flow

```
Viewer                       Firestore (signaling only)                 Camera
  | create sessions/{id} state=requested  ->                               |
  |                                          <- listens, creates peer      |
  |                          <- offer (SDP) written, state=offered         |
  | setRemote(offer), createAnswer                                         |
  | answer (SDP) written, state=answered ->                                |
  | <------------- ICE candidates both ways (candidates subcollection) --->|
  | <======= WebRTC media: video + audio (+ viewer mic) peer-to-peer =====>|
  | <---- data channel "control": status, talk on/off, switch camera ----->|
```

- STUN by default; optional self-hosted TURN (coturn) for the internet — [`docs/TURN_SETUP.md`](docs/TURN_SETUP.md).
- Connection recovery: viewer retries with back-off (2, 4, 8, 16, 30 s, max 5) and only while the camera heartbeat is fresh; the camera drops dead peers after a 15 s grace period.
- Two-way audio: the camera offers an audio `sendrecv` transceiver; the viewer attaches its microphone with `replaceTrack` only while Talk is on.

## Setup

1. **Firebase** — follow [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md) (project, Auth, Firestore, rules, `flutterfire configure`).
2. **Android host project** (generated, not committed):
   ```bash
   bash tool/bootstrap_android.sh      # flutter create + manifest + MainActivity + minSdk 24
   flutter pub get
   flutter run                         # on a physical Android 8+ phone
   ```
3. Install on **two phones** (camera + viewer). Both need a Firebase account; they can be the same account.

### GitHub Actions

`.github/workflows/ci.yml` generates the Android project, runs `flutter analyze`, `flutter test` and builds a release APK (artifact `camlink-release-apk`). To bake your Firebase config into CI builds, add a repository secret `FIREBASE_OPTIONS_DART_B64` = `base64 -w0 lib/firebase_options.dart`. Without it, the APK builds but opens a "Firebase is not configured" screen.

## Try it on two phones

1. Phone A: sign in → **Cameras → Set up as camera** → name it → **Start streaming** (allow camera, microphone, notifications).
2. Phone A: **Add viewer** shows the QR code.
3. Phone B: sign in → **Home → Add camera** → scan the code.
4. Phone A: **Approve**.
5. Phone B: open the camera → live video + audio. Try Sound, Talk, Record, Snapshot, Switch, full screen.
6. Stop streaming on Phone A → Phone B shows "Camera offline" within ~1 minute (heartbeat timeout) or immediately if the session ends.

## Known limits

- Signaling uses Firestore, so even "local Wi-Fi" streaming needs Firebase reachable. For a fully offline LAN, run the Firebase Emulator Suite on a LAN machine and set its address in **Settings → Streaming preferences** (see Firebase doc).
- Capture goes through `flutter_webrtc` (Android Camera2) rather than a separate CameraX plugin, because WebRTC needs to own the camera pipeline.
- Recording uses `flutter_webrtc`'s native recorder (MP4: remote video + audio played on the viewer phone).
- Push notifications: devices register FCM tokens; **sending** pushes requires a trusted server (e.g. a Cloud Function, which needs Firebase's Blaze plan). In-app activity and pairing requests work without it.
- Android may restrict long background camera use on some vendors' battery managers; exempt CamLink from battery optimisation on the camera phone.
- Android only; iOS is out of scope.

## License

Application code: your choice. Inter typeface: SIL Open Font License (`assets/fonts/Inter-LICENSE.txt`).

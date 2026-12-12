<p align="center">
  <img src="assets/brand/icon.svg" width="120" alt="CamLink viewfinder logo">
</p>

<h1 align="center">CamLink</h1>

<p align="center">
  <em>The phones you own. Your own cameras. No cloud video.</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-Android%208%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android 8+">
  <img src="https://img.shields.io/badge/built%20with-Flutter-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Built with Flutter">
  <img src="https://img.shields.io/badge/video-WebRTC%20peer--to--peer-101110?style=flat-square" alt="WebRTC peer-to-peer">
  <img src="https://img.shields.io/badge/signaling-Firebase-FFCA28?style=flat-square&logo=firebase&logoColor=101110" alt="Firebase signaling">
  <a href="https://github.com/merjohnpagente/Camlink/actions/workflows/ci.yml"><img src="https://github.com/merjohnpagente/Camlink/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
</p>

<p align="center">
  <a href="https://github.com/merjohnpagente/Camlink/actions"><img src="assets/readme/get-apk.svg" alt="Get the APK from GitHub Actions" width="760"></a>
</p>

<p align="center">
  <img src="assets/readme/hero.svg" width="880" alt="A camera phone and a viewer phone connected peer-to-peer.">
</p>

<p align="center">
  <strong>Watch, listen and talk to your cameras from another phone.</strong><br>
  <strong>Live video &middot; two-way audio &middot; recording &middot; snapshots</strong><br>
  <sub>Pair once with a QR code. Every viewer must be approved on the camera phone.</sub>
</p>

---

## How it works

| | | |
|---|---|---|
| **1. Set up a camera** | **2. Pair a viewer** | **3. Watch live** |
| On the spare phone: sign in, name the camera and allow camera + microphone. | The camera shows a single-use QR code. The viewer scans it, then the camera owner approves. | Live video and sound on the viewer phone. Talk back, record, snapshot or switch lens. |

## What you get

- **Live video and audio, peer-to-peer.** WebRTC carries the media; Firebase only carries the connection text.
- **Two-way talk.** The viewer's microphone opens only while *Talk* is on.
- **Recordings and snapshots.** Saved on the viewer phone, playable in the app, exportable through Android share.
- **Quality from real stats.** Signal bars, route (direct / relayed), latency and bitrate come from the actual peer connection.
- **Honest states.** No fake feeds: video renders only while the connection is really connected. Online status goes stale from a heartbeat.
- **Approved viewers only.** The camera owner approves every viewer, and can revoke access at any time.
- **Nothing hidden.** The camera phone always shows a streaming badge and a persistent notification while active.

| Who | Uses | Needs |
|---|---|---|
| **Camera phone** | The CamLink app | Android 8+, camera + microphone, a Firebase account |
| **Viewer phone** | The CamLink app | Android 8+, a Firebase account |
| **Firebase** | Auth, camera registry, pairing codes, signaling text | A project (see [Setup](#setup)) |

## Features

| Area | What it does |
|---|---|
| Auth + onboarding | 3-step onboarding, email/password sign-in, register, password reset |
| Camera mode | Rear camera by default, front/rear switch, mic mute, visible **STREAMING** badge, always-visible **Stop streaming**, connected-viewer list, battery + storage, Android foreground service (camera + microphone types) with a persistent notification |
| Viewer mode | Real WebRTC video + audio, speaker mute, **two-way talk**, record, snapshot, remote camera switch, full screen, connection quality from real stats, graceful offline / reconnect states |
| Pairing | Camera shows a single-use QR code (5 min, 192-bit random id). Viewer scans it; the camera owner must **approve** on the camera phone |
| Recordings | Chronological list, thumbnails, playback, export (share), delete, storage usage |
| Settings | Account, camera permissions, video quality, streaming preferences (STUN / TURN / LAN emulator), storage, authorized viewers, active sessions, disconnect all, theme, notifications, about |

## Design

CamLink uses one design system across every screen (`docs/design.md`): Inter, an 8-point spacing scale, Lucide line icons, 12–18 px radii and 150–250 ms motion. The default theme is dark; light is a full alternative.

| Token | Dark (default) | Light |
|---|---|---|
| Background | `#101110` | `#F5F6F2` |
| Surface | `#191B19` | `#FFFFFF` |
| Elevated | `#222522` | `#EDEFE9` |
| Primary text | `#F4F5F2` | `#171A17` |
| Secondary text | `#969B94` | `#777D75` |
| Muted text | `#686E67` | `#9A9F97` |
| Accent | `#B5D98B` | `#607D46` |
| Success / warning / error | `#7CB98A` / `#D9AC62` / `#D97878` | `#4F8F5F` / `#9C7220` / `#B04848` |
| Divider | `#2B2E2A` | `#E2E5DE` |

The brand mark is a viewfinder: four brackets and one focus dot. The splash locks focus, then opens like a camera aperture into the app. It stays dark in both themes to match the native launch screen, and honours Android's reduce-motion setting.

## Architecture

```text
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

### Class overview

```mermaid
classDiagram
    direction LR

    class AuthController
    class CamerasController
    class CameraModeController
    class LiveViewController
    class RecordingsController
    class ActivityController

    class AuthRepository
    class CameraRepository
    class PairingRepository
    class SignalingRepository
    class RecordingRepository
    class ActivityRepository

    class CameraPublisher
    class ViewerConnection
    class LiveRecorder
    class ForegroundStreamService
    class PermissionService
    class NotificationService
    class DeviceInfoService

    class CameraDevice
    class PairingSession
    class StreamSession
    class ConnectedViewer
    class RecordingItem
    class ActivityItem
    class ConnectionQuality

    AuthController --> AuthRepository
    AuthController --> NotificationService
    CamerasController --> CameraRepository
    CamerasController --> RecordingRepository
    CameraModeController --> CameraPublisher
    CameraModeController --> PairingRepository
    CameraModeController --> ForegroundStreamService
    CameraModeController --> PermissionService
    LiveViewController --> ViewerConnection
    LiveViewController --> SignalingRepository
    LiveViewController --> LiveRecorder
    LiveViewController --> RecordingRepository
    RecordingsController --> RecordingRepository
    ActivityController --> ActivityRepository

    CamerasController ..> CameraDevice
    CameraModeController ..> StreamSession
    CameraModeController ..> ConnectedViewer
    PairingRepository ..> PairingSession
    RecordingsController ..> RecordingItem
    ActivityController ..> ActivityItem
    LiveViewController ..> ConnectionQuality
```

### Streaming flow

```text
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

- STUN by default; optional self-hosted TURN (coturn) for the internet: [`docs/TURN_SETUP.md`](docs/TURN_SETUP.md).
- Connection recovery: the viewer retries with back-off (2, 4, 8, 16, 30 s, max 5) and only while the camera heartbeat is fresh; the camera drops dead peers after a 15 s grace period.
- Two-way audio: the camera offers an audio `sendrecv` transceiver; the viewer attaches its microphone with `replaceTrack` only while Talk is on.

## Develop in Acode, build in GitHub

1. Open the repo folder in **Acode**, edit `lib/`, `test/` or `pubspec.yaml` — no Flutter SDK needed on the phone.
2. Commit and push (Acode Git, the GitHub app or the web UI).
3. Open **GitHub → Actions**. The `CI` workflow runs `flutter analyze`, `flutter test` and `flutter build apk --release`.
4. When it is green: open the run → **Artifacts** → download `camlink-release-apk` → unzip → `app-release.apk`.
5. Copy the APK to the phone, tap it and allow *Install unknown apps* if Android asks.

Manual re-run: **Actions → CI → Run workflow** (`workflow_dispatch`).

The `android/` folder is generated in CI by `flutter create` (see `tool/bootstrap_android.sh`), so it is not committed. That keeps the repo SDK-version agnostic while CI pins a stable Flutter release.

### Firebase config for CI builds

Without config, the APK still builds but opens the "Firebase is not configured" setup screen. To bake it in, add a repository secret:

```text
FIREBASE_OPTIONS_DART_B64 = base64 -w0 lib/firebase_options.dart
```

## Setup

1. **Firebase** — follow [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md) (project, Auth, Firestore, rules, `flutterfire configure`).
2. **Android host project** (generated, not committed):
   ```bash
   bash tool/bootstrap_android.sh      # flutter create + manifest + MainActivity + minSdk 24
   flutter pub get
   flutter run                         # on a physical Android 8+ phone
   ```
3. Install on **two phones** (camera + viewer). Both need a Firebase account; they can be the same account.

## Try it on two phones

1. Phone A: sign in → **Cameras → Set up as camera** → name it → **Start streaming** (allow camera, microphone, notifications).
2. Phone A: **Add viewer** shows the QR code.
3. Phone B: sign in → **Home → Add camera** → scan the code.
4. Phone A: **Approve**.
5. Phone B: open the camera → live video + audio. Try Sound, Talk, Record, Snapshot, Switch and full screen.
6. Stop streaming on Phone A → Phone B shows "Camera offline" within ~1 minute (heartbeat timeout) or immediately if the session ends.

## Signing

The CI APKs are **debug-signed** by Flutter's auto-generated debug key. That is fine for sideloading and GitHub artifact distribution; the Play Store rejects debug-signed apps.

For a real signed release: create a keystore on a machine with a JDK, keep it outside the repo, add the values as GitHub Secrets and reference them from `android/app/build.gradle.kts` with a `signingConfigs.release` block. Never commit the `.jks` file or its passwords.

## What is tested vs not

**Tested in CI:** `flutter analyze`, unit tests (pairing payload parsing, secure token generation, connection-quality thresholds, formatters, splash timing and reduced motion) and a release APK build.

**Not yet verified on real hardware:** QR scanning, live WebRTC video/audio between two phones, TURN relay over the internet, reconnect recovery, recording/export playback, and background foreground-service behaviour on vendor Android builds. A successful compile does not mean those flows work end-to-end.

## Known limits

- Signaling uses Firestore, so even "local Wi-Fi" streaming needs Firebase reachable. For a fully offline LAN, run the Firebase Emulator Suite on a LAN machine and set its address in **Settings → Streaming preferences** (see the Firebase doc).
- Capture goes through `flutter_webrtc` (Android Camera2) rather than a separate CameraX plugin, because WebRTC needs to own the camera pipeline.
- Recording uses `flutter_webrtc`'s native recorder (MP4: remote video + audio played on the viewer phone).
- Push notifications: devices register FCM tokens; **sending** pushes requires a trusted server (e.g. a Cloud Function, which needs Firebase's Blaze plan). In-app activity and pairing requests work without it.
- Android may restrict long background camera use on some vendors' battery managers; exempt CamLink from battery optimisation on the camera phone.
- Android only; iOS is out of scope.

## License

Application code: your choice. Inter typeface: SIL Open Font License (`assets/fonts/Inter-LICENSE.txt`). Lucide icons: ISC.

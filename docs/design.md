CamLink — Product Design System

1. Product Overview

CamLink is a premium mobile CCTV application that transforms authorized Android smartphones into remotely accessible security cameras.

Users can connect multiple Android devices, view live camera feeds, listen to live audio, communicate through two-way audio, and manage recordings through one centralized mobile application.

The product should feel like a professionally designed commercial security application, not a generic template or AI-generated dashboard.

2. Design Philosophy

Design direction: Minimalist, Premium, Functional, Professional.

Visual references:

- Apple-inspired simplicity
- Professional security monitoring software
- Modern fintech application layouts
- High-end mobile product interfaces

Prioritize:

- Clear visual hierarchy
- Excellent spacing
- Consistent alignment
- Functional layouts
- Readable typography
- Subtle interactions
- Consistent iconography

Avoid:

- Excessive gradients
- Neon glow effects
- Unnecessary glassmorphism
- Random decorative circles
- Oversized headings
- Excessive rounded cards
- Unnecessary statistics
- Generic AI-generated dashboard patterns
- Emoji used as interface icons

3. Color System

Dark Theme (Default):

- Background: #101110
- Surface: #191B19
- Elevated Surface: #222522
- Primary Text: #F4F5F2
- Secondary Text: #969B94
- Muted Text: #686E67
- Accent: #B5D98B
- Success: #7CB98A
- Warning: #D9AC62
- Error: #D97878
- Divider: #2B2E2A

Light Theme:

- Background: #F5F6F2
- Surface: #FFFFFF
- Primary Text: #171A17
- Secondary Text: #777D75
- Accent: #607D46

Use the accent color sparingly.

4. Typography

Primary font: Inter.

Typography scale:

- Display: 30px / Bold
- Screen Title: 25px / Semibold
- Section Title: 18px / Semibold
- Body: 14px / Regular
- Secondary: 12px / Regular
- Small Labels: 11px / Medium

Use consistent typography across every screen.

5. Layout System

- Use an 8-point spacing system.
- Screen horizontal padding: 20px.
- Standard component spacing: 16px.
- Section spacing: 28px.
- Button height: 50–54px.
- Input height: 52px.
- Use consistent corner radii between 12px and 18px.
- Keep layouts uncluttered.
- Respect Android safe areas and system navigation.

6. Navigation

Use a bottom navigation bar with four primary destinations:

1. Home
2. Cameras
3. Recordings
4. Settings

Use Lucide-style line icons.

The active destination should use the accent color. Inactive icons should use muted neutral colors.

7. Home Dashboard

Header:

- CamLink wordmark
- User profile avatar
- Notification icon

Main content:

- Greeting and short contextual subtitle
- Active camera summary
- Camera grid or camera list
- Add Camera action
- Recent activity

Camera card:

- Camera preview thumbnail
- Camera name
- Connection status
- Last active information
- Quick view action

Never fabricate camera status or connection information.

8. Live Camera Screen

This is the most important screen.

Video area:

- Large live video preview
- Camera name
- Visible LIVE indicator when actually streaming
- Connection quality indicator
- Full-screen control

Controls:

- Microphone mute/unmute
- Speaker audio mute/unmute
- Two-way talk
- Record
- Snapshot
- Switch camera
- Disconnect

Use clear icon buttons with accessible labels.

Two-way audio must use authorized microphone and speaker access.

Recording must display a visible recording indicator.

Camera streaming must remain visible and controllable on the camera device.

9. Camera Pairing

Create a clean QR-based pairing workflow.

Steps:

1. Open CamLink on the camera phone.
2. Select Set Up as Camera.
3. Grant camera and microphone permissions.
4. Display a pairing QR code.
5. Open the viewer phone.
6. Select Add Camera.
7. Scan the QR code.
8. Camera owner approves the connection.
9. Display the newly connected camera.

Pairing codes must be temporary and securely validated.

10. Camera Device Screen

Provide two device modes:

CAMERA MODE:

- Camera preview
- Streaming status
- Connected viewer information
- Microphone status
- Stop streaming button
- Battery and storage information

VIEWER MODE:

- Available authorized cameras
- Live preview
- Connection status
- View camera action

Do not implement hidden camera or microphone access.

11. Recordings Screen

- Chronological recording list
- Video thumbnail
- Camera name
- Recording date and time
- Duration
- Playback
- Delete
- Export

Display empty states when no recordings exist.

12. Settings

Sections:

Account:

- Profile
- Password
- Sign out

Camera:

- Camera permissions
- Microphone permissions
- Video quality
- Streaming preferences

Storage:

- Local storage usage
- Recording management

Privacy:

- Authorized viewers
- Active sessions
- Disconnect all sessions

Application:

- Theme
- Notifications
- About CamLink

13. Interaction Design

Use subtle transitions:

- 150–250ms transitions
- Smooth page navigation
- Subtle button feedback
- Loading indicators
- Clear success and error messages

Avoid excessive animations.

14. Empty and Error States

Create polished states for:

- No cameras connected
- Camera offline
- Connecting to camera
- Poor network connection
- Permission denied
- No recordings
- Camera disconnected

Never display fake live camera feeds or pretend a disconnected device is online.

15. Accessibility

- Minimum 44px touch targets
- Readable text contrast
- Clear control labels
- Screen reader support
- Accessible button states
- Support Android display scaling

16. Final Design Quality Standard

Every screen must look like part of one carefully designed commercial product.

Maintain consistency in:

- Spacing
- Typography
- Colors
- Components
- Icon sizes
- Navigation
- Interaction patterns

The final result should be minimal, premium, realistic, polished, and production-ready.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/repositories/camera_repository.dart';
import '../../../data/services/notification_service.dart';
import '../../../data/services/permission_service.dart';
import '../../../domain/models/camera_device.dart';
import '../../state/auth_controller.dart';
import '../../state/camera_mode_controller.dart';
import '../../state/recordings_controller.dart';
import '../../widgets/buttons.dart';
import '../../widgets/helpers.dart';
import '../../widgets/inputs.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_widgets.dart';

/// Shared scaffold for every settings sub page.
class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: ClIconButton(
            icon: AppIcons.back,
            label: 'Back',
            onPressed: () => Navigator.pop(context)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.screenH, Space.s, Space.screenH, Space.xxl),
        children: children,
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      label: title,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: Space.l, vertical: Space.m),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.text.bodyMedium),
                      if (subtitle != null)
                        Text(subtitle!, style: context.text.bodySmall),
                    ],
                  ),
                ),
                if (selected)
                  Icon(AppIcons.check, size: 20, color: c.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Profile

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: context.read<AuthController>().displayName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return _SettingsPage(title: 'Profile', children: [
      Center(child: Avatar(initials: auth.initials, size: 64)),
      const SizedBox(height: Space.xxl),
      ClTextField(label: 'Name', controller: _name),
      const SizedBox(height: Space.l),
      InfoRow(
          icon: AppIcons.mail, label: 'Email', value: auth.user?.email ?? '—'),
      const SizedBox(height: Space.xxl),
      ClButton(
        label: 'Save changes',
        loading: auth.busy,
        onPressed: () async {
          if (_name.text.trim().isEmpty) return;
          final ok = await auth.updateName(_name.text);
          if (context.mounted) {
            showToast(context, ok ? 'Profile updated' : (auth.error ?? 'Could not save'),
                error: !ok);
          }
        },
      ),
    ]);
  }
}

// --------------------------------------------------------------- Password

class PasswordPage extends StatefulWidget {
  const PasswordPage({super.key});
  @override
  State<PasswordPage> createState() => _PasswordPageState();
}

class _PasswordPageState extends State<PasswordPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return _SettingsPage(title: 'Password', children: [
      Form(
        key: _form,
        child: Column(
          children: [
            ClTextField(
              label: 'Current password',
              controller: _current,
              obscure: true,
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Enter your current password' : null,
            ),
            const SizedBox(height: Space.l),
            ClTextField(
              label: 'New password',
              controller: _next,
              obscure: true,
              validator: (v) =>
                  (v == null || v.length < 6) ? 'Use at least 6 characters' : null,
            ),
            const SizedBox(height: Space.l),
            ClTextField(
              label: 'Confirm new password',
              controller: _confirm,
              obscure: true,
              validator: (v) => v != _next.text ? 'Passwords do not match' : null,
            ),
          ],
        ),
      ),
      if (auth.error != null) ...[
        const SizedBox(height: Space.l),
        InlineBanner(message: auth.error!, kind: StatusKind.error),
      ],
      const SizedBox(height: Space.xxl),
      ClButton(
        label: 'Update password',
        loading: auth.busy,
        onPressed: () async {
          if (!_form.currentState!.validate()) return;
          final ok = await auth.changePassword(_current.text, _next.text);
          if (ok && context.mounted) {
            showToast(context, 'Password updated');
            Navigator.pop(context);
          }
        },
      ),
    ]);
  }
}

// ------------------------------------------------------------ Permissions

class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key, required this.camera});
  final bool camera;
  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage>
    with WidgetsBindingObserver {
  PermState? _state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await context.read<PermissionService>().status();
    if (!mounted) return;
    setState(() => _state = widget.camera ? s.camera : s.microphone);
  }

  Future<void> _request() async {
    final svc = context.read<PermissionService>();
    final s = widget.camera
        ? await svc.requestCamera()
        : await svc.requestMicrophone();
    if (mounted) setState(() => _state = s);
  }

  @override
  Widget build(BuildContext context) {
    final cam = widget.camera;
    final s = _state;
    final granted = s == PermState.granted;
    return _SettingsPage(
      title: cam ? 'Camera permission' : 'Microphone permission',
      children: [
        InfoRow(
          icon: cam ? AppIcons.camera : AppIcons.mic,
          label: 'Android permission',
          value: s == null
              ? '…'
              : granted
                  ? 'Allowed'
                  : s == PermState.permanentlyDenied
                      ? 'Blocked'
                      : 'Not allowed',
        ),
        const SizedBox(height: Space.l),
        Text(
          cam
              ? 'The camera is used to stream from a camera phone and to scan pairing codes. It never turns on in the background without the streaming notification.'
              : 'The microphone is used to stream sound from a camera phone and for two-way talk on a viewer phone. On a viewer phone it is only open while you are talking.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: Space.xxl),
        if (!granted && s != null)
          ClButton(
            label: s == PermState.permanentlyDenied
                ? 'Open Android settings'
                : 'Allow',
            onPressed: s == PermState.permanentlyDenied
                ? () => context.read<PermissionService>().openSettings()
                : _request,
          )
        else if (granted)
          ClButton(
            label: 'Manage in Android settings',
            kind: ClButtonKind.secondary,
            onPressed: () => context.read<PermissionService>().openSettings(),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Quality

class VideoQualityPage extends StatelessWidget {
  const VideoQualityPage({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfig>();
    return _SettingsPage(title: 'Video quality', children: [
      Text(
          'Applies to this phone when it streams as a camera. Lower quality uses less bandwidth and battery.',
          style: context.text.bodySmall),
      const SizedBox(height: Space.xl),
      SettingsSection(title: 'Resolution', children: [
        for (final q in VideoQuality.values)
          _ChoiceTile(
            title: q.label,
            subtitle: q.detail,
            selected: config.quality == q,
            onTap: () => config.setQuality(q),
          ),
      ]),
      const SizedBox(height: Space.l),
      Text('Takes effect the next time streaming starts.',
          style: context.text.bodySmall),
    ]);
  }
}

// ------------------------------------------------------ Streaming prefs

class StreamingPrefsPage extends StatefulWidget {
  const StreamingPrefsPage({super.key});
  @override
  State<StreamingPrefsPage> createState() => _StreamingPrefsPageState();
}

class _StreamingPrefsPageState extends State<StreamingPrefsPage> {
  late final TextEditingController _stun;
  late final TextEditingController _turn;
  late final TextEditingController _turnUser;
  late final TextEditingController _turnPass;
  late final TextEditingController _emulator;

  @override
  void initState() {
    super.initState();
    final c = context.read<AppConfig>();
    _stun = TextEditingController(text: c.stunUrl);
    _turn = TextEditingController(text: c.turnUrl);
    _turnUser = TextEditingController(text: c.turnUsername);
    _turnPass = TextEditingController(text: c.turnCredential);
    _emulator = TextEditingController(text: c.emulatorHost);
  }

  @override
  void dispose() {
    for (final c in [_stun, _turn, _turnUser, _turnPass, _emulator]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfig>();
    return _SettingsPage(title: 'Streaming preferences', children: [
      SettingsSection(title: 'Behaviour', children: [
        SettingsTile(
          icon: AppIcons.refresh,
          title: 'Reconnect automatically',
          subtitle: 'Viewer retries up to 5 times when the link drops',
          trailing: Switch(
              value: config.autoReconnect, onChanged: config.setAutoReconnect),
        ),
        SettingsTile(
          icon: AppIcons.camera,
          title: 'Start with rear camera',
          subtitle: 'Camera mode default lens',
          trailing: Switch(
              value: config.startWithRearCamera,
              onChanged: config.setStartWithRearCamera),
        ),
      ]),
      const SizedBox(height: Space.section),
      Text('NETWORK', style: context.text.labelSmall),
      const SizedBox(height: Space.s),
      Text(
          'Local Wi-Fi works with STUN only. Add your own coturn TURN server (docs/TURN_SETUP.md) to stream over the internet. Set the same values on both phones.',
          style: context.text.bodySmall),
      const SizedBox(height: Space.l),
      ClTextField(
        label: 'STUN server',
        controller: _stun,
        hint: AppConfig.defaultStun,
        keyboardType: TextInputType.url,
      ),
      const SizedBox(height: Space.l),
      ClTextField(
        label: 'TURN server (optional)',
        controller: _turn,
        hint: 'turn:turn.example.com:3478',
        keyboardType: TextInputType.url,
      ),
      const SizedBox(height: Space.l),
      ClTextField(label: 'TURN username', controller: _turnUser),
      const SizedBox(height: Space.l),
      ClTextField(label: 'TURN password', controller: _turnPass, obscure: true),
      const SizedBox(height: Space.xl),
      ClTextField(
        label: 'Firebase Emulator host (advanced)',
        controller: _emulator,
        hint: '192.168.1.20',
        keyboardType: TextInputType.url,
      ),
      const SizedBox(height: Space.s),
      Text(
          'Leave empty to use Firebase. A LAN host lets two phones pair and stream with no internet at all (see docs/FIREBASE_SETUP.md). Requires restarting the app.',
          style: context.text.bodySmall),
      const SizedBox(height: Space.xxl),
      ClButton(
        label: 'Save network settings',
        onPressed: () async {
          await config.setNetwork(
            stun: _stun.text.trim(),
            turn: _turn.text.trim(),
            turnUser: _turnUser.text.trim(),
            turnPass: _turnPass.text,
            emulator: _emulator.text.trim(),
          );
          if (context.mounted) {
            showToast(context, 'Saved. Applies to the next connection.');
          }
        },
      ),
    ]);
  }
}

// ---------------------------------------------------------------- Storage

class StoragePage extends StatelessWidget {
  const StoragePage({super.key});

  @override
  Widget build(BuildContext context) {
    final rec = context.watch<RecordingsController>();
    return _SettingsPage(title: 'Storage', children: [
      InfoRow(
          icon: AppIcons.storage,
          label: 'Used by CamLink',
          value: formatBytes(rec.usedBytes)),
      InfoRow(
          icon: AppIcons.recordings,
          label: 'Recordings',
          value: '${rec.items.length} · ${formatBytes(rec.recordingsBytes)}'),
      const SizedBox(height: Space.l),
      Text(
          'Recordings and snapshots are stored only on this phone. Export a recording from the Recordings tab to keep a copy elsewhere.',
          style: context.text.bodySmall),
      const SizedBox(height: Space.xxl),
      ClButton(
        label: 'Delete all recordings',
        icon: AppIcons.trash,
        kind: ClButtonKind.destructive,
        onPressed: rec.items.isEmpty
            ? null
            : () async {
                final ok = await confirmDialog(context,
                    title: 'Delete all recordings?',
                    message:
                        'Every recording and snapshot on this phone will be permanently removed.',
                    confirmLabel: 'Delete all',
                    destructive: true);
                if (ok) {
                  await rec.deleteAll();
                  if (context.mounted) showToast(context, 'Recordings deleted');
                }
              },
      ),
    ]);
  }
}

// ------------------------------------------------------ Authorized viewers

class AuthorizedViewersPage extends StatelessWidget {
  const AuthorizedViewersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<CameraModeController>();
    final repo = context.read<CameraRepository>();
    final cam = mode.camera;

    if (cam == null) {
      return _SettingsPage(title: 'Authorized viewers', children: const [
        SizedBox(
          height: 360,
          child: StateView(
            icon: AppIcons.users,
            title: 'This phone is not a camera',
            message:
                'Set up this phone as a camera from the Cameras tab to manage who can watch it.',
          ),
        ),
      ]);
    }

    return StreamBuilder<CameraDevice?>(
      stream: repo.watchCamera(cam.id),
      builder: (context, snap) {
        final device = snap.data;
        final ids = device?.authorizedViewers ?? const <String>[];
        return _SettingsPage(title: 'Authorized viewers', children: [
          Text(
              'People who can watch ${cam.name}. Remove access at any time — they must be paired again to return.',
              style: context.text.bodySmall),
          const SizedBox(height: Space.xl),
          if (snap.connectionState == ConnectionState.waiting && device == null)
            const Padding(
                padding: EdgeInsets.all(Space.xxl), child: LoadingView())
          else if (ids.isEmpty)
            Text('No viewers have been approved yet.',
                style: context.text.bodyMedium)
          else ...[
            SettingsSection(title: 'Viewers', children: [
              for (final uid in ids)
                SettingsTile(
                  icon: AppIcons.user,
                  title: device!.viewerNames[uid] ?? 'Viewer',
                  trailing: TextButton(
                    onPressed: () async {
                      final ok = await confirmDialog(context,
                          title: 'Remove viewer?',
                          message:
                              '${device.viewerNames[uid] ?? 'This viewer'} will lose access to ${cam.name}.',
                          confirmLabel: 'Remove',
                          destructive: true);
                      if (ok) {
                        await repo.revokeViewer(cam.id, uid);
                        // Drop their live session too.
                        await mode.disconnectAllViewers();
                      }
                    },
                    child: Text('Remove',
                        style: TextStyle(color: context.colors.error)),
                  ),
                ),
            ]),
            const SizedBox(height: Space.xxl),
            ClButton(
              label: 'Remove all viewers',
              kind: ClButtonKind.destructive,
              onPressed: () async {
                final ok = await confirmDialog(context,
                    title: 'Remove all viewers?',
                    message:
                        'Nobody will be able to watch ${cam.name} until you pair them again.',
                    confirmLabel: 'Remove all',
                    destructive: true);
                if (ok) {
                  await repo.revokeAllViewers(cam.id);
                  await mode.disconnectAllViewers();
                }
              },
            ),
          ],
        ]);
      },
    );
  }
}

// ---------------------------------------------------------- Active sessions

class ActiveSessionsPage extends StatelessWidget {
  const ActiveSessionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<CameraModeController>();
    return _SettingsPage(title: 'Active sessions', children: [
      if (!mode.streaming)
        const SizedBox(
          height: 360,
          child: StateView(
            icon: AppIcons.eye,
            title: 'No active sessions',
            message:
                'Viewers appear here while this phone is streaming and someone is watching.',
          ),
        )
      else if (mode.viewers.isEmpty)
        Text('Streaming, but nobody is watching right now.',
            style: context.text.bodyMedium)
      else ...[
        SettingsSection(title: 'Watching now', children: [
          for (final v in mode.viewers)
            SettingsTile(
              icon: AppIcons.user,
              title: v.name,
              subtitle: 'Since ${formatRelative(v.since)}',
              trailing: StatusPill(
                kind: v.state == 'connected'
                    ? StatusKind.online
                    : StatusKind.connecting,
                label: v.state == 'connected' ? 'Connected' : 'Connecting',
              ),
            ),
        ]),
        const SizedBox(height: Space.xxl),
        ClButton(
          label: 'Disconnect all sessions',
          kind: ClButtonKind.destructive,
          onPressed: mode.disconnectAllViewers,
        ),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ Theme

class ThemePage extends StatelessWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfig>();
    return _SettingsPage(title: 'Theme', children: [
      SettingsSection(title: 'Appearance', children: [
        _ChoiceTile(
            title: 'Dark',
            subtitle: 'Default',
            selected: config.themeMode == ThemeMode.dark,
            onTap: () => config.setThemeMode(ThemeMode.dark)),
        _ChoiceTile(
            title: 'Light',
            selected: config.themeMode == ThemeMode.light,
            onTap: () => config.setThemeMode(ThemeMode.light)),
        _ChoiceTile(
            title: 'Match system',
            selected: config.themeMode == ThemeMode.system,
            onTap: () => config.setThemeMode(ThemeMode.system)),
      ]),
    ]);
  }
}

// ---------------------------------------------------------- Notifications

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  PermState? _os;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await context.read<PermissionService>().notificationStatus();
    if (mounted) setState(() => _os = s);
  }

  Future<void> _toggle(bool on) async {
    final config = context.read<AppConfig>();
    final auth = context.read<AuthController>();
    final svc = context.read<NotificationService>();
    await config.setNotifications(on);
    if (on) {
      final ok = await svc.register(auth.uid);
      if (!ok && mounted) {
        showToast(context, 'Notifications are blocked in Android settings.',
            error: true);
      }
    } else {
      await svc.unregister(auth.uid);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<AppConfig>();
    return _SettingsPage(title: 'Notifications', children: [
      SettingsSection(title: 'Alerts', children: [
        SettingsTile(
          icon: AppIcons.notifications,
          title: 'Push notifications',
          subtitle: 'Pairing requests and camera alerts',
          trailing:
              Switch(value: config.notificationsEnabled, onChanged: _toggle),
        ),
      ]),
      const SizedBox(height: Space.l),
      InfoRow(
        icon: AppIcons.info,
        label: 'Android permission',
        value: _os == null
            ? '…'
            : _os == PermState.granted
                ? 'Allowed'
                : 'Not allowed',
      ),
      if (_os != null && _os != PermState.granted) ...[
        const SizedBox(height: Space.l),
        ClButton(
          label: 'Open Android settings',
          kind: ClButtonKind.secondary,
          onPressed: () => context.read<PermissionService>().openSettings(),
        ),
      ],
      const SizedBox(height: Space.l),
      Text(
          'The streaming notification on a camera phone is always shown and cannot be turned off.',
          style: context.text.bodySmall),
    ]);
  }
}

// ------------------------------------------------------------------ About

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(title: 'About CamLink', children: [
      Text('CamLink', style: context.text.headlineMedium),
      const SizedBox(height: 4),
      Text('Version 1.0.0', style: context.text.bodySmall),
      const SizedBox(height: Space.xl),
      Text(
          'CamLink turns Android phones you own into live cameras. Video and audio stream directly between your phones using WebRTC. Firebase is used only for sign-in, device registration and connection setup — never for your video.',
          style: context.text.bodyMedium),
      const SizedBox(height: Space.l),
      Text(
          'Camera and microphone are never active without a visible notification on the camera phone, and every viewer must be approved by the camera owner.',
          style: context.text.bodyMedium),
      const SizedBox(height: Space.section),
      SettingsSection(title: 'Open source', children: const [
        SettingsTile(icon: AppIcons.info, title: 'Flutter · flutter_webrtc'),
        SettingsTile(icon: AppIcons.info, title: 'Firebase (Auth, Firestore, FCM)'),
        SettingsTile(icon: AppIcons.info, title: 'Inter typeface (SIL OFL)'),
        SettingsTile(icon: AppIcons.info, title: 'Lucide icons'),
      ]),
    ]);
  }
}

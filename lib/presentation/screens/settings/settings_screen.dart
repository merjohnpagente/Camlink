import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../state/auth_controller.dart';
import '../../state/camera_mode_controller.dart';
import '../../state/recordings_controller.dart';
import '../../widgets/helpers.dart';
import '../../widgets/layout_widgets.dart';
import '../../widgets/status_widgets.dart';
import 'settings_pages.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final config = context.watch<AppConfig>();
    final rec = context.watch<RecordingsController>();
    final mode = context.watch<CameraModeController>();
    final c = context.colors;

    void go(Widget page) => Navigator.push(context, appRoute(page));

    return ListView(
      padding: const EdgeInsets.only(bottom: Space.xxl),
      children: [
        const ScreenHeader(title: 'Settings'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
          child: Row(
            children: [
              Avatar(initials: auth.initials, size: 48),
              const SizedBox(width: Space.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(auth.displayName, style: context.text.titleSmall),
                    Text(auth.user?.email ?? '',
                        style: context.text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.section),
        _pad(SettingsSection(title: 'Account', children: [
          SettingsTile(
              icon: AppIcons.user,
              title: 'Profile',
              onTap: () => go(const ProfilePage())),
          SettingsTile(
              icon: AppIcons.lock,
              title: 'Password',
              onTap: () => go(const PasswordPage())),
          SettingsTile(
            icon: AppIcons.logout,
            title: 'Sign out',
            destructive: true,
            onTap: () async {
              final ok = await confirmDialog(context,
                  title: 'Sign out?',
                  message: mode.streaming
                      ? 'This phone is streaming. Signing out will stop the stream.'
                      : 'You will need to sign in again to view your cameras.',
                  confirmLabel: 'Sign out',
                  destructive: true);
              if (ok) {
                await mode.stopStreaming();
                await auth.signOut();
              }
            },
          ),
        ])),
        const SizedBox(height: Space.section),
        _pad(SettingsSection(title: 'Camera', children: [
          SettingsTile(
              icon: AppIcons.camera,
              title: 'Camera permissions',
              onTap: () => go(const PermissionsPage(camera: true))),
          SettingsTile(
              icon: AppIcons.mic,
              title: 'Microphone permissions',
              onTap: () => go(const PermissionsPage(camera: false))),
          SettingsTile(
              icon: AppIcons.video,
              title: 'Video quality',
              subtitle: '${config.quality.label} · ${config.quality.detail}',
              onTap: () => go(const VideoQualityPage())),
          SettingsTile(
              icon: AppIcons.network,
              title: 'Streaming preferences',
              onTap: () => go(const StreamingPrefsPage())),
        ])),
        const SizedBox(height: Space.section),
        _pad(SettingsSection(title: 'Storage', children: [
          SettingsTile(
            icon: AppIcons.storage,
            title: 'Local storage usage',
            trailing: Text(formatBytes(rec.usedBytes),
                style: context.text.bodySmall),
            onTap: () => go(const StoragePage()),
          ),
          SettingsTile(
              icon: AppIcons.recordings,
              title: 'Recording management',
              subtitle: '${rec.items.length} saved',
              onTap: () => go(const StoragePage())),
        ])),
        const SizedBox(height: Space.section),
        _pad(SettingsSection(title: 'Privacy', children: [
          SettingsTile(
              icon: AppIcons.users,
              title: 'Authorized viewers',
              onTap: () => go(const AuthorizedViewersPage())),
          SettingsTile(
            icon: AppIcons.eye,
            title: 'Active sessions',
            trailing: mode.viewers.isEmpty
                ? null
                : StatusPill(
                    kind: StatusKind.online,
                    label: '${mode.viewers.length} watching'),
            onTap: () => go(const ActiveSessionsPage()),
          ),
          SettingsTile(
            icon: AppIcons.disconnect,
            title: 'Disconnect all sessions',
            destructive: true,
            onTap: () async {
              if (mode.viewers.isEmpty) {
                showToast(context, 'No active viewer sessions on this phone.');
                return;
              }
              final ok = await confirmDialog(context,
                  title: 'Disconnect everyone?',
                  message:
                      'All viewers watching this phone will be disconnected. They can reconnect while you keep streaming.',
                  confirmLabel: 'Disconnect',
                  destructive: true);
              if (ok) {
                await mode.disconnectAllViewers();
                if (context.mounted) showToast(context, 'All sessions disconnected');
              }
            },
          ),
        ])),
        const SizedBox(height: Space.section),
        _pad(SettingsSection(title: 'Application', children: [
          SettingsTile(
            icon: AppIcons.theme,
            title: 'Theme',
            trailing: Text(
                switch (config.themeMode) {
                  ThemeMode.dark => 'Dark',
                  ThemeMode.light => 'Light',
                  ThemeMode.system => 'System',
                },
                style: context.text.bodySmall),
            onTap: () => go(const ThemePage()),
          ),
          SettingsTile(
              icon: AppIcons.notifications,
              title: 'Notifications',
              trailing: Text(config.notificationsEnabled ? 'On' : 'Off',
                  style: context.text.bodySmall),
              onTap: () => go(const NotificationsPage())),
          SettingsTile(
              icon: AppIcons.info,
              title: 'About CamLink',
              onTap: () => go(const AboutPage())),
        ])),
        const SizedBox(height: Space.xxl),
        Center(child: Text('CamLink 1.0.0', style: context.text.labelSmall?.copyWith(color: c.textMuted))),
      ],
    );
  }

  Widget _pad(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.screenH),
        child: child,
      );
}

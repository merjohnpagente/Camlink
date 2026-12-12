import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../state/recordings_controller.dart';
import '../cameras/cameras_screen.dart';
import '../home/home_screen.dart';
import '../recordings/recordings_screen.dart';
import '../settings/settings_screen.dart';

/// Lets child screens switch the bottom-navigation tab.
class ShellTabs extends ChangeNotifier {
  int index = 0;
  void go(int i) {
    if (i == index) return;
    index = i;
    notifyListeners();
  }
}

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ShellTabs(),
      child: const _ShellBody(),
    );
  }
}

class _ShellBody extends StatelessWidget {
  const _ShellBody();

  static const _items = [
    (AppIcons.home, 'Home'),
    (AppIcons.cameras, 'Cameras'),
    (AppIcons.recordings, 'Recordings'),
    (AppIcons.settings, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final tabs = context.watch<ShellTabs>();
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: tabs.index,
          children: const [
            HomeScreen(),
            CamerasScreen(),
            RecordingsScreen(),
            SettingsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.background,
          border: Border(top: BorderSide(color: c.divider)),
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            // Grows with large font scales instead of clipping the labels.
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: _NavItem(
                      icon: _items[i].$1,
                      label: _items[i].$2,
                      selected: tabs.index == i,
                      onTap: () {
                        tabs.go(i);
                        if (i == 2) context.read<RecordingsController>().load();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: Motion.fast,
              child: Icon(icon, key: ValueKey(selected), size: AppIcons.size, color: color),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: context.text.labelSmall?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

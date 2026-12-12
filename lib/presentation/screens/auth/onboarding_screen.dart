import 'package:flutter/material.dart';

import '../../../core/design/app_icons.dart';
import '../../../core/design/tokens.dart';
import '../../widgets/buttons.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _Page {
  const _Page(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static const _pages = [
    _Page(AppIcons.cameras, 'Turn a spare phone into a camera',
        'Set one Android phone up as a camera and watch it live, with sound, from another phone.'),
    _Page(AppIcons.shield, 'Private by design',
        'The camera and microphone only run while streaming is visibly on. Every viewer must be approved on the camera phone.'),
    _Page(AppIcons.qr, 'Pair with a QR code',
        'Show the pairing code on the camera phone, scan it from your viewer phone, then approve the connection.'),
  ];

  bool get _last => _index == _pages.length - 1;

  void _next() {
    if (_last) {
      widget.onDone();
    } else {
      _controller.nextPage(duration: Motion.slow, curve: Motion.curve);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.screenH, Space.s, Space.s, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('CamLink',
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium),
                  ),
                  if (!_last)
                    ClButton(
                      label: 'Skip',
                      kind: ClButtonKind.text,
                      expand: false,
                      onPressed: widget.onDone,
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) {
                  final p = _pages[i];
                  return LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Space.screenH),
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: constraints.maxHeight),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: Corners.rl,
                                border: Border.all(color: c.divider),
                              ),
                              child: Icon(p.icon, size: 28, color: c.accent),
                            ),
                            const SizedBox(height: Space.huge),
                            Text(p.title, style: context.text.displayLarge),
                            const SizedBox(height: Space.l),
                            Text(p.body,
                                style: context.text.bodyLarge
                                    ?.copyWith(color: c.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  Space.screenH, 0, Space.screenH, Space.xxl),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: Motion.normal,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _index ? 20 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _index ? c.accent : c.divider,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Space.xxl),
                  ClButton(label: _last ? 'Get started' : 'Continue', onPressed: _next),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

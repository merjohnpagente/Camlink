import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design/tokens.dart';

/// Brand opening: the viewfinder fills, locks focus, then the aperture opens
/// into the app. The exit is the page transition, not a separate effect.
///
/// The surface stays dark in both themes so the native launch screen, this
/// sequence and the reveal read as one continuous frame.
class SplashHost extends StatefulWidget {
  const SplashHost({super.key, required this.ready, required this.child});

  /// True once the first destination is known (auth initialisation finished).
  final bool ready;
  final Widget child;

  @override
  State<SplashHost> createState() => _SplashHostState();
}

class _SplashHostState extends State<SplashHost>
    with TickerProviderStateMixin {
  static const _enterDuration = Duration(milliseconds: 1000);
  static const _exitDuration = Duration(milliseconds: 560);
  static const _reduceExitDuration = Duration(milliseconds: 160);
  static const _maxWait = Duration(seconds: 4);

  late final AnimationController _enter;
  late final AnimationController _exit;
  Timer? _maxWaitTimer;
  bool _started = false;
  bool _reduceMotion = false;
  bool _forced = false;
  bool _exiting = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(vsync: this, duration: _enterDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _maybeExit();
      });
    _exit = AnimationController(vsync: this, duration: _exitDuration);
    // Never trap the user behind the brand if auth cannot resolve.
    _maxWaitTimer = Timer(_maxWait, () {
      _forced = true;
      _maybeExit();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _enter.value = 1;
      _maybeExit();
    } else {
      _enter.forward();
    }
  }

  @override
  void didUpdateWidget(SplashHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready != oldWidget.ready) _maybeExit();
  }

  void _maybeExit() {
    if (!mounted || _done || _exiting || !_enter.isCompleted) return;
    if (!widget.ready && !_forced) return;
    _exiting = true;
    _maxWaitTimer?.cancel();
    _exit.duration = _reduceMotion ? _reduceExitDuration : _exitDuration;
    _exit.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _maxWaitTimer?.cancel();
    _enter.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: !_done, child: widget.child),
        if (!_done)
          AbsorbPointer(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              // Light icons stay readable on the dark brand frame.
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                statusBarBrightness: Brightness.dark,
                systemNavigationBarColor: CamColors.dark.background,
                systemNavigationBarIconBrightness: Brightness.light,
              ),
              child: _SplashLayer(
                enter: _enter,
                exit: _exit,
                reduceMotion: _reduceMotion,
              ),
            ),
          ),
      ],
    );
  }
}

class _SplashLayer extends StatelessWidget {
  const _SplashLayer({
    required this.enter,
    required this.exit,
    required this.reduceMotion,
  });

  final Animation<double> enter;
  final Animation<double> exit;
  final bool reduceMotion;

  /// The viewfinder dot sits 27 dp above screen centre in the lockup
  /// (112 mark + 20 gap + 33.6 wordmark, centred), so the iris opens from it.
  static const _irisLift = 27.0;

  @override
  Widget build(BuildContext context) {
    const colors = CamColors.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final center = Offset(size.width / 2, size.height / 2 - _irisLift);
        final farthest = <Offset>[
          Offset.zero,
          Offset(size.width, 0),
          Offset(0, size.height),
          Offset(size.width, size.height),
        ].map((corner) => (corner - center).distance).reduce(math.max);

        return AnimatedBuilder(
          animation: Listenable.merge([enter, exit]),
          builder: (context, _) {
            final exitT = exit.value;
            final radius = reduceMotion
                ? 0.0
                : farthest * Curves.easeInOutCubic.transform(exitT);
            final contentOpacity = reduceMotion
                ? 1.0
                : 1 -
                    Interval(0.0, 0.4, curve: Curves.easeIn)
                        .transform(exitT);
            final surface = ColoredBox(
              color: colors.background,
              child: Center(
                child: Opacity(
                  opacity: contentOpacity,
                  child: _Lockup(enter: enter, reduceMotion: reduceMotion),
                ),
              ),
            );
            final clipped = ClipPath(
              clipBehavior: Clip.antiAlias,
              clipper: _IrisClipper(center: center, radius: radius),
              child: surface,
            );
            final layer = Stack(
              fit: StackFit.expand,
              children: [
                clipped,
                // A hairline rim keeps the opening legible while both
                // surfaces share the same dark background.
                if (!reduceMotion && exitT > 0)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _IrisEdgePainter(
                        center: center,
                        radius: radius,
                        opacity: 0.18 * (1 - exitT),
                      ),
                    ),
                  ),
              ],
            );
            return reduceMotion
                ? Opacity(opacity: 1 - exitT, child: layer)
                : layer;
          },
        );
      },
    );
  }
}

class _Lockup extends StatelessWidget {
  const _Lockup({required this.enter, required this.reduceMotion});

  final Animation<double> enter;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Mark(enter: enter, reduceMotion: reduceMotion),
        const SizedBox(height: 20),
        _Wordmark(enter: enter, reduceMotion: reduceMotion),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.enter, required this.reduceMotion});

  final Animation<double> enter;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: enter,
      builder: (context, _) {
        final draw = reduceMotion
            ? 1.0
            : Interval(0.0, 0.5, curve: Curves.easeOutCubic)
                .transform(enter.value);
        final appear = reduceMotion
            ? 1.0
            : Interval(0.0, 0.3, curve: Curves.easeOut).transform(enter.value);
        final dot = reduceMotion
            ? 1.0
            : Interval(0.5, 0.78, curve: Curves.easeOutCubic)
                .transform(enter.value);
        final scale = reduceMotion
            ? 1.0
            : 1 +
                0.06 *
                    (1 -
                        Interval(0.0, 0.62, curve: Curves.easeOutExpo)
                            .transform(enter.value));
        return Opacity(
          opacity: appear,
          child: Transform.scale(
            scale: scale,
            child: CustomPaint(
              size: const Size.square(112),
              painter: _ViewfinderPainter(draw: draw, dot: dot),
            ),
          ),
        );
      },
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.enter, required this.reduceMotion});

  final Animation<double> enter;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: enter,
      builder: (context, child) {
        final t = reduceMotion
            ? 1.0
            : Interval(0.3, 0.72, curve: Curves.easeOutCubic)
                .transform(enter.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - t)),
            child: child,
          ),
        );
      },
      child: Text(
        'CamLink',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 28,
          fontWeight: FontWeight.w600,
          height: 1.2,
          letterSpacing: -0.5,
          color: CamColors.dark.textPrimary,
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({required this.draw, required this.dot});

  /// 0 = brackets hidden, 1 = full frame.
  final double draw;

  /// 0 = focus dot hidden, 1 = settled.
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final bracket = CamColors.dark.textPrimary;
    final accentColor = CamColors.dark.accent;
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: 92,
      height: 92,
    );
    const arm = 24.0;
    final corners = <Path>[
      Path()
        ..moveTo(rect.left, rect.top + arm)
        ..lineTo(rect.left, rect.top)
        ..lineTo(rect.left + arm, rect.top),
      Path()
        ..moveTo(rect.right - arm, rect.top)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.top + arm),
      Path()
        ..moveTo(rect.right, rect.bottom - arm)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.right - arm, rect.bottom),
      Path()
        ..moveTo(rect.left + arm, rect.bottom)
        ..lineTo(rect.left, rect.bottom)
        ..lineTo(rect.left, rect.bottom - arm),
    ];
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = bracket;

    for (final corner in corners) {
      for (final metric in corner.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * draw),
          stroke,
        );
      }
    }

    if (dot <= 0) return;
    canvas.drawCircle(
      size.center(Offset.zero),
      3.8 * (0.6 + 0.4 * dot),
      Paint()..color = accentColor.withAlpha((255 * dot).round()),
    );
  }

  @override
  bool shouldRepaint(covariant _ViewfinderPainter oldDelegate) =>
      oldDelegate.draw != draw || oldDelegate.dot != dot;
}

class _IrisClipper extends CustomClipper<Path> {
  const _IrisClipper({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _IrisClipper oldClipper) =>
      oldClipper.center != center || oldClipper.radius != radius;
}

class _IrisEdgePainter extends CustomPainter {
  const _IrisEdgePainter({
    required this.center,
    required this.radius,
    required this.opacity,
  });

  final Offset center;
  final double radius;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = CamColors.dark.textPrimary
            .withAlpha((255 * opacity.clamp(0.0, 1.0)).round()),
    );
  }

  @override
  bool shouldRepaint(covariant _IrisEdgePainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.opacity != opacity;
}

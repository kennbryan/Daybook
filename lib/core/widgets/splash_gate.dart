// The opening animation. It plays over the app, so the first screen is already
// there when the splash opens up.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';
import 'daybook_mark.dart';

/// Turned on in `main()`. Tests start on the first screen right away.
final showSplashProvider = Provider<bool>((ref) => false);

class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  /// The point in the animation where the splash starts to open.
  static const _opening = 0.78;

  late final _time = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100))
    ..addStatusListener((status) {
      if (status.isCompleted && mounted) setState(() => _playing = false);
    });
  late bool _playing = widget.enabled;

  @override
  void initState() {
    super.initState();
    if (!_playing) return;
    // The first frame takes longest; the animation starts after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      _time.forward(from: still ? _opening : 0);
    });
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _skip() {
    if (_time.value < _opening) _time.forward(from: _opening);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _playing ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (_playing)
              BlockSemantics(
                child: Semantics(
                  label: 'Daybook is starting',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _skip,
                    child: RepaintBoundary(
                      child: AnimatedBuilder(animation: _time, builder: (_, _) => _Splash(_time.value)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _Splash extends StatelessWidget {
  const _Splash(this.t);

  final double t;

  /// Size of the book on Android's own splash (res/drawable/splash_book.xml), so
  /// the change to this one can't be seen.
  static const _markSize = 120.0;
  static const _name = 'Daybook';

  double _part(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - from) / (to - from)).clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    final leave = 1 - _part(0.76, 0.84);
    final open = _part(_SplashGateState._opening, 1, Curves.easeInCubic);
    final lift = -56 * _part(0.24, 0.46, Curves.easeInOutCubic);

    return ClipPath(
      clipper: _Opening(open),
      child: Material(
        color: AppColors.ink,
        child: Opacity(
          opacity: leave,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, lift),
                child: Container(
                  width: 340,
                  height: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      AppColors.accent.withValues(alpha: 0.22 * _part(0.05, 0.5)),
                      AppColors.accent.withValues(alpha: 0),
                    ]),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, lift),
                child: DaybookMark(
                  size: _markSize,
                  sun: _part(0.02, 0.36, Curves.easeOutBack),
                  rays: _part(0.24, 0.5),
                ),
              ),
              Transform.translate(
                offset: const Offset(0, 42),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _name.length; i++) _letter(i),
                  ],
                ),
              ),
              Transform.translate(
                offset: const Offset(0, 82),
                child: Opacity(
                  opacity: _part(0.48, 0.62),
                  child: Text('Small habits, better days',
                      style: AppText.custom(14, FontWeight.w500, color: AppColors.mutedOnInk)),
                ),
              ),
              // A week of habits, ticked off day by day.
              Transform.translate(
                offset: const Offset(0, 124),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [for (var day = 0; day < 7; day++) _dot(day)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _letter(int i) {
    final shown = _part(0.26 + i * 0.025, 0.44 + i * 0.025);
    return Opacity(
      opacity: shown,
      child: Transform.translate(
        offset: Offset(0, 22 * (1 - shown)),
        child: Text(_name[i], style: AppText.custom(38, FontWeight.w800, color: AppColors.textOnInk, ls: -1)),
      ),
    );
  }

  Widget _dot(int day) {
    final done = _part(0.52 + day * 0.03, 0.6 + day * 0.03, Curves.easeOutBack);
    return Opacity(
      opacity: _part(0.46, 0.54),
      child: Transform.scale(
        scale: 1 + 0.35 * (done > 1 ? 1 : done),
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: Color.lerp(AppColors.inkTrack, AppColors.accent, done.clamp(0, 1)),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Everything except a circle that grows until nothing is left.
class _Opening extends CustomClipper<Path> {
  _Opening(this.open);

  final double open;

  @override
  Path getClip(Size size) {
    final all = Path()..addRect(Offset.zero & size);
    if (open == 0) return all;
    final center = size.center(const Offset(0, -56));
    return all
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: open * size.longestSide * 0.75));
  }

  @override
  bool shouldReclip(_Opening old) => old.open != open;
}

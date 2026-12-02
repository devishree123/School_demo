import 'package:flutter/material.dart';

/// Fades in, rises and tilts a widget into place the first time it appears.
/// Use [delayMs] to stagger several items one after another.
class RiseIn extends StatelessWidget {
  const RiseIn({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final total = 520 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) {
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..translateByDouble(0.0, (1 - t) * 26.0, 0.0, 1.0)
          ..rotateX((1 - t) * 0.25);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform(transform: m, alignment: Alignment.topCenter, child: child),
        );
      },
      child: child,
    );
  }
}

/// A number that counts up from 0 to [value].
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.format, required this.style});

  final double value;
  final String Function(double) format;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}

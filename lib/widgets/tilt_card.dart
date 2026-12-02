import 'package:flutter/material.dart';

import 'motion.dart';

/// A card that tilts in 3D toward the mouse (or finger) and presses down on tap.
class TiltCard extends StatefulWidget {
  const TiltCard({super.key, required this.child, this.onTap, this.color, this.delayMs = 0});

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final int delayMs;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard> {
  double _rotX = 0;
  double _rotY = 0;
  bool _hover = false;
  bool _pressed = false;

  /// Turns a pointer position inside the card into a tilt angle.
  void _tiltFrom(Offset local) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final s = box.size;
    final nx = (local.dx / s.width) * 2 - 1; // -1 (left) to 1 (right)
    final ny = (local.dy / s.height) * 2 - 1; // -1 (top) to 1 (bottom)
    setState(() {
      _rotY = nx * 0.14;
      _rotX = -ny * 0.14;
    });
  }

  void _reset() => setState(() {
        _rotX = 0;
        _rotY = 0;
        _hover = false;
        _pressed = false;
      });

  @override
  Widget build(BuildContext context) {
    final lift = _pressed ? 0.97 : (_hover ? 1.03 : 1.0);
    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0013) // perspective
      ..rotateX(_rotX)
      ..rotateY(_rotY)
      ..scaleByDouble(lift, lift, 1.0, 1.0);

    return RiseIn(
      delayMs: widget.delayMs,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => _reset(),
        onHover: (e) => _tiltFrom(e.localPosition),
        child: GestureDetector(
          onTapDown: (d) {
            setState(() => _pressed = true);
            _tiltFrom(d.localPosition);
          },
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            transform: transform,
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.color ?? Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDCE8F2)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0C4A6E).withValues(alpha: _hover ? 0.18 : 0.08),
                  blurRadius: _hover ? 24 : 12,
                  offset: Offset(_rotY * 30, 6 + _rotX * 30),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

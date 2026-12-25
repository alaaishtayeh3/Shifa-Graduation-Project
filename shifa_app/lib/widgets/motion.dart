import 'package:flutter/material.dart';

import '../theme_tokens.dart';

/// True when the device asks for less motion (or tests switch it off).
bool shifaReduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades and lifts its child into place once, when it first appears.
///
/// [order] staggers neighbours (0, 1, 2 ...) with a single controller, so no
/// timers are left pending. Nothing moves when the device asks for less motion.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.order = 0,
    this.offset = 14,
  });

  final Widget child;
  final int order;
  final double offset;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _step = 70; // ms between neighbours
  static const _length = 420; // ms of the move itself

  late final AnimationController _controller;
  late final Animation<double> _curve;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = (widget.order.clamp(0, 6)) * _step;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: delay + _length),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay / (delay + _length),
        1,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (shifaReduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _curve.value,
      child: Transform.translate(
        offset: Offset(0, (1 - _curve.value) * widget.offset),
        child: child,
      ),
    ),
  );
}

/// A soft light sweeping across [child]. Every box inside should be opaque
/// (the sweep replaces its colour), such as a [SkeletonBox].
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = shifaReduceMotion(context);
    if (reduce && _controller.isAnimating) {
      _controller.stop();
    } else if (!reduce && !_started) {
      _started = true;
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = ShifaColors.border;
    final light = Color.lerp(base, ShifaColors.surface, 0.65)!;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          colors: [base, light, base],
          stops: const [0.3, 0.5, 0.7],
          transform: _SlideGradient(_controller.value),
        ).createShader(rect),
        child: child,
      ),
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.progress);

  final double progress;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
}

/// A grey rounded rectangle standing in for content that is still loading.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: ShifaColors.border,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// A placeholder row for a typical list item: an icon box and two lines.
/// It has no fill of its own, because [Shimmer] repaints everything inside.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: ShifaSpacing.sm),
    child: Row(
      children: [
        SkeletonBox(width: 48, height: 48, radius: 14),
        SizedBox(width: ShifaSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 160, height: 14),
              SizedBox(height: 10),
              SkeletonBox(height: 11),
            ],
          ),
        ),
      ],
    ),
  );
}

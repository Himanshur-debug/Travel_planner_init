import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Smooth staggered slide + fade entrance animation that respects system
/// Reduced Motion (`MediaQuery.disableAnimationsOf`).
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 20,
  });

  final Widget child;
  final int index;
  final Duration duration;
  final double offsetY;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(curved);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    final delayMs = (widget.index * 55).clamp(0, 320);
    if (delayMs == 0) {
      _controller.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: child,
          ),
        );
      },
    );
  }
}

/// Accessible tactile press-bounce micro-interaction with subtle haptics,
/// keyboard focus activation, and screen-reader semantics.
class ScaleBounceTap extends StatefulWidget {
  const ScaleBounceTap({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
    this.haptic = true,
    this.semanticLabel,
    this.selected,
    this.excludeSemantics = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;
  final String? semanticLabel;
  final bool? selected;
  final bool excludeSemantics;

  @override
  State<ScaleBounceTap> createState() => _ScaleBounceTapState();
}

class _ScaleBounceTapState extends State<ScaleBounceTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  void _activate() {
    if (widget.onTap == null) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.excludeSemantics && widget.semanticLabel != null,
      child: FocusableActionDetector(
        enabled: widget.onTap != null,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.onTap == null ? null : (_) => _setPressed(true),
          onTapUp: widget.onTap == null ? null : (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap == null ? null : _activate,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: (!reduceMotion && _pressed) ? widget.pressedScale : 1.0,
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 120),
            curve: Curves.easeOutQuad,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Custom-painted animated TravelGO compass brand mark that honors Reduced Motion.
class AnimatedCompassLogo extends StatefulWidget {
  const AnimatedCompassLogo({
    super.key,
    this.size = 72,
    this.animate = true,
  });

  final double size;
  final bool animate;

  @override
  State<AnimatedCompassLogo> createState() => _AnimatedCompassLogoState();
}

class _AnimatedCompassLogoState extends State<AnimatedCompassLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shouldAnimate =
        widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shouldAnimate =
        widget.animate && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: 'TravelGO compass emblem',
      image: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final needleAngle = shouldAnimate
                ? math.sin(_controller.value * 2 * math.pi) * 0.14 - 0.65
                : -0.65;
            return CustomPaint(
              painter: _CompassLogoPainter(
                ringProgress: _controller.value,
                needleAngle: needleAngle,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CompassLogoPainter extends CustomPainter {
  _CompassLogoPainter({
    required this.ringProgress,
    required this.needleAngle,
  });

  final double ringProgress;
  final double needleAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final bgRect = Rect.fromCircle(center: center, radius: radius);
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFF074048), Color(0xFF0E7D82)],
      ).createShader(bgRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bgRect, Radius.circular(radius * 0.56)),
      bgPaint,
    );

    final dialPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.032;
    canvas.drawCircle(center, radius * 0.72, dialPaint);

    final arcPaint = Paint()
      ..color = AppColors.amberSand.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.036;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.72),
      ringProgress * 2 * math.pi,
      math.pi * 0.45,
      false,
      arcPaint,
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(needleAngle);

    final tip = radius * 0.52;
    final wing = radius * 0.17;

    final northPath = Path()
      ..moveTo(0, -tip)
      ..lineTo(wing, 0)
      ..lineTo(-wing, 0)
      ..close();
    canvas.drawPath(northPath, Paint()..color = AppColors.sunsetCoral);

    final southPath = Path()
      ..moveTo(0, tip)
      ..lineTo(wing, 0)
      ..lineTo(-wing, 0)
      ..close();
    canvas.drawPath(southPath, Paint()..color = Colors.white);

    canvas.drawCircle(
      Offset.zero,
      radius * 0.12,
      Paint()..color = AppColors.deepOcean,
    );
    canvas.drawCircle(
      Offset.zero,
      radius * 0.055,
      Paint()..color = AppColors.amberSand,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CompassLogoPainter oldDelegate) =>
      oldDelegate.ringProgress != ringProgress ||
      oldDelegate.needleAngle != needleAngle;
}

/// Decorative topographic contour & dotted flight path hero background.
class TopographicHeroBackdrop extends StatelessWidget {
  const TopographicHeroBackdrop({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.gradientColors = const <Color>[
      Color(0xFF073B42),
      Color(0xFF0B6E75),
      Color(0xFF148A8A),
    ],
  });

  final Widget child;
  final BorderRadius borderRadius;
  final List<Color> gradientColors;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradientColors,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(painter: _TopographicLinesPainter()),
          ),
          child,
        ],
      ),
    );
  }
}

class _TopographicLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final contourPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (var i = 0; i < 4; i++) {
      final offset = i * 26.0;
      canvas.drawCircle(
        Offset(size.width * 0.88, size.height * 0.16),
        44 + offset,
        contourPaint,
      );
      canvas.drawCircle(
        Offset(size.width * 0.12, size.height * 0.92),
        38 + offset * 0.9,
        contourPaint,
      );
    }

    final routePaint = Paint()
      ..color = AppColors.amberSand.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final path = Path()
      ..moveTo(size.width * 0.08, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.15,
        size.width * 0.92,
        size.height * 0.35,
      );
    canvas.drawPath(path, routePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Animated circular progress ring for budget tracking (Reduced Motion aware).
class AnimatedBudgetRing extends StatelessWidget {
  const AnimatedBudgetRing({
    super.key,
    required this.progress,
    required this.centerLabel,
    required this.centerSublabel,
    this.size = 112,
    this.isOverBudget = false,
  });

  final double progress;
  final String centerLabel;
  final String centerSublabel;
  final double size;
  final bool isOverBudget;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduceMotion ? clamped : 0, end: clamped),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 780),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _BudgetRingPainter(
              progress: animatedValue,
              activeColor: isOverBudget
                  ? AppColors.crimsonAlert
                  : AppColors.amberSand,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    centerLabel,
                    style: const TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    centerSublabel,
                    style: TextStyle(
                      fontFamily: 'Ubuntu',
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BudgetRingPainter extends CustomPainter {
  _BudgetRingPainter({
    required this.progress,
    required this.activeColor,
  });

  final double progress;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 14) / 2;

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9;
    canvas.drawCircle(center, radius, trackPaint);

    final sweepPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9;

    final sweep = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      sweepPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BudgetRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor;
}

/// Segment data for the animated expense category donut chart.
class DonutSegment {
  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

/// Smoothly animated multi-category donut chart (Reduced Motion aware).
class AnimatedExpenseDonut extends StatelessWidget {
  const AnimatedExpenseDonut({
    super.key,
    required this.segments,
    required this.centerTitle,
    required this.centerSubtitle,
    this.size = 132,
  });

  final List<DonutSegment> segments;
  final String centerTitle;
  final String centerSubtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 850),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _DonutPainter(
              segments: segments,
              progress: t,
              emptyTrackColor: theme.colorScheme.outlineVariant,
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      centerTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      centerSubtitle,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.progress,
    required this.emptyTrackColor,
  });

  final List<DonutSegment> segments;
  final double progress;
  final Color emptyTrackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 18) / 2;
    const strokeWidth = 14.0;

    final total = segments.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = emptyTrackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth,
      );
      return;
    }

    var startAngle = -math.pi / 2;
    final gap = segments.length > 1 ? 0.045 : 0.0;

    for (final segment in segments) {
      if (segment.value <= 0) continue;
      final rawSweep = (segment.value / total) * 2 * math.pi * progress;
      final sweep = math.max(0.02, rawSweep - gap);
      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += rawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.segments != segments;
}

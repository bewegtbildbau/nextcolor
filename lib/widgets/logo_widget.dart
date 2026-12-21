import 'dart:math';

import 'package:flutter/material.dart';

class NextColorLogo extends StatefulWidget {
  const NextColorLogo({
    super.key,
    this.size = 240,
    this.animate = true,
  });

  final double size;
  final bool animate;

  @override
  State<NextColorLogo> createState() => _NextColorLogoState();
}

class _NextColorLogoState extends State<NextColorLogo>
    with TickerProviderStateMixin {
  Brightness brightness = Brightness.dark;

  // Vivid bars for dark backgrounds.
  static const _barColors = [
    Color(0xFFE53935), // Red
    Color(0xFFFFB300), // Amber
    Color(0xFF43A047), // Green
    Color(0xFF2196F3), // Blue
  ];

  // Peak heights strictly ascending left → right.
  static const _peakHeights = [0.42, 0.58, 0.74, 0.92];

  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    final rng = Random();

    _controllers = List.generate(_barColors.length, (i) {
      return AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 480 + rng.nextInt(360)),
      );
    });

    _animations = List.generate(_barColors.length, (i) {
      final peak = _peakHeights[i];
      final floor = (peak - 0.20).clamp(0.12, 1.0);
      return Tween<double>(begin: floor, end: peak).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });

    if (widget.animate) {
      _startStaggered();
    } else {
      // Freeze every bar at its peak for static display.
      for (final c in _controllers) {
        c.value = 1.0;
      }
    }
  }

  void _startStaggered() {
    for (var i = 0; i < _controllers.length; i++) {
      Future.delayed(Duration(milliseconds: i * 65), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barW = widget.size * 0.10;
    final maxH = widget.size * 0.42;
    final gap = widget.size * 0.022;
    final fontSize = widget.size * 0.155;
    final isDark = brightness == Theme.of(context).brightness;
    final textColor = isDark ? Colors.white : Colors.black;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Ascending bars ─────────────────────────────────────────────────
        SizedBox(
          height: maxH,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_barColors.length, (i) {
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: gap),
                child: AnimatedBuilder(
                  animation: _animations[i],
                  builder: (context, _) => _Bar(
                    width: barW,
                    height: maxH * _animations[i].value,
                    color: _barColors[i],
                  ),
                ),
              );
            }),
          ),
        ),

        SizedBox(height: widget.size * 0.025),

        // ── Nextcolor title ────────────────────────────────────────────────
        Text(
          'Nextcolor',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

// ── Inline / AppBar logo ─────────────────────────────────────────────────────

/// Horizontal variant: "Nextcolor" text on the left, animated bars on the right.
/// Both share the same [height] (default 32, suitable for an AppBar).
class NextColorLogoInline extends StatefulWidget {
  const NextColorLogoInline({super.key, this.height = 32, this.animate = true});

  final double height;
  final bool animate;

  @override
  State<NextColorLogoInline> createState() => _NextColorLogoInlineState();
}

class _NextColorLogoInlineState extends State<NextColorLogoInline>
    with TickerProviderStateMixin {
  static const _barColors = [
    Color(0xFFE53935), // Red
    Color(0xFFFFB300), // Amber
    Color(0xFF43A047), // Green
    Color(0xFF2196F3), // Blue
  ];

  static const _peakHeights = [0.42, 0.58, 0.74, 0.92];

  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    final rng = Random();

    _controllers = List.generate(_barColors.length, (i) {
      return AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 480 + rng.nextInt(360)),
      );
    });

    _animations = List.generate(_barColors.length, (i) {
      final peak = _peakHeights[i];
      final floor = (peak - 0.20).clamp(0.12, 1.0);
      return Tween<double>(begin: floor, end: peak).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });

    if (widget.animate) {
      for (var i = 0; i < _controllers.length; i++) {
        Future.delayed(Duration(milliseconds: i * 65), () {
          if (mounted) _controllers[i].repeat(reverse: true);
        });
      }
    } else {
      for (final c in _controllers) {
        c.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final barW = h * 0.12;
    final barGap = h * 0.04;
    final fontSize = h * 0.55;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'Nextcolor',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
        SizedBox(width: h * 0.25),
        SizedBox(
          height: h * 0.5,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(_barColors.length, (i) {
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: barGap),
                child: AnimatedBuilder(
                  animation: _animations[i],
                  builder: (context, _) => _Bar(
                    width: barW,
                    height: h * 0.5 * _animations[i].value,
                    color: _barColors[i],
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

// ── Loading indicator ────────────────────────────────────────────────────────

/// Drop-in replacement for [CircularProgressIndicator] using the Nextcolor
/// ascending bar animation. Transparent background.
/// [size] controls both width and height of the bounding box (default 36).
/// Provide [label] to show a caption underneath the bars (same style as the
/// "Detecting location..." loader on the session screen).
class NextColorLoader extends StatefulWidget {
  const NextColorLoader({super.key, this.size = 36, this.label});

  final double size;
  final String? label;

  @override
  State<NextColorLoader> createState() => _NextColorLoaderState();
}

class _NextColorLoaderState extends State<NextColorLoader>
    with TickerProviderStateMixin {
  static const _barColors = [
    Color(0xFFE53935), // Red
    Color(0xFFFFB300), // Amber
    Color(0xFF43A047), // Green
    Color(0xFF2196F3), // Blue
  ];

  static const _peakHeights = [0.42, 0.58, 0.74, 0.92];

  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    final rng = Random();

    _controllers = List.generate(_barColors.length, (i) {
      return AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 480 + rng.nextInt(360)),
      );
    });

    _animations = List.generate(_barColors.length, (i) {
      final peak = _peakHeights[i];
      final floor = (peak - 0.20).clamp(0.12, 1.0);
      return Tween<double>(begin: floor, end: peak).animate(
        CurvedAnimation(parent: _controllers[i], curve: Curves.easeInOut),
      );
    });

    for (var i = 0; i < _controllers.length; i++) {
      Future.delayed(Duration(milliseconds: i * 65), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final barW = s * 0.14;
    final maxH = s * 0.88;
    final gap = s * 0.04;

    final bars = SizedBox(
      width: s,
      height: s,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(_barColors.length, (i) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: gap),
              child: AnimatedBuilder(
                animation: _animations[i],
                builder: (context, _) => _Bar(
                  width: barW,
                  height: maxH * _animations[i].value,
                  color: _barColors[i],
                ),
              ),
            );
          }),
        ),
      ),
    );

    if (widget.label == null) return bars;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        bars,
        const SizedBox(height: 12),
        Text(
          widget.label!,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

// ── Private bar widget ──────────────────────────────────────────────────────

class _Bar extends StatelessWidget {
  const _Bar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(width * 0.12),
      ),
    );
  }
}

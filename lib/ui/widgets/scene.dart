import 'dart:math' as math;

import 'package:flutter/material.dart';

enum SceneLight { dawn, day, night }

/// Original illustrated water scene for a type of spot, lit for the time of day.
class SpotScene extends StatefulWidget {
  final String habitat;
  final SceneLight light;

  /// Moving water, clouds and a jumping fish. Keep off for lists of small cards.
  final bool animate;
  const SpotScene(this.habitat, {super.key, this.light = SceneLight.day, this.animate = false});
  @override
  State<SpotScene> createState() => _SpotSceneState();
}

class _SpotSceneState extends State<SpotScene> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      (_c ??= AnimationController(vsync: this, duration: const Duration(seconds: 24))).repeat();
    } else {
      _c?.stop();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _ScenePainter(widget.habitat, widget.light, _c)));
}

class _ScenePainter extends CustomPainter {
  final String habitat;
  final SceneLight light;
  final Animation<double>? clock; // One 24 s loop; every motion repeats a whole number of times in it.
  _ScenePainter(this.habitat, this.light, this.clock) : super(repaint: clock);

  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.clipRect(Offset.zero & s);
    final t = clock?.value ?? 0, tau = 2 * math.pi;
    final w = s.width, h = s.height, sea = h * .56;
    final night = light == SceneLight.night, dawn = light == SceneLight.dawn;
    Color dim(Color x) => night ? Color.lerp(x, const Color(0xFF07152F), .62)! : dawn ? Color.lerp(x, const Color(0xFFF2A36B), .14)! : x;
    Paint fill(Color x) => Paint()..color = dim(x);
    void gradient(Rect r, List<Color> colors) =>
        c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r));

    gradient(Rect.fromLTWH(0, 0, w, sea + 1), night
        ? const [Color(0xFF0A1B44), Color(0xFF2B4C8C)]
        : dawn ? const [Color(0xFF4C7FD6), Color(0xFFF7B98B)] : const [Color(0xFF2F86E8), Color(0xFFBFE2FB)]);
    final sun = Offset(w * .8, dawn ? sea - h * .05 : h * .2);
    c.drawCircle(sun, h * .14, Paint()..color = Colors.white.withValues(alpha: .16));
    c.drawCircle(sun, h * .08, Paint()..color = night ? const Color(0xFFEAF1FF) : const Color(0xFFFFE9A8));
    if (night) {
      for (var i = 0; i < 26; i++) {
        c.drawCircle(Offset((i * 61 % 100) / 100 * w, (i * 37 % 45) / 100 * h), i % 4 == 0 ? 1.6 : 1, Paint()..color = Colors.white70);
      }
    } else {
      for (final (x0, y, k) in [(.62, .3, .8), (.36, .4, .5)]) {
        final x = (x0 + t + .15) % 1.3 - .15; // Drift across and wrap off-screen.
        final p = Paint()..color = Colors.white.withValues(alpha: .75);
        for (final (dx, r) in [(-.55, .5), (0.0, .75), (.6, .55)]) {
          c.drawCircle(Offset(x * w + dx * h * .13 * k, y * h - r * h * .02), r * h * .075 * k, p);
        }
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x * w, y * h + h * .025 * k), width: h * .26 * k, height: h * .05 * k), Radius.circular(h)), p);
      }
    }

    // Distant hills
    Path hills(double base, double amp, double shift) {
      final p = Path()..moveTo(0, sea);
      for (var i = 0; i <= 40; i++) {
        final x = i / 40;
        p.lineTo(x * w, sea - h * (base + amp * (math.sin(x * 7 + shift) + .5 * math.sin(x * 17 + shift * 2))));
      }
      return p..lineTo(w, sea)..close();
    }

    c.drawPath(hills(.09, .035, .6), fill(const Color(0xFF7FA9C9)));
    c.drawPath(hills(.045, .022, 2.4), fill(const Color(0xFF4C8A78)));

    gradient(Rect.fromLTWH(0, sea, w, h - sea), night
        ? const [Color(0xFF24508F), Color(0xFF081C40)]
        : dawn ? const [Color(0xFFE2A78B), Color(0xFF1B5C93)] : const [Color(0xFF43B5CF), Color(0xFF0B5C9E)]);
    for (var i = 0; i < 16; i++) {
      final y = sea + (h - sea) * (i + 1) / 17, len = w * (.05 + (i * 7 % 5) * .02);
      final gx = (i * 43 % 100) / 100 * w + math.sin(t * tau * 6 + i) * 7;
      c.drawLine(Offset(gx, y), Offset(gx + len, y), Paint()..color = Colors.white.withValues(alpha: .28)..strokeWidth = 1.6..strokeCap = StrokeCap.round);
    }

    if (clock != null) _jumper(c, s, t, sea, fill(const Color(0xFF17345F)));

    switch (habitat) {
      case 'estuary':
        _bank(c, s, const [(.0, .78), (.22, .7), (.5, .74), (.36, .83), (.0, .9)], fill(const Color(0xFFE9CF98)));
        _bank(c, s, const [(1.0, .64), (.78, .62), (.6, .66), (.8, .71), (1.0, .72)], fill(const Color(0xFFE9CF98)));
        _reeds(c, s, .02, .84, fill(const Color(0xFF3F7F4E)));
        _reeds(c, s, .9, .69, fill(const Color(0xFF3F7F4E)));
      case 'surf':
        for (var i = 0; i < 3; i++) {
          final y = h * (.68 + i * .07);
          final p = Path()..moveTo(0, y);
          for (var x = 0; x <= 12; x++) {
            p.lineTo(x / 12 * w, y + math.sin(x * 1.3 + i * 2 + t * tau * 8) * h * .012 + math.sin(t * tau * 4 + i) * h * .012);
          }
          c.drawPath(p, Paint()..color = Colors.white.withValues(alpha: night ? .45 : .85)..style = PaintingStyle.stroke..strokeWidth = 3.0 + i..strokeJoin = StrokeJoin.round);
        }
        _bank(c, s, const [(.0, .88), (.35, .9), (.7, .86), (1.0, .9), (1.0, 1.02), (.0, 1.02)], fill(const Color(0xFFF0D7A0)));
      case 'rock':
        _bank(c, s, const [(1.0, .4), (.86, .44), (.76, .56), (.64, .68), (.72, .76), (1.0, .8)], fill(const Color(0xFF5B5F66)));
        _bank(c, s, const [(1.0, .4), (.88, .47), (.9, .6), (.82, .76), (1.0, .8)], fill(const Color(0xFF454950)));
        _bank(c, s, const [(.0, .74), (.1, .69), (.24, .78), (.12, .84), (.0, .84)], fill(const Color(0xFF5B5F66)));
      case 'pier':
        c.drawRect(Rect.fromLTWH(w * .38, h * .55, w * .62, h * .035), fill(const Color(0xFFDCE4EA)));
        for (var i = 0; i < 5; i++) {
          c.drawRect(Rect.fromLTWH(w * (.42 + i * .13), h * .585, w * .018, h * .2), fill(const Color(0xFF9DAFBC)));
        }
      case 'harbour':
        _bank(c, s, const [(.52, .62), (.58, .57), (1.0, .55), (1.0, .7), (.56, .69)], fill(const Color(0xFF8C98A3)));
        c.save();
        c.translate(w * .28, h * .73 + math.sin(t * tau * 8) * h * .008);
        c.rotate(math.sin(t * tau * 6) * .03);
        c.translate(-w * .28, -h * .73);
        _bank(c, s, const [(.14, .7), (.42, .7), (.37, .77), (.19, .77)], fill(Colors.white));
        c.drawRect(Rect.fromLTWH(w * .24, h * .63, w * .08, h * .07), fill(const Color(0xFF1463D8)));
        c.restore();
      case 'freshwater':
        for (var i = 0; i < 9; i++) {
          final x = w * (i / 8), top = sea - h * (.2 + (i * 5 % 4) * .03);
          c.drawPath(Path()..moveTo(x, top)..lineTo(x + h * .09, sea + 2)..lineTo(x - h * .09, sea + 2)..close(), fill(i.isEven ? const Color(0xFF2F6B4A) : const Color(0xFF3F8159)));
        }
        _reeds(c, s, .04, .82, fill(const Color(0xFF3F7F4E)));
    }
    c.restore();
  }

  /// A fish clears the water three times per loop, each time somewhere else.
  void _jumper(Canvas c, Size s, double t, double sea, Paint p) {
    final n = (t * 3).floor(), q = (t * 3 - n) / .16;
    final x = s.width * const [.3, .62, .46][n % 3], y = sea + s.height * .1, len = s.height * .11;
    if (q >= 0 && q <= 1) {
      final a = -1 + 2 * q; // Nose up, then nose down.
      c.save();
      c.translate(x + (q - .5) * s.height * .3, y - math.sin(q * math.pi) * s.height * .2);
      c.rotate(a * .9);
      c.drawPath(
        Path()
          ..moveTo(len / 2, 0)
          ..quadraticBezierTo(0, -len * .3, -len / 2, 0)
          ..lineTo(-len * .72, -len * .2)
          ..lineTo(-len * .72, len * .2)
          ..lineTo(-len / 2, 0)
          ..quadraticBezierTo(0, len * .3, len / 2, 0),
        p,
      );
      c.restore();
    }
    for (final (start, side) in const [(0.0, -1), (1.0, 1)]) {
      final r = (q - start) / 1.6;
      if (r <= 0 || r >= 1) continue;
      c.drawOval(Rect.fromCenter(center: Offset(x + side * s.height * .15, y), width: s.height * .3 * r, height: s.height * .06 * r), Paint()..color = Colors.white.withValues(alpha: (1 - r) * .8)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
  }

  void _bank(Canvas c, Size s, List<(double, double)> pts, Paint p) {
    final o = [for (final (x, y) in pts) Offset(x * s.width, y * s.height)];
    c.drawPath(Path()..addPolygon(o, true), p..strokeJoin = StrokeJoin.round);
    c.drawPath(Path()..addPolygon(o, true), Paint()..color = p.color..style = PaintingStyle.stroke..strokeWidth = 7..strokeJoin = StrokeJoin.round);
  }

  void _reeds(Canvas c, Size s, double x, double y, Paint p) {
    final line = Paint()..color = p.color..strokeWidth = 3..strokeCap = StrokeCap.round;
    for (var i = 0; i < 7; i++) {
      final base = Offset(s.width * x + i * 6, s.height * y);
      c.drawLine(base, base + Offset((i - 3) * 1.6, -s.height * (.1 + (i * 3 % 4) * .02)), line);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) => o.habitat != habitat || o.light != light || o.clock != clock;
}

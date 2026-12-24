import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/util.dart';
import '../../data/species.dart';
import '../../services/conditions.dart';
import '../theme.dart';
import 'common.dart';

bool reduceMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Loading animation: a rod casts, the hook lands and sends out ripples.
class CastLoader extends StatefulWidget {
  final String label;
  const CastLoader({super.key, this.label = 'Checking the water'});
  @override
  State<CastLoader> createState() => _CastLoaderState();
}

class _CastLoaderState extends State<CastLoader> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion(context) ? (_c..stop()..value = .55) : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.label, liveRegion: true,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RepaintBoundary(child: CustomPaint(size: const Size(220, 120), painter: _CastPainter(_c, context.cs.onSurface))),
          ExcludeSemantics(child: Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
}

class _CastPainter extends CustomPainter {
  final Animation<double> a;
  final Color ink;
  _CastPainter(this.a, this.ink) : super(repaint: a);

  @override
  void paint(Canvas c, Size s) {
    final t = a.value, water = s.height - 22;
    // 0-.2 wind up, .2-.32 whip forward, .32-.55 flight, then settle with ripples.
    final double swing = t < .2 ? Curves.easeInOut.transform(t / .2) * -.5 : t < .32 ? -.5 + Curves.easeOut.transform((t - .2) / .12) * 1.0 : .5 - Curves.easeInOut.transform(((t - .32) / .68).clamp(0, 1)) * .5;
    final base = Offset(26, water + 6), ang = -math.pi / 2 + .45 + swing * .8;
    final tip = base + Offset(math.cos(ang), math.sin(ang)) * 78;
    final line = Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 1.6..strokeCap = StrokeCap.round;
    c.drawLine(base, tip, Paint()..color = ink..strokeWidth = 4.5..strokeCap = StrokeCap.round);

    final land = Offset(s.width - 34, water);
    Offset hook;
    if (t < .28) {
      hook = tip + Offset(-4 - swing * 10, 22);
    } else if (t < .55) {
      final f = (t - .28) / .27, from = tip + const Offset(0, 14);
      hook = Offset.lerp(from, land, f)! - Offset(0, math.sin(f * math.pi) * 44);
    } else {
      hook = land;
    }
    final mid = Offset((tip.dx + hook.dx) / 2, math.min(tip.dy, hook.dy) - (t < .55 ? 12 : -26));
    c.drawPath(Path()..moveTo(tip.dx, tip.dy)..quadraticBezierTo(mid.dx, mid.dy, hook.dx, hook.dy), line);
    if (t < .57) {
      c.drawPath(Path()..moveTo(hook.dx, hook.dy)..relativeLineTo(0, 9)..relativeArcToPoint(const Offset(-9, 0), radius: const Radius.circular(4.5), clockwise: true)..relativeLineTo(0, -4), line..strokeWidth = 2.6);
    } else {
      for (var i = 0; i < 3; i++) {
        final r = ((t - .57) / .43 - i * .18).clamp(0.0, 1.0);
        if (r > 0) c.drawOval(Rect.fromCenter(center: land, width: 64 * r, height: 15 * r), Paint()..color = tideBlue.withValues(alpha: 1 - r)..style = PaintingStyle.stroke..strokeWidth = 2);
      }
    }
    final wave = Path()..moveTo(0, water + 6);
    for (var x = 0.0; x <= s.width; x += 4) {
      wave.lineTo(x, water + 6 + math.sin(x / 13 + t * 2 * math.pi) * 2.4);
    }
    c.drawPath(wave..lineTo(s.width, s.height)..lineTo(0, s.height)..close(), Paint()..color = tideBlue.withValues(alpha: .35));
  }

  @override
  bool shouldRepaint(_CastPainter o) => o.ink != ink;
}

/// Gentle bobbing for floating fish. [phase] keeps neighbours out of step.
class Bobbing extends StatefulWidget {
  final Widget child;
  final double phase;
  const Bobbing({super.key, required this.child, this.phase = 0});
  @override
  State<Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<Bobbing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final v = math.sin((_c.value + widget.phase) * 2 * math.pi);
          return Transform.translate(offset: Offset(0, v * 5), child: Transform.rotate(angle: v * .035, child: child));
        },
      );
}

/// Fish leaps out of the water. Tap anywhere to close.
Future<void> celebrateCatch(BuildContext context, {required String speciesId, double? length, bool newSpecies = false, bool personalBest = false}) {
  final sp = species.where((s) => s.id == speciesId).firstOrNull;
  HapticFeedback.heavyImpact();
  return showGeneralDialog<void>(
    context: context, barrierDismissible: true, barrierLabel: 'Close', barrierColor: const Color(0xF004142E),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) => _Celebration(sp, length, newSpecies, personalBest),
  );
}

class _Celebration extends StatefulWidget {
  final Species? sp;
  final double? length;
  final bool newSpecies, personalBest;
  const _Celebration(this.sp, this.length, this.newSpecies, this.personalBest);
  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  Timer? _close;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_close != null) return;
    reduceMotion(context) ? _c.value = 1 : _c.forward();
    _close = Timer(const Duration(milliseconds: 4200), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _close?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), sp = widget.sp;
    final headline = widget.newSpecies ? 'New species!' : widget.personalBest ? 'Personal best!' : 'Fish on!';
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // Jump arc for the first 70%, then hang above the water.
            final jump = t < .7 ? math.sin((t / .7) * math.pi * .62) : math.sin(math.pi * .62);
            final rise = size.height * .34 * jump / math.sin(math.pi * .5);
            final show = Curves.easeOutBack.transform(((t - .4) / .35).clamp(0, 1));
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _SplashPainter(t))),
              Positioned(
                left: 0, right: 0, top: size.height * .72 - rise - 90,
                child: Transform.rotate(angle: -.75 + .75 * (t / .7).clamp(0, 1), child: sp == null ? const Icon(Icons.phishing, size: 130, color: Colors.white) : Center(child: FishSprite(sp, height: 170))),
              ),
              Positioned(
                left: 24, right: 24, top: size.height * .14,
                child: Transform.scale(
                  scale: show,
                  child: Column(children: [
                    Text(headline, textAlign: TextAlign.center, style: context.tt.displaySmall?.copyWith(color: widget.newSpecies || widget.personalBest ? const Color(0xFFFFD75E) : Colors.white, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text([sp?.name ?? 'Catch', if ((widget.length ?? 0) > 0) '${widget.length!.toStringAsFixed(widget.length! % 1 == 0 ? 0 : 1)} cm'].join(', '),
                        textAlign: TextAlign.center, style: context.tt.headlineSmall?.copyWith(color: Colors.white)),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _SplashPainter extends CustomPainter {
  final double t;
  _SplashPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final y = s.height * .72, cx = s.width / 2;
    for (var layer = 0; layer < 2; layer++) {
      final p = Path()..moveTo(0, y + layer * 26);
      for (var x = 0.0; x <= s.width + 8; x += 8) {
        final d = (x - cx).abs() / s.width;
        p.lineTo(x, y + layer * 26 + math.sin(x / 34 + t * 9 + layer * 2) * 6 - math.sin(t * math.pi) * 26 * math.exp(-d * d * 60));
      }
      c.drawPath(p..lineTo(s.width, s.height)..lineTo(0, s.height)..close(), Paint()..color = [const Color(0xFF1463D8), const Color(0xFF0B3B86)][layer]);
    }
    final r = math.Random(7);
    for (var i = 0; i < 46; i++) {
      final a = -math.pi * (.15 + r.nextDouble() * .7), v = s.height * (.45 + r.nextDouble() * .55), delay = r.nextDouble() * .12, size = 2 + r.nextDouble() * 5;
      final q = ((t - delay) / .75).clamp(0.0, 1.0);
      if (q <= 0 || q >= 1) continue;
      final pos = Offset(cx + math.cos(a) * v * q * .55, y + math.sin(a) * v * q * .8 + s.height * .75 * q * q);
      if (pos.dy < y + 8) c.drawCircle(pos, size, Paint()..color = Color.lerp(Colors.white, tideBlue, r.nextDouble())!.withValues(alpha: 1 - q * .6));
    }
  }

  @override
  bool shouldRepaint(_SplashPainter o) => o.t != t;
}

/// 24-hour dial of the coming day: coloured by score, with a hook pointing at now.
class BiteClock extends StatefulWidget {
  final Series series;
  const BiteClock(this.series, {super.key});
  @override
  State<BiteClock> createState() => _BiteClockState();
}

class _BiteClockState extends State<BiteClock> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), i = widget.series.nowIndex();
    final next = widget.series.hours.skip(i).take(24).toList();
    if (next.length < 24) return const SizedBox();
    final live = next.first.s.score;
    // Next hour that is clearly good, or else the best one coming.
    final best = next.map((h) => h.s.score).reduce(math.max);
    final target = live >= 65 ? null : next.skip(1).where((h) => h.s.score >= math.min(65, best)).firstOrNull;
    final tide = next.first.tide?.next;
    return Row(children: [
      Semantics(
        label: 'Next 24 hours. Score now $live.',
        child: SizedBox.square(
          dimension: 148,
          child: CustomPaint(
            painter: _DialPainter(next, now, context.cs.onSurface, context.muted),
            child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text('$live', style: context.tt.headlineLarge?.copyWith(height: 1)), Text('now', style: TextStyle(color: context.muted))])),
          ),
        ),
      ),
      const SizedBox(width: 18),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(live >= 65 ? 'Get a line in' : target == null ? 'Slow day' : 'Next good bite', style: context.tt.titleLarge),
          if (target != null) ...[
            Text('in ${fmtDuration(target.h.time.difference(now))}', style: context.tt.headlineSmall?.copyWith(color: context.cs.primary)),
            Text('${weekdays[target.h.time.weekday - 1]} ${fmtTime(target.h.time)}, score ${target.s.score}', style: TextStyle(color: context.muted)),
          ],
          if (tide != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${tide.high ? 'High' : 'Low'} tide in ${fmtDuration(tide.time.difference(now))}', style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      ),
    ]);
  }
}

class _DialPainter extends CustomPainter {
  final List<ScoredHour> hrs;
  final DateTime now;
  final Color ink, muted;
  _DialPainter(this.hrs, this.now, this.ink, this.muted);

  static double _angle(double hour) => hour / 24 * 2 * math.pi - math.pi / 2; // Midnight at the top.

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2 - 20;
    for (final h in hrs) {
      final a = _angle(h.h.time.hour.toDouble());
      c.drawArc(Rect.fromCircle(center: o, radius: r), a + .02, math.pi / 12 - .04, false,
          Paint()..color = scoreColor(h.s.score).withValues(alpha: h.h.isDay ? 1 : .6)..style = PaintingStyle.stroke..strokeWidth = 8 + h.s.score / 100 * 8);
    }
    for (final (h, t) in const [(0, '00'), (6, '06'), (12, '12'), (18, '18')]) {
      final a = _angle(h.toDouble()), tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, o + Offset(math.cos(a), math.sin(a)) * (r + 15) - Offset(tp.width / 2, tp.height / 2));
    }
    final a = _angle(now.hour + now.minute / 60);
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a + math.pi / 2);
    // Line and hook as the clock hand.
    final p = Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    c.drawLine(Offset(0, -r + 26), Offset(0, -r - 4), p);
    c.drawPath(Path()..moveTo(0, -r + 26)..arcToPoint(Offset(-9, -r + 26), radius: const Radius.circular(4.5))..lineTo(-9, -r + 20), p);
    c.restore();
  }

  @override
  bool shouldRepaint(_DialPainter old) => old.now != now || old.hrs.first != hrs.first || old.ink != ink;
}

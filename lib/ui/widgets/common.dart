import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/fish_art.dart';
import '../../data/fish_photos.dart';
import '../../data/species.dart';
import '../../services/conditions.dart';
import '../theme.dart';

/// Circular 0–100 score gauge.
class ScoreGauge extends StatelessWidget {
  final int score;
  final double size;
  const ScoreGauge(this.score, {super.key, this.size = 92});
  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _GaugePainter(score, scoreColor(score), context.chip),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$score', style: context.tt.headlineMedium?.copyWith(height: 1, fontSize: size * .34)),
              Text(scoreLabel(score), style: TextStyle(fontSize: size * .13, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

class _GaugePainter extends CustomPainter {
  final int score;
  final Color color, track;
  _GaugePainter(this.score, this.color, this.track);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(5, 5, s.width - 10, s.height - 10);
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 9..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, math.pi * 2, false, p..color = track);
    c.drawArc(r, -math.pi / 2, math.pi * 2 * score / 100, false, p..color = color);
  }

  @override
  bool shouldRepaint(_GaugePainter o) => o.score != score || o.track != track;
}

/// Moon disc with lit portion (mirrored for the southern hemisphere).
class MoonIcon extends StatelessWidget {
  final double frac, size;
  final bool south;
  const MoonIcon(this.frac, {super.key, this.size = 22, this.south = true});
  @override
  Widget build(BuildContext context) => Transform.flip(flipX: south, child: CustomPaint(size: Size.square(size), painter: _MoonPainter(frac)));
}

class _MoonPainter extends CustomPainter {
  final double frac;
  _MoonPainter(this.frac);
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2, cx = r, cy = r;
    c.drawCircle(Offset(cx, cy), r, Paint()..color = const Color(0xFF26323A));
    final k = math.cos(2 * math.pi * frac); // 1 new → -1 full
    final waxing = frac < .5;
    final path = Path()..moveTo(cx, cy - r);
    // Lit limb: right half when waxing (northern view), left when waning.
    path.arcToPoint(Offset(cx, cy + r), radius: Radius.circular(r), clockwise: waxing);
    // Terminator ellipse back to the top.
    final rx = (k.abs() * r).clamp(0.01, r);
    final bulgeOut = k < 0; // gibbous
    path.arcToPoint(Offset(cx, cy - r), radius: Radius.elliptical(rx, r), clockwise: waxing ? bulgeOut : !bulgeOut);
    c.drawPath(path, Paint()..color = const Color(0xFFE9EEF5));
  }

  @override
  bool shouldRepaint(_MoonPainter o) => o.frac != frac;
}

/// Arrow showing where the wind is blowing TO (meteorological direction + 180°).
class WindArrow extends StatelessWidget {
  final double? deg;
  final double size;
  const WindArrow(this.deg, {super.key, this.size = 20});
  @override
  Widget build(BuildContext context) =>
      Transform.rotate(angle: ((deg ?? 0) + 180) * math.pi / 180, child: Icon(Icons.navigation, size: size, color: context.cs.primary));
}

({IconData icon, Color color, String text}) weatherOf(int? code, {bool day = true}) {
  final c = code ?? 0;
  if (c == 0) return (icon: day ? Icons.wb_sunny : Icons.nightlight_round, color: const Color(0xFFF6C343), text: 'Clear');
  if (c <= 2) return (icon: day ? Icons.wb_cloudy_outlined : Icons.nights_stay_outlined, color: const Color(0xFFF2B33D), text: 'Partly cloudy');
  if (c == 3) return (icon: Icons.cloud, color: const Color(0xFF9AAAB2), text: 'Overcast');
  if (c <= 48) return (icon: Icons.foggy, color: const Color(0xFF9AAAB2), text: 'Fog');
  if (c <= 57) return (icon: Icons.grain, color: tideBlue, text: 'Drizzle');
  if (c <= 67) return (icon: Icons.water_drop, color: tideBlue, text: 'Rain');
  if (c <= 77) return (icon: Icons.ac_unit, color: const Color(0xFF9AAAB2), text: 'Snow');
  if (c <= 82) return (icon: Icons.grain, color: tideBlue, text: 'Showers');
  if (c <= 86) return (icon: Icons.ac_unit, color: const Color(0xFF9AAAB2), text: 'Snow showers');
  return (icon: Icons.thunderstorm, color: const Color(0xFF7E57C2), text: 'Thunderstorm');
}

/// Game-style fish sprite on an underwater backdrop with a sandy floor.
class FishSprite extends StatelessWidget {
  final Species sp;
  final double height;
  final bool silhouette;
  const FishSprite(this.sp, {super.key, this.height = 120, this.silhouette = false});
  @override
  Widget build(BuildContext context) {
    final svg = SvgPicture.string(fishSvg(sp), height: height,
        colorFilter: silhouette ? ColorFilter.mode(Colors.black.withValues(alpha: .25), BlendMode.srcIn) : null);
    return svg;
  }
}

class FishBackdrop extends StatelessWidget {
  final Widget child;
  final bool greyed;
  const FishBackdrop({super.key, required this.child, this.greyed = false});
  @override
  Widget build(BuildContext context) {
    final box = Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(0, 1.2), radius: 1.3, colors: [Color(0xFF7CC4F2), Color(0xFF2E7FD6), Color(0xFF1557B8)], stops: [0, .55, 1]),
      ),
      child: Stack(children: [
        Positioned(left: 0, right: 0, bottom: 0, height: 16, child: CustomPaint(painter: _SandPainter())),
        Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: child)),
      ]),
    );
    return greyed ? ColorFiltered(colorFilter: const ColorFilter.matrix(_grey), child: box) : box;
  }

  static const _grey = <double>[.5, .4, .1, 0, 0, .3, .6, .1, 0, 0, .3, .4, .3, 0, 0, 0, 0, 0, 1, 0];
}

class _SandPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    for (var x = 0.0; x < s.width; x += 28) {
      c.drawRect(Rect.fromLTWH(x, 0, 14, s.height), Paint()..color = const Color(0xFFD9C48F));
      c.drawRect(Rect.fromLTWH(x + 14, 0, 14, s.height), Paint()..color = const Color(0xFFCCB57D));
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// Real photo of a species, falling back to the drawn sprite.
class FishPhotoImage extends StatelessWidget {
  final Species sp;
  const FishPhotoImage(this.sp, {super.key});
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 2,
        child: fishPhotos.containsKey(sp.id)
            ? Image.asset('assets/fish/${sp.id}.jpg', fit: BoxFit.cover, semanticLabel: 'Photo of ${sp.name}', errorBuilder: (_, _, _) => FishBackdrop(child: FishSprite(sp)))
            : FishBackdrop(child: FishSprite(sp)),
      );
}

/// Photographer credit required by the photo licences; opens the original.
class FishPhotoCredit extends StatelessWidget {
  final Species sp;
  const FishPhotoCredit(this.sp, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = fishPhotos[sp.id];
    if (p == null) return const SizedBox();
    final style = TextStyle(fontSize: 12, color: context.muted);
    Widget link(String text, String url) => InkWell(
          onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(text, style: style.copyWith(decoration: TextDecoration.underline))),
        );
    return Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      link('Photo: ${p.by}, iNaturalist', p.page),
      link(p.license, p.licenseUrl),
      Text('cropped', style: style),
    ]);
  }
}

/// Full-screen photo with pinch zoom.
void openFishPhoto(BuildContext context, Species sp) => showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(children: [
          Positioned.fill(child: InteractiveViewer(maxScale: 5, child: Center(child: FishPhotoImage(sp)))),
          Positioned(top: 12, right: 12, child: SafeArea(child: IconButton.filled(tooltip: 'Close', onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)))),
        ]),
      ),
    );

class Pill extends StatelessWidget {
  final String text;
  final Color? bg, fg;
  const Pill(this.text, {super.key, this.bg, this.fg});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg ?? context.chip, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
      );
}

class WarnBox extends StatelessWidget {
  final String text;
  const WarnBox(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3A1E10) : const Color(0xFFFFF1E8),
            borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFFB38A) : const Color(0xFFB03A0A), fontWeight: FontWeight.w600)),
      );
}

/// Species card: sprite, likelihood, sizes, bait, rules, tip.
class FishCard extends StatelessWidget {
  final SpeciesMatch m;

  /// Off in the Fish-dex, where there is no spot to be likely at.
  final bool showLikelihood;
  const FishCard(this.m, {super.key, this.showLikelihood = true});
  @override
  Widget build(BuildContext context) {
    final sp = m.sp;
    final lkColor = m.likelihood == 'Common' ? good : m.likelihood == 'Possible' ? const Color(0xFFF2C14E) : context.chip;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 74, child: Text(k, style: TextStyle(color: context.muted, fontWeight: FontWeight.w600))),
            Expanded(child: Text(v)),
          ]),
        );
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: context.chip, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(onTap: () => openFishPhoto(context, sp), child: FishPhotoImage(sp)),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(sp.name, style: context.tt.titleLarge)),
              if (showLikelihood) Pill(m.likelihood, bg: lkColor, fg: m.likelihood == 'Occasional' ? null : (m.likelihood == 'Common' ? Colors.white : const Color(0xFF3B2D00))),
            ]),
            Text(sp.alt, style: TextStyle(color: context.muted, fontSize: 13.5)),
            const SizedBox(height: 6),
            row('Typical', sp.typical),
            row('Big one', sp.max),
            row('Bait', sp.bait.take(3).join(', ')),
            row('Rules', sp.reg),
            if (m.closed) WarnBox('${sp.closedText} — release if caught') else if (!m.inSeason) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Out of peak season', style: TextStyle(color: context.muted))),
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.only(left: 10),
              decoration: const BoxDecoration(border: Border(left: BorderSide(color: accent, width: 3))),
              child: Text(sp.tip, style: const TextStyle(fontSize: 14)),
            ),
            const SizedBox(height: 6),
            FishPhotoCredit(sp),
          ]),
        ),
      ]),
    );
  }
}

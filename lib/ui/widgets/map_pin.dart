import 'package:flutter/material.dart';

import '../../services/conditions.dart';
import '../theme.dart';

const _ink = Color(0xFF0A1B38);

/// Map marker showing the live fishing score; grey with a bar where fishing is prohibited.
class SpotPin extends StatelessWidget {
  final int? score;
  final String name;
  final bool custom, selected, closed, label;
  const SpotPin({super.key, required this.name, this.score, this.custom = false, this.selected = false, this.closed = false, this.label = false});

  static const width = 120.0, height = 70.0;

  @override
  Widget build(BuildContext context) {
    final color = closed ? const Color(0xFF8792A2) : score == null ? accent : scoreColor(score!);
    return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
      AnimatedScale(
        scale: selected ? 1.22 : 1, duration: const Duration(milliseconds: 150), alignment: Alignment.bottomCenter,
        child: SizedBox(
          width: 40, height: 48,
          child: CustomPaint(
            painter: _PinPainter(color, selected),
            child: Align(
              alignment: const Alignment(0, -.42),
              child: closed
                  ? const Icon(Icons.block, size: 22, color: Colors.white)
                  : score == null
                      ? const Icon(Icons.phishing, size: 20, color: Colors.white)
                      : Text('$score', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, height: 1, color: _ink)),
            ),
          ),
        ),
      ),
      SizedBox(
        height: 18,
        child: !label ? null : _MapLabel(custom ? '★ $name' : name),
      ),
    ]);
  }
}

/// Text with a white halo, readable on any map.
class _MapLabel extends StatelessWidget {
  final String text;
  const _MapLabel(this.text);
  @override
  Widget build(BuildContext context) {
    Text t(TextStyle s) => Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: s);
    const base = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.3);
    return Stack(alignment: Alignment.center, children: [
      t(base.copyWith(foreground: Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..strokeJoin = StrokeJoin.round..color = Colors.white)),
      ExcludeSemantics(child: t(base.copyWith(color: _ink))),
    ]);
  }
}

/// Several spots too close to tell apart at this zoom.
class ClusterPin extends StatelessWidget {
  final int count;
  final int? best;
  const ClusterPin({super.key, required this.count, this.best});
  @override
  Widget build(BuildContext context) => Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _ink, shape: BoxShape.circle, border: Border.all(color: best == null ? Colors.white : scoreColor(best!), width: 4),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2))],
        ),
        child: Text('$count', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
      );
}

class _PinPainter extends CustomPainter {
  final Color color;
  final bool selected;
  _PinPainter(this.color, this.selected);
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(20, 47)
      ..cubicTo(17, 40, 3, 33, 3, 19)
      ..arcToPoint(const Offset(37, 19), radius: const Radius.circular(17))
      ..cubicTo(37, 33, 23, 40, 20, 47)
      ..close();
    c.drawShadow(p, Colors.black, 4, false);
    c.drawPath(p, Paint()..color = color);
    c.drawPath(p, Paint()..color = selected ? _ink : Colors.white..style = PaintingStyle.stroke..strokeWidth = 2.6);
  }

  @override
  bool shouldRepaint(_PinPainter o) => o.color != color || o.selected != selected;
}

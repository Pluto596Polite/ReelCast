import 'package:flutter/material.dart';

import '../../services/game_plan.dart';
import '../theme.dart';

/// Labelled drawing of a rig: main line, swivel, leader and hook or lure.
class RigDiagram extends StatelessWidget {
  final Rig rig;
  const RigDiagram(this.rig, {super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${rig.name}: main line, ${rig.lure ? '' : 'sliding sinker ${rig.weight}, '}swivel, leader ${rig.leader}, ${rig.lure ? 'lure ${rig.weight}' : 'hook ${rig.hook}'}',
        child: SizedBox(height: 104, width: double.infinity, child: CustomPaint(painter: _RigPainter(rig, context.cs.onSurface, context.muted))),
      );
}

class _RigPainter extends CustomPainter {
  final Rig rig;
  final Color ink, muted;
  _RigPainter(this.rig, this.ink, this.muted);

  @override
  void paint(Canvas c, Size s) {
    const y = 34.0;
    final w = s.width, swivel = w * .46, end = w * .84;
    Paint line(Color col, double width) => Paint()..color = col..style = PaintingStyle.stroke..strokeWidth = width..strokeCap = StrokeCap.round;

    c.drawLine(const Offset(0, y), Offset(swivel - 7, y), line(const Color(0xFFD9A400), 3));
    c.drawLine(Offset(swivel + 7, y), Offset(end, y), line(tideBlue, 2.5));
    c.drawCircle(Offset(swivel - 5, y), 5, line(ink, 2.5));
    c.drawCircle(Offset(swivel + 5, y), 5, line(ink, 2.5));

    if (rig.lure) {
      final body = Path()
        ..moveTo(end, y)
        ..quadraticBezierTo(end + 12, y - 11, end + 32, y)
        ..lineTo(end + 42, y - 8)
        ..lineTo(end + 42, y + 8)
        ..lineTo(end + 32, y)
        ..quadraticBezierTo(end + 12, y + 11, end, y);
      c.drawPath(body, Paint()..color = accent);
      c.drawCircle(Offset(end + 7, y - 2), 2, Paint()..color = Colors.white);
    } else {
      final sinker = w * .24;
      c.drawLine(Offset(sinker, y), Offset(sinker, y + 9), line(ink, 2));
      c.drawPath(
        Path()
          ..moveTo(sinker, y + 8)
          ..quadraticBezierTo(sinker + 13, y + 28, sinker, y + 30)
          ..quadraticBezierTo(sinker - 13, y + 28, sinker, y + 8),
        Paint()..color = const Color(0xFF7C8A91),
      );
      c.drawPath(
        Path()
          ..moveTo(end, y)
          ..lineTo(end + 14, y)
          ..arcToPoint(Offset(end + 14, y + 20), radius: const Radius.circular(10))
          ..lineTo(end + 7, y + 13),
        line(ink, 3),
      );
      _text(c, rig.weight, Offset(sinker, y + 34), w * .44);
    }
    _text(c, 'Main line', Offset(w * .1, 6), w * .3);
    _text(c, 'Swivel', Offset(swivel, 6), w * .2);
    _text(c, rig.leader, Offset((swivel + end) / 2, y + (rig.lure ? 14 : 34)), w * .34);
    _text(c, rig.lure ? rig.weight : 'Hook ${rig.hook}', Offset(w - w * .15, 6), w * .3);
  }

  void _text(Canvas c, String t, Offset top, double maxW) {
    final tp = TextPainter(text: TextSpan(text: t, style: TextStyle(fontSize: 12.5, height: 1.15, color: muted, fontWeight: FontWeight.w600)), textAlign: TextAlign.center, textDirection: TextDirection.ltr, maxLines: 2)..layout(maxWidth: maxW);
    tp.paint(c, Offset(top.dx - tp.width / 2, top.dy));
  }

  @override
  bool shouldRepaint(_RigPainter o) => o.rig != rig || o.ink != ink;
}

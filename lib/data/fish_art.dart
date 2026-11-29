// 2D "game sprite" fish renderer: builds an SVG per species from parameters that match its
// real body depth, fin layout, tail shape, colours and markings (see species.dart → art).
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;

import 'species.dart';

const _out = '#10202a';
final _cache = <String, String>{};

String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
String _f(double x) => x.toStringAsFixed(1);

String fishSvg(Species sp) => _cache.putIfAbsent(sp.id, () => _build(sp));

String _build(Species sp) {
  final a = sp.art;
  final id = 'f${sp.id}';
  const cy = 82.0, x0 = 24.0, L = 198.0;
  final H = a.depth * 200;
  final ped = math.max(5.0, H * 0.12);
  final pab = {'big': [.42, .72], 'pointed': [.62, .68], 'small': [.5, .8], 'barbel': [.38, .6]}[a.mouth] ?? [.5, .72];
  final pa = pab[0], pb = pab[1];
  final tMax = pa / (pa + pb);
  final fMax = math.pow(tMax, pa) * math.pow(1 - tMax, pb);
  double half(double t) => (H / 2) * (math.pow(t, pa) * math.pow(1 - t, pb) / fMax) + ped * t;
  double X(double t) => x0 + L * t;
  double top(double t) => cy - half(t) * 1.06;
  double bot(double t) => cy + half(t) * 0.94;

  const n = 44;
  final ts = [for (var i = 0; i <= n; i++) i / n];
  final body = 'M${X(0)},$cy ${ts.map((t) => 'L${_f(X(t))},${_f(top(t))}').join(' ')} '
      '${ts.reversed.map((t) => 'L${_f(X(t))},${_f(bot(t))}').join(' ')}Z';

  // Tail
  final tx = X(1) - 4, tH = math.max(H * 0.62, 29.0), te = tx + math.max(52.0, H * 0.7);
  final tail = {
    'forked': 'M$tx,${cy - ped} L$te,${cy - tH} Q${te - 22},$cy $te,${cy + tH} L$tx,${cy + ped}Z',
    'deepfork': 'M$tx,${cy - ped} L${te + 6},${cy - tH - 4} Q${tx + 14},$cy ${te + 6},${cy + tH + 4} L$tx,${cy + ped}Z',
    'truncate': 'M$tx,${cy - ped} L${te - 6},${cy - tH * .85} Q$te,$cy ${te - 6},${cy + tH * .85} L$tx,${cy + ped}Z',
    'rhomboid': 'M$tx,${cy - ped} Q${te - 14},${cy - tH * .85} $te,$cy Q${te - 14},${cy + tH * .85} $tx,${cy + ped}Z',
    'rounded': 'M$tx,${cy - ped} C${te + 4},${cy - tH * .9} ${te + 4},${cy + tH * .9} $tx,${cy + ped}Z',
  }[a.tail]!;
  final rays = [-.6, -.3, 0, .3, .6].map((k) => 'M${tx + 4},${cy + k * ped} L${te - 10},${cy + k * tH * .8}').join(' ');

  // Fins
  String finAlong(double t1, double t2, double hgt, bool spiny) {
    const steps = 14;
    final pts = <String>[];
    for (var i = 0; i <= steps; i++) {
      final t = t1 + (t2 - t1) * i / steps;
      final env = math.pow(math.sin(math.pi * i / steps), .6);
      final spike = spiny ? (i.isEven ? 1.15 : .8) : 1;
      pts.add('${_f(X(t))},${_f(top(t) - hgt * env * spike)}');
    }
    return 'M${X(t1)},${top(t1) + 2} L${pts.join(' L')} L${X(t2)},${top(t2) + 2}Z';
  }

  final fh = math.max(12.0, H * .32);
  final dorsal = {
    'long': finAlong(.3, .62, fh, true) + finAlong(.6, .88, fh * .8, false),
    'split': finAlong(.3, .5, fh * 1.05, true) + finAlong(.56, .86, fh * .75, false),
    'low': finAlong(.38, .5, fh * .35, true) + finAlong(.55, .86, fh * .85, false),
    'eel': finAlong(.3, .97, fh * .55, false),
  }[a.dorsal]!;
  final anal = a.dorsal == 'eel'
      ? 'M${X(.45)},${bot(.45) - 2} ${List.generate(12, (i) {
          final t = .45 + .52 * i / 11;
          return 'L${_f(X(t))},${_f(bot(t) + fh * .5 * math.pow(math.sin(math.pi * i / 11), .5))}';
        }).join(' ')} L${X(.97)},${bot(.97) - 2}Z'
      : 'M${X(.64)},${bot(.64) - 2} L${X(.7)},${bot(.7) + fh * .75} L${X(.82)},${bot(.82) + fh * .4} L${X(.84)},${bot(.84) - 2}Z';
  final pelvic = 'M${X(.33)},${bot(.33) - 2} L${X(.36)},${bot(.36) + fh * .7} L${X(.44)},${bot(.44) + 1}Z';
  final px = X(.27), py = cy + H * .08;
  final pect = 'M$px,$py Q${px + 26},${py - 8} ${px + 34},${py + 6} Q${px + 18},${py + 12} $px,${py + 4}Z';

  // Head
  final er = a.mouth == 'barbel' ? 3.5 : math.min(9.0, math.max(5.0, H * .1));
  final ex = X(.085) + er * .4, ey = top(.085) + half(.085) * .55;
  final gill = 'M${X(.2)},${top(.2) + 4} Q${X(.25)},$cy ${X(.2)},${bot(.2) - 3}';
  final mouth = a.mouth == 'big' ? 'M${x0 + 1},${cy + 1} L${x0 + 20},${cy + 6}' : 'M${x0 + 1},${cy + 1} L${x0 + 9},${cy + 3}';
  final barbels = a.mouth == 'barbel'
      ? '<path d="M${x0 + 3},${cy + 2} q-14,10 -10,26 M${x0 + 6},${cy + 3} q-4,14 4,22 M${x0 + 2},${cy - 2} q-16,-4 -18,8" stroke="$_out" stroke-width="2" fill="none" stroke-linecap="round"/>'
      : '';
  final lateral = 'M${X(.2)},${top(.2) + half(.2) * .55} ${ts.where((t) => t > .2).map((t) => 'L${_f(X(t))},${_f(top(t) + half(t) * .62)}').join(' ')}';

  // Markings (clipped to the body)
  var seed = sp.id.codeUnits.fold<int>(7, (s, c) => (s * 31 + c) & 0x7fffffff);
  double rnd() => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
  final accent = _hex(a.accent);
  String bars(int count, double w, String col, double op) => List.generate(count, (i) {
        final t = .25 + .68 * i / (count - 1);
        return '<rect x="${_f(X(t) - w / 2)}" y="${_f(cy - H)}" width="${_f(w)}" height="${_f(H * 2)}" fill="$col" opacity="$op" transform="skewX(-4)"/>';
      }).join();
  String stripes(int count, String col, double op, double sw) => List.generate(count, (i) {
        final k = -.75 + 1.5 * i / (count - 1);
        return '<path d="M${_f(X(.15))},${_f(cy + k * H * .4)} ${ts.where((t) => t > .15).map((t) => 'L${_f(X(t))},${_f(cy + k * half(t) * .95)}').join(' ')}" stroke="$col" stroke-width="$sw" fill="none" opacity="$op"/>';
      }).join();
  String dots(int count, String col, double rad, double yBias) => List.generate(count, (_) {
        final t = .15 + rnd() * .8, y = top(t) + half(t) * 2 * (rnd() * yBias);
        return '<circle cx="${_f(X(t))}" cy="${_f(y)}" r="${_f(rad * (.6 + rnd() * .6))}" fill="$col"/>';
      }).join();

  final ts2 = ts.where((t) => t > .22).toList();
  final pattern = switch (a.pattern) {
    'sheen' => '<path d="M${X(.3)},${cy - H} L${X(.45)},${cy - H} L${X(.3)},${cy + H} L${X(.15)},${cy + H}Z" fill="#ffffff" opacity=".12"/>',
    'pecspot' => '<ellipse cx="${px + 3}" cy="${py + 1}" rx="7" ry="6" fill="$accent" opacity=".85"/>',
    'faintbars' => bars(6, H * .18, accent, .28),
    'tailspot' => '${bars(5, H * .14, '#5b666b', .18)}<ellipse cx="${X(.93)}" cy="${cy - 1}" rx="${ped + 6}" ry="${ped + 4}" fill="$accent"/>',
    'zebra' => '${bars(5, H * .2, accent, .9)}<rect x="$x0" y="${cy - H}" width="${L * .14}" height="${H * 2}" fill="$accent" opacity=".85"/>',
    'spots' => dots(42, accent, 2.3, .55),
    'wavyline' => '<path d="M${X(.22)},${cy - H * .05} ${List.generate(ts2.length, (i) => 'L${_f(X(ts2[i]))},${_f(cy - H * .05 + math.sin(i * .9) * 5)}').join(' ')}" stroke="$accent" stroke-width="4" fill="none"/>',
    'yellowbelly' => '<rect x="$x0" y="${cy + H * .12}" width="$L" height="$H" fill="$accent" opacity=".45"/>',
    'goldstripes' => stripes(9, accent, .95, 2.6),
    'greystripes' => stripes(7, accent, .35, 1.6),
    'bassband' => '<path d="M${X(.18)},$cy ${List.generate(ts.where((t) => t > .18).length, (i) {
        final t = ts.where((t) => t > .18).elementAt(i);
        return 'L${_f(X(t))},${_f(cy - 3 + (i.isOdd ? 6 : -4))}';
      }).join(' ')}" stroke="$accent" stroke-width="9" fill="none" opacity=".75" stroke-linejoin="round"/>',
    'scales' => [
        for (var row = 0; row < 6; row++)
          for (var col = 0; col < 11; col++)
            () {
              final t = .2 + col * .07 + (row % 2) * .035;
              final y = top(t) + 6 + row * (half(t) * 2 - 8) / 5;
              return '<path d="M${_f(X(t) - 7)},${_f(y)} q7,9 14,0" stroke="$accent" stroke-width="1.6" fill="none" opacity=".8"/>';
            }()
      ].join(),
    'mottle' => dots(30, accent, 4.5, .7),
    _ => '',
  };

  final fin = _hex(a.fin);
  return '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 170">
<defs>
<linearGradient id="${id}g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${_hex(a.back)}"/><stop offset=".55" stop-color="${_hex(a.belly)}"/><stop offset="1" stop-color="${_hex(a.belly)}"/></linearGradient>
<linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset=".6" stop-color="#000000" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity=".22"/></linearGradient>
<clipPath id="${id}c"><path d="$body"/></clipPath>
</defs>
<ellipse cx="150" cy="${_f(cy + H * .6 + 24)}" rx="110" ry="7" fill="#000000" opacity=".14"/>
<g stroke="$_out" stroke-width="2.4" stroke-linejoin="round">
<path d="$tail" fill="$fin"/><path d="$rays" stroke="#000000" stroke-opacity=".25" stroke-width="1.2" fill="none"/>
<path d="$dorsal" fill="$fin"/><path d="$anal" fill="$fin"/><path d="$pelvic" fill="$fin"/>
<path d="$body" fill="url(#${id}g)"/>
</g>
<g clip-path="url(#${id}c)">
$pattern
<path d="$body" fill="url(#${id}s)"/>
<ellipse cx="${X(.4)}" cy="${cy - H * .3}" rx="${L * .28}" ry="${H * .12}" fill="#ffffff" opacity=".22"/>
</g>
<path d="$body" fill="none" stroke="$_out" stroke-width="2.6" stroke-linejoin="round"/>
<path d="$lateral" fill="none" stroke="$_out" stroke-opacity=".35" stroke-width="1.3" stroke-dasharray="3 3"/>
<path d="$gill" fill="none" stroke="$_out" stroke-width="2" stroke-opacity=".7"/>
<path d="$pect" fill="$fin" stroke="$_out" stroke-width="2" opacity=".95"/>
<path d="$mouth" stroke="$_out" stroke-width="2.2" stroke-linecap="round"/>
$barbels
<circle cx="$ex" cy="$ey" r="$er" fill="#ffffff" stroke="$_out" stroke-width="2"/>
<circle cx="${ex + er * .15}" cy="$ey" r="${er * .58}" fill="#0b0f12"/>
<circle cx="${ex + er * .35}" cy="${ey - er * .3}" r="${er * .22}" fill="#ffffff"/>
</svg>''';
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Destination artwork: the same generated SVG scenes as the web (scene() in src/2-base.js),
/// so the app never depends on third-party photo hosting. Image entries are either
/// "art:kind:variant", an uploaded base64 raster (data:image/...;base64,...), or our own asset.
double Function() _rng(int seed) {
  var s = seed * 9301 + 49297;
  return () {
    s = (s * 9301 + 49297) % 233280;
    return s / 233280;
  };
}

const _skies = [
  {'top': '#7EC8E3', 'bot': '#E8F4F2', 'sun': '#FFF4D6', 'sunY': 70},
  {'top': '#F2A65A', 'bot': '#FCE1B5', 'sun': '#FFF1C9', 'sunY': 150},
  {'top': '#2B3F66', 'bot': '#E58F65', 'sun': '#FBD38D', 'sunY': 170},
];

String _palm(num x, num y, num h, String c, [bool flip = false]) {
  final s = flip ? -1 : 1, tx = x + s * h * 0.18, ty = y - h;
  final f = StringBuffer('<path d="M$x $y Q${x + s * h * 0.05} ${y - h * 0.5} $tx $ty" stroke="$c" stroke-width="${h * 0.06}" fill="none" stroke-linecap="round"/>');
  const fr = [[-1, 0.15], [-0.6, -0.35], [0, -0.45], [0.6, -0.3], [1, 0.2], [0.35, 0.4], [-0.35, 0.45]];
  for (final p in fr) {
    final ex = tx + p[0] * h * 0.55, ey = ty + p[1] * h * 0.45 + h * 0.12, top = ty < ey ? ty : ey;
    f.write('<path d="M$tx $ty Q${(tx + ex) / 2} ${top - h * 0.14} $ex $ey Q${(tx + ex) / 2} ${top - h * 0.05} $tx ${ty}z" fill="$c"/>');
  }
  return f.toString();
}

final _cache = <String, String>{};

String scene(String kind, int v) => _cache.putIfAbsent('$kind$v', () => _scene(kind, v));

String _scene(String kind, int v) {
  final sk = _skies[v % 3], R = _rng(kind.length * 31 + v * 7);
  const W = 800, H = 520;
  final sun = sk['sun'], sunY = sk['sunY'] as int;
  final s = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $W $H" preserveAspectRatio="xMidYMid slice"><defs>'
      '<linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${sk['top']}"/><stop offset="1" stop-color="${sk['bot']}"/></linearGradient>'
      '<linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1E8FA6"/><stop offset="1" stop-color="#0E4F6B"/></linearGradient>'
      '<linearGradient id="tq" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3FC7C4"/><stop offset="1" stop-color="#1B8EA0"/></linearGradient>'
      '<linearGradient id="sand" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#EBC890"/><stop offset="1" stop-color="#C99A5B"/></linearGradient>'
      '<radialGradient id="glow"><stop offset="0" stop-color="$sun" stop-opacity=".9"/><stop offset="1" stop-color="$sun" stop-opacity="0"/></radialGradient>'
      '</defs><rect width="$W" height="$H" fill="url(#sk)"/>');
  final sx = 120 + R() * 560, sy = sunY;
  s.write('<circle cx="$sx" cy="$sy" r="150" fill="url(#glow)"/><circle cx="$sx" cy="$sy" r="${38 + R() * 14}" fill="$sun"/>');
  final dusk = v % 3 == 2, ink = dusk ? '#23304A' : '#3A2E2A';
  if (kind == 'sea' || kind == 'sinai') {
    if (kind == 'sinai') {
      final mc = dusk ? ['#5E3B4B', '#7A4552'] : ['#B8644A', '#9A4E3D'];
      s.write('<path d="M0 300 L90 190 L160 240 L260 150 L360 250 L440 200 L560 120 L660 230 L800 170 L800 320 L0 320z" fill="${mc[0]}" opacity=".75"/><path d="M0 320 L120 230 L230 290 L340 210 L470 300 L600 220 L720 280 L800 240 L800 330 L0 330z" fill="${mc[1]}"/>');
    }
    s.write('<rect y="300" width="$W" height="${H - 300}" fill="url(#sea)"/>');
    for (var k = 0; k < 14; k++) {
      final y = 320 + R() * 170, x = R() * W;
      s.write('<path d="M$x $y h${30 + R() * 60}" stroke="#fff" stroke-opacity=".28" stroke-width="2" stroke-linecap="round"/>');
    }
    s.write('<path d="M${sx - 60} 300 L${sx + 60} 300 L${sx + 30} 470 L${sx - 30} 470z" fill="$sun" opacity=".12"/>');
    final bx = 160 + R() * 420;
    s.write('<g transform="translate($bx 330)"><path d="M0 0 h90 l-12 14 h-66z" fill="#F7F3EA"/><rect x="28" y="-16" width="34" height="16" rx="3" fill="#F7F3EA"/><rect x="34" y="-12" width="22" height="6" fill="#2C6E8F"/></g>');
    s.write('<path d="M0 440 Q120 400 250 430 T520 420 T800 440 V520 H0z" fill="#0B3F57" opacity=".7"/>');
    for (var k = 0; k < 7; k++) {
      final x = 40 + k * 120 + R() * 40, h = 30 + R() * 40, c = ['#E9B872', '#E0584A', '#F28F6B', '#20A6A6'][k % 4];
      s.write('<path d="M$x 520 q-14 -$h 0 -${h + 10} q14 10 0 ${h + 10}" fill="$c" opacity=".85"/><circle cx="${x + 18}" cy="${520 - h * 0.6}" r="${8 + R() * 8}" fill="$c" opacity=".7"/>');
    }
  } else if (kind == 'coast') {
    s.write('<rect y="250" width="$W" height="80" fill="#1B8EA0"/><rect y="300" width="$W" height="70" fill="url(#tq)"/><path d="M0 360 Q200 340 400 360 T800 350 V520 H0z" fill="#F8F1E3"/><path d="M0 352 Q200 332 400 352 T800 342" stroke="#fff" stroke-width="6" fill="none" opacity=".8"/>');
    final ux = 520 + R() * 120;
    s.write('<path d="M$ux 470 L${ux + 8} 330" stroke="#7A5C3A" stroke-width="5"/><path d="M${ux - 80} 350 Q${ux + 8} 260 ${ux + 96} 340 Q${ux + 8} 318 ${ux - 80} 350z" fill="#E0584A"/><path d="M${ux - 40} 340 Q${ux + 8} 300 ${ux + 50} 336" stroke="#fff" stroke-width="10" fill="none" opacity=".9"/><rect x="${ux - 120}" y="452" width="90" height="10" rx="5" fill="#16324F" opacity=".8"/><path d="M${ux - 120} 452 l-16 -22" stroke="#16324F" stroke-width="8" stroke-linecap="round" opacity=".8"/>');
    s.write('<path d="M60 300 h170 v-60 h-40 v-20 h-90 v20 h-40z" fill="#FFFFFF" opacity=".85"/><rect x="80" y="255" width="16" height="16" fill="#9CC7D6"/><rect x="120" y="255" width="16" height="16" fill="#9CC7D6"/><rect x="160" y="255" width="16" height="16" fill="#9CC7D6"/>');
  } else if (kind == 'temple') {
    s.write('<path d="M0 360 Q400 330 800 360 V520 H0z" fill="url(#sand)"/>');
    final col = dusk ? '#6B4A3A' : '#C28E57', shade = dusk ? '#4E3428' : '#A8743F';
    s.write('<rect x="80" y="160" width="640" height="34" fill="$shade"/><rect x="70" y="146" width="660" height="18" fill="$col"/>');
    for (var k = 0; k < 7; k++) {
      final x = 100 + k * 92;
      s.write('<path d="M${x - 8} 194 h68 l-6 18 h-56z" fill="$col"/><rect x="$x" y="212" width="52" height="170" fill="$col"/><rect x="${x + 34}" y="212" width="18" height="170" fill="$shade"/>');
      for (var j = 0; j < 5; j++) {
        s.write('<path d="M$x ${240 + j * 28} h52" stroke="$shade" stroke-width="1.5" opacity=".6"/>');
      }
    }
    s.write('<path d="M0 380 Q400 360 800 385 V520 H0z" fill="#D9AE72"/>');
    for (var k = 0; k < 6; k++) {
      s.write('<ellipse cx="${R() * W}" cy="${420 + R() * 80}" rx="${20 + R() * 40}" ry="6" fill="#C99A5B" opacity=".5"/>');
    }
    if (v % 3 != 2) {
      for (var k = 0; k < 2; k++) {
        final bx = 560 + k * 120 - R() * 60, by = 70 + R() * 50, c = ['#E0584A', '#20A6A6'][k];
        s.write('<g transform="translate($bx $by)"><ellipse cx="0" cy="0" rx="26" ry="31" fill="$c"/><path d="M-26 0 a26 31 0 0 0 52 0" fill="#fff" opacity=".15"/><rect x="-7" y="38" width="14" height="10" fill="#7A5C3A"/><path d="M-12 28 L-6 38 M12 28 L6 38" stroke="#7A5C3A"/></g>');
      }
    }
  } else if (kind == 'nile') {
    s.write('<path d="M0 250 Q200 230 400 250 T800 240 V300 H0z" fill="#D9AE72"/><path d="M0 262 q60 -30 120 0 q80 -40 160 0 q60 -24 140 0 q90 -36 180 0 q60 -26 200 0 V300 H0z" fill="#C99A5B"/>');
    s.write('<rect y="290" width="$W" height="140" fill="url(#sea)"/>');
    for (var k = 0; k < 10; k++) {
      final y = 305 + R() * 110, x = R() * W;
      s.write('<path d="M$x $y h${30 + R() * 50}" stroke="#fff" stroke-opacity=".3" stroke-width="2" stroke-linecap="round"/>');
    }
    final fx = 300 + R() * 200;
    s.write('<g transform="translate($fx 345)"><path d="M-60 0 Q0 22 60 0 z" fill="#5A3B23"/><path d="M-4 -2 L8 -150 L70 -8 z" fill="#FBF7EE"/><path d="M8 -150 L-4 -2" stroke="#5A3B23" stroke-width="3"/><path d="M8 -150 L-56 -40" stroke="#5A3B23" stroke-width="2"/></g>');
    s.write('<path d="M0 430 Q200 410 400 430 T800 420 V520 H0z" fill="${dusk ? '#2F4A3A' : '#3E7A4B'}"/>');
    s.write(_palm(70, 440, 150, ink) + _palm(160, 450, 110, ink, true) + _palm(690, 440, 160, ink, true) + _palm(760, 455, 100, ink));
  } else if (kind == 'oasis') {
    s.write('<path d="M0 300 Q200 280 400 300 T800 290 V330 H0z" fill="#D9AE72"/>');
    s.write('<path d="M460 300 l10 -40 h16 l6 -22 h20 l8 -28 h14 l6 28 h22 l4 26 h18 l10 36z" fill="${dusk ? '#6B4A3A' : '#B98A5A'}"/>');
    s.write('<rect y="318" width="$W" height="70" fill="#8FD3D3"/><rect y="318" width="$W" height="70" fill="url(#sk)" opacity=".35"/><path d="M0 330 h800" stroke="#fff" stroke-opacity=".6" stroke-width="3"/>');
    s.write('<path d="M0 380 Q200 360 400 384 T800 376 V520 H0z" fill="url(#sand)"/>');
    for (var k = 0; k < 9; k++) {
      final x = 30 + k * 90 + R() * 30;
      s.write(_palm(x, 400 + R() * 30, 90 + R() * 90, ink, k % 2 == 0));
    }
    s.write('<path d="M0 470 Q300 440 800 480 V520 H0z" fill="#C99A5B"/>');
  } else if (kind == 'desert') {
    s.write('<path d="M0 300 Q160 250 320 300 T640 290 T800 280 V520 H0z" fill="#E7C08A"/><path d="M0 360 Q200 300 420 360 T800 340 V520 H0z" fill="#D9AE72"/><path d="M0 430 Q240 380 500 440 T800 420 V520 H0z" fill="#C99A5B"/>');
    for (var k = 0; k < 4; k++) {
      final x = 90 + k * 180 + R() * 60, y = 370 + R() * 40, h = 60 + R() * 70, w = 50 + R() * 40;
      s.write('<path d="M${x - w * 0.2} $y q-4 -${h * 0.5} ${-w * 0.35} -${h * 0.6} q${w * 0.1} -${h * 0.45} ${w * 0.55} -${h * 0.4} q${w * 0.45} 0 ${w * 0.5} ${h * 0.35} q-${w * 0.25} ${h * 0.2} -${w * 0.22} ${h * 0.65}z" fill="#FBF7EE"/><ellipse cx="$x" cy="${y + 4}" rx="${w * 0.5}" ry="6" fill="#B9853A" opacity=".35"/>');
    }
    if (v % 3 == 2) {
      for (var k = 0; k < 40; k++) {
        s.write('<circle cx="${R() * W}" cy="${R() * 180}" r="${R() * 1.6}" fill="#fff"/>');
      }
    }
    s.write('<g transform="translate(${560 + R() * 120} 430)" fill="$ink"><path d="M0 0 q10 -26 24 -26 q8 -18 22 -12 q10 4 10 18 q16 2 18 20 v8 h-6 v-10 q-30 6 -54 0 v10 h-6z"/><path d="M60 -20 q14 -20 18 -36 l6 2 q-4 20 -16 38z"/></g>');
  } else if (kind == 'pyramids') {
    s.write('<path d="M0 360 Q400 330 800 360 V520 H0z" fill="url(#sand)"/>');
    final pc = dusk ? ['#8A5A3E', '#5E3B2A'] : ['#E2B677', '#B98A4E'];
    for (final p in [[420, 360, 250, 210], [210, 362, 170, 140], [630, 362, 110, 90]]) {
      final x = p[0], y = p[1], w = p[2], h = p[3];
      s.write('<path d="M${x - w / 2} $y L$x ${y - h} L${x + w / 2} ${y}z" fill="${pc[0]}"/><path d="M$x ${y - h} L${x + w / 2} $y L${x + w * 0.12} ${y}z" fill="${pc[1]}"/>');
    }
    s.write('<path d="M0 400 Q300 380 800 410 V520 H0z" fill="#D9AE72"/>');
    s.write(_palm(60, 470, 120, ink) + _palm(740, 470, 110, ink, true));
  }
  s.write('</svg>');
  return s.toString();
}

final _safeRaster = RegExp(r'^data:image/(png|jpeg|jpg|webp|gif);base64,([A-Za-z0-9+/=]+)$');

/// Shows a trip / company / destination image from any of the stored forms.
class ArtImage extends StatelessWidget {
  final String? src;
  final BoxFit fit;
  final double? height, width;
  const ArtImage(this.src, {super.key, this.fit = BoxFit.cover, this.height, this.width});

  @override
  Widget build(BuildContext context) {
    final x = src ?? '';
    final art = RegExp(r'^art:([a-z]+):([0-9]+)$').firstMatch(x);
    if (art != null) return SvgPicture.string(scene(art.group(1)!, int.parse(art.group(2)!)), fit: fit, height: height, width: width);
    final raster = _safeRaster.firstMatch(x);
    if (raster != null) {
      return Image.memory(base64Decode(raster.group(2)!), fit: fit, height: height, width: width, gaplessPlayback: true,
          errorBuilder: (_, __, ___) => SvgPicture.string(scene('sea', 0), fit: fit));
    }
    if (x.startsWith('assets/')) return Image.asset(x, fit: fit, height: height, width: width);
    return SvgPicture.string(scene('sea', 0), fit: fit, height: height, width: width);
  }
}

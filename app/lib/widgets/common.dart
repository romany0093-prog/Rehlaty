import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/art.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/models.dart';

/// Travel U wordmark. `dark` = reversed for dark backgrounds.
class BrandLogo extends StatelessWidget {
  final double height;
  final bool tagline, dark;
  const BrandLogo({super.key, this.height = 34, this.tagline = true, this.dark = false});
  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: SvgPicture.asset(dark ? 'assets/brand/travelu-logo-dark.svg' : (tagline ? 'assets/brand/travelu-logo-tagline.svg' : 'assets/brand/travelu-logo.svg'),
            height: height, semanticsLabel: 'Travel U'),
      );
}

class Stars extends StatelessWidget {
  final num value;
  final int? count;
  final double size;
  const Stars(this.value, {super.key, this.count, this.size = 14});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.star_rounded, size: size + 3, color: C.sand),
        const SizedBox(width: 2),
        Text(value > 0 ? r1(value) : tr('جديد', 'New'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: size, color: C.navy)),
        if (count != null) Text(' ($count)', style: TextStyle(fontSize: size - 1.5, color: C.faint)),
      ]);
}

/// Travel U's own 1–5 rating of a company (set by the admin).
class PlatformStars extends StatelessWidget {
  final int n;
  const PlatformStars(this.n, {super.key});
  @override
  Widget build(BuildContext context) => n <= 0
      ? const SizedBox.shrink()
      : Tooltip(
          message: tr('تقييم فريق Travel U للشركة', 'Travel U team rating'),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var k = 1; k <= 5; k++) Icon(k <= n ? Icons.verified_rounded : Icons.circle_outlined, size: 13, color: k <= n ? C.teal700 : C.line),
          ]),
        );
}

enum Tone { ok, warn, bad, info, mute, teal }

class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  const Pill(this.text, {super.key, this.tone = Tone.info});
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.ok => (C.ok50, C.ok),
      Tone.warn => (C.warn50, C.warn),
      Tone.bad => (C.bad50, C.bad),
      Tone.info => (C.teal50, C.teal700),
      Tone.teal => (C.teal50, C.navy700),
      Tone.mute => (const Color(0xFFEEF1F4), C.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Status vocab from src/4-store.js (BSTAT / PSTAT) and src/6e-requests.js (RSTAT / OSTAT).
Pill bookingPill(String k) => switch (k) {
      'pending_payment' => Pill(tr('في انتظار الدفع', 'Pending payment'), tone: Tone.warn),
      'confirmed' => Pill(tr('مؤكد', 'Confirmed'), tone: Tone.ok),
      'cancelled' => Pill(tr('ملغي', 'Cancelled'), tone: Tone.mute),
      'completed' => Pill(tr('مكتمل', 'Completed'), tone: Tone.info),
      'refund_pending' => Pill(tr('استرداد قيد المراجعة', 'Refund pending'), tone: Tone.warn),
      'refunded' => Pill(tr('تم الاسترداد', 'Refunded'), tone: Tone.teal),
      _ => Pill(k, tone: Tone.mute),
    };
Pill paymentPill(String k) => switch (k) {
      'pending' => Pill(tr('معلق', 'Pending'), tone: Tone.warn),
      'paid' => Pill(tr('مدفوع', 'Paid'), tone: Tone.ok),
      'failed' => Pill(tr('فشل', 'Failed'), tone: Tone.bad),
      'partially_refunded' => Pill(tr('مسترد جزئيًا', 'Partially refunded'), tone: Tone.teal),
      'refunded' || 'refund' => Pill(tr('مسترد', 'Refunded'), tone: Tone.teal),
      _ => Pill(k, tone: Tone.mute),
    };
Pill requestPill(String k) => switch (k) {
      'open' => Pill(tr('بتستقبل عروض', 'Receiving offers'), tone: Tone.info),
      'accepted' => Pill(tr('في انتظار الدفع', 'Awaiting payment'), tone: Tone.warn),
      'booked' => Pill(tr('تم الحجز', 'Booked'), tone: Tone.ok),
      'cancelled' => Pill(tr('ملغي', 'Cancelled'), tone: Tone.mute),
      'expired' => Pill(tr('انتهت بدون عروض', 'Expired'), tone: Tone.mute),
      _ => Pill(k, tone: Tone.mute),
    };
Pill offerPill(String k) => switch (k) {
      'sent' => Pill(tr('عرض قائم', 'Active offer'), tone: Tone.teal),
      'withdrawn' => Pill(tr('مسحوب', 'Withdrawn'), tone: Tone.mute),
      'declined' => Pill(tr('اتعمله اعتذار', 'Declined'), tone: Tone.bad),
      'accepted' => Pill(tr('مقبول', 'Accepted'), tone: Tone.ok),
      'lost' => Pill(tr('اتختار عرض تاني', 'Not chosen'), tone: Tone.mute),
      _ => Pill(k, tone: Tone.mute),
    };

const seasons = {
  'christmas': ({'ar': 'الكريسماس ورأس السنة', 'en': 'Christmas & New Year'}, Color(0xFFA8443F), Icons.auto_awesome),
  'midyear': ({'ar': 'إجازة نصف العام', 'en': 'Mid‑year break'}, Color(0xFF3D6C93), Icons.event),
  'summer': ({'ar': 'الصيف', 'en': 'Summer'}, Color(0xFF8F6420), Icons.wb_sunny_outlined),
  'eid': ({'ar': 'العيد', 'en': 'Eid'}, Color(0xFF2C7560), Icons.star_outline),
};

class SeasonChip extends StatelessWidget {
  final Campaign c;
  const SeasonChip(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = seasons[c.season] ?? seasons['christmas']!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: s.$2, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.$3, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Text(L(s.$1), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class CoLogo extends StatelessWidget {
  final Company? c;
  final double size;
  const CoLogo(this.c, {super.key, this.size = 28});
  @override
  Widget build(BuildContext context) {
    final co = c;
    if (co != null && co.logo != null && co.logo!.isNotEmpty) {
      return ClipRRect(borderRadius: BorderRadius.circular(size * .28), child: ArtImage(co.logo, width: size, height: size));
    }
    return Container(
      width: size, height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: hexColor(co?.color), borderRadius: BorderRadius.circular(size * .28)),
      child: Text(initials(L(co?.name)), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * .38)),
    );
  }
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 36});
  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: size / 2,
        backgroundColor: C.teal50,
        child: Text(initials(name), style: TextStyle(color: C.teal700, fontWeight: FontWeight.w700, fontSize: size * .36)),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.text = '', this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 32, backgroundColor: C.teal50, child: Icon(icon, size: 30, color: C.teal700)),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (text.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.muted))),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: action),
        ]),
      );
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? sub, actionLabel;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.sub, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 8, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19)),
              if (sub != null) Text(sub!, style: const TextStyle(color: C.muted, fontSize: 13)),
            ]),
          ),
          if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ]),
      );
}

class Callout extends StatelessWidget {
  final IconData icon;
  final Widget child;
  final Tone tone;
  const Callout({super.key, required this.icon, required this.child, this.tone = Tone.info});
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) { Tone.ok => (C.ok50, C.ok), Tone.warn => (C.warn50, C.warn), Tone.bad => (C.bad50, C.bad), _ => (C.teal50, C.teal700) };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: fg, size: 20),
        const SizedBox(width: 10),
        Expanded(child: DefaultTextStyle.merge(style: const TextStyle(color: Color(0xFF243447), fontSize: 13.5, height: 1.45), child: child)),
      ]),
    );
  }
}

class Kv extends StatelessWidget {
  final String k, v;
  final bool bold;
  final Color? color;
  const Kv(this.k, this.v, {super.key, this.bold = false, this.color});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: TextStyle(color: color ?? (bold ? C.navy : C.muted), fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(v, style: TextStyle(color: color ?? C.navy, fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 16 : 14)),
        ]),
      );
}

void toast(BuildContext context, String msg, {bool bad = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: bad ? C.bad : C.navy, behavior: SnackBarBehavior.floating));
}

/// Returns false if cancelled; with [input], returns the typed text (possibly empty) on OK.
Future<Object> confirmDialog(BuildContext context, {required String title, required String text, required String ok, bool danger = false, String? input}) async {
  final ctl = TextEditingController();
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(text),
        if (input != null) Padding(padding: const EdgeInsets.only(top: 12), child: TextField(controller: ctl, decoration: InputDecoration(labelText: input))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('رجوع', 'Back'))),
        FilledButton(style: danger ? FilledButton.styleFrom(backgroundColor: C.bad) : null, onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  if (r != true) return false;
  return input != null ? ctl.text.trim() : true;
}

/// A button that shows a spinner while its async action runs and reports errors as a toast.
class BusyButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Future<void> Function() onPressed;
  final bool outlined, expand;
  final Color? color;
  const BusyButton({super.key, required this.label, required this.onPressed, this.icon, this.outlined = false, this.expand = false, this.color});
  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool busy = false;
  Future<void> _run() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.onPressed();
    } catch (e) {
      if (mounted) toast(context, e.toString(), bad: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [if (widget.icon != null) ...[Icon(widget.icon, size: 18), const SizedBox(width: 6)], Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis))]);
    final b = widget.outlined
        ? OutlinedButton(onPressed: busy ? null : _run, child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)) : child)
        : FilledButton(style: widget.color != null ? FilledButton.styleFrom(backgroundColor: widget.color) : null, onPressed: busy ? null : _run, child: child);
    return widget.expand ? SizedBox(width: double.infinity, child: b) : b;
  }
}

// ---------- maps (Leaflet + OpenStreetMap on the web; flutter_map + OSM here) ----------
bool hasLL(Map? p) => p != null && double.tryParse('${p['lat']}') != null && double.tryParse('${p['lng']}') != null;
LatLng ll(Map p) => LatLng(double.parse('${p['lat']}'), double.parse('${p['lng']}'));
String _llStr(Map p) => '${double.parse('${p['lat']}').toStringAsFixed(6)},${double.parse('${p['lng']}').toStringAsFixed(6)}';
Uri gmapsPlace(Map p) => Uri.parse('https://www.google.com/maps/search/?api=1&query=${_llStr(p)}');
Uri gmapsDirections(Map p) => Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${_llStr(p)}');
Future<void> openUrl(Uri u) => launchUrl(u, mode: LaunchMode.externalApplication);

/// Meeting point / airport first, then every itinerary stop that has a location (routePoints() on the web).
List<Map<String, dynamic>> routePoints(Trip t) {
  final pts = <Map<String, dynamic>>[];
  final m = t.meet;
  final start = m == null ? null : (m['mode'] == 'flight' ? m['airport'] : m['point']) as Map?;
  if (hasLL(start)) pts.add({...start!.cast<String, dynamic>(), 'tag': m!['mode'] == 'flight' ? tr('المطار', 'Airport') : tr('التجمع', 'Meeting')});
  for (final d in t.itinerary) {
    final p = d['place'] as Map?;
    if (hasLL(p)) pts.add({...p!.cast<String, dynamic>(), 'tag': '${tr('اليوم', 'Day')} ${d['day']}'});
  }
  return pts;
}

class MapBlock extends StatelessWidget {
  final List<Map<String, dynamic>> points;
  final double height;
  final bool route;
  const MapBlock(this.points, {super.key, this.height = 220, this.route = true});
  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final lls = points.map(ll).toList();
    final fit = lls.length > 1 ? CameraFit.coordinates(coordinates: lls, padding: const EdgeInsets.all(36)) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: height,
          child: FlutterMap(
            options: MapOptions(initialCenter: lls.first, initialZoom: 13, initialCameraFit: fit, interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'eg.travelu.app'),
              if (route && lls.length > 1) PolylineLayer(polylines: [Polyline(points: lls, color: C.teal700, strokeWidth: 3)]),
              MarkerLayer(markers: [
                for (var k = 0; k < lls.length; k++)
                  Marker(
                    point: lls[k], width: 30, height: 30,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: k == 0 ? C.sand : C.navy, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: Text('${k + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ),
              ]),
              const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
            ],
          ),
        ),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 4, children: [
        for (var k = 0; k < points.length; k++)
          TextButton.icon(
            onPressed: () => openUrl(gmapsPlace(points[k])),
            icon: const Icon(Icons.place_outlined, size: 16),
            label: Text('${k + 1}. ${points[k]['tag'] ?? ''} ${points[k]['name'] ?? ''}'.trim(), style: const TextStyle(fontSize: 12.5)),
          ),
      ]),
    ]);
  }
}

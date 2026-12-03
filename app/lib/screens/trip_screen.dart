import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/art.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/trip_card.dart';
import 'home_screen.dart';

/// "1 سنة" / "2–5 yrs" (bandLabel() in src/4-store.js)
String bandLabel(int from, int to) => from == to ? tr('$from سنة', '$from yrs') : tr('من $from لـ $to سنين', '$from–$to yrs');
String bandLabelStr(String? b) {
  final p = (b ?? '').split('-');
  return p.length == 2 ? bandLabel(int.tryParse(p[0]) ?? 0, int.tryParse(p[1]) ?? 0) : '';
}

/// Port of viewTrip() in src/6-public.js.
class TripScreen extends StatefulWidget {
  final String id;
  const TripScreen({super.key, required this.id});
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final t = st.trip(widget.id);
    final visible = t != null && ((t.status == 'active' && st.company(t.companyId)?.status == 'approved') || st.isMyPrivate(t));
    if (!visible) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.explore_off_outlined, title: tr('الرحلة غير متاحة', 'Trip not available'), text: tr('ممكن تكون الرحلة اتوقفت أو لسه بتتراجع.', 'It may be paused or still under review.')));
    }
    final c = st.company(t.companyId), d = st.destination(t.destId), s = st.tripStats(t), revs = st.tripReviews(t.id), camp = st.tripCampaign(t);
    final imgs = [...t.images];
    while (imgs.length < 3) {
      imgs.add('art:${d?.art ?? 'sea'}:${imgs.length}');
    }
    final h = Theme.of(context).textTheme;
    final route = routePoints(t);

    Widget sec(String title, Widget body) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: h.titleLarge?.copyWith(fontSize: 18)), const SizedBox(height: 10), body]),
        );

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 280,
          pinned: true,
          backgroundColor: C.navy,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: tr('أضف للمقارنة', 'Add to compare'),
              icon: Icon(st.compare.contains(t.id) ? Icons.check_circle : Icons.compare_arrows),
              onPressed: () {
                if (!st.toggleCompare(t.id)) toast(context, tr('تقدر تقارن ٤ رحلات بحد أقصى.', 'You can compare up to 4 trips.'), bad: true);
              },
            ),
            IconButton(tooltip: tr('حفظ', 'Save'), icon: Icon(st.isFav(t.id) ? Icons.favorite : Icons.favorite_border), onPressed: () => toggleFavorite(context, t.id)),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(fit: StackFit.expand, children: [
              PageView(onPageChanged: (k) => setState(() => page = k), children: [for (final im in imgs) ArtImage(im)]),
              Positioned(
                bottom: 12, left: 0, right: 0,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var k = 0; k < imgs.length; k++)
                    AnimatedContainer(duration: const Duration(milliseconds: 200), margin: const EdgeInsets.symmetric(horizontal: 3), width: k == page ? 18 : 7, height: 7, decoration: BoxDecoration(color: Colors.white.withValues(alpha: k == page ? 1 : .6), borderRadius: BorderRadius.circular(4))),
                ]),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (st.isMyPrivate(t))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Callout(icon: Icons.explore_outlined, tone: Tone.ok, child: Text(tr('الرحلة دي اتعملت مخصوص ليك بناءً على طلبك، ومحدش غيرك يقدر يشوفها أو يحجزها.', 'This trip was made just for you from your request — nobody else can see or book it.'))),
                ),
              Text(L(t.title), style: h.headlineSmall?.copyWith(fontSize: 23, height: 1.35)),
              const SizedBox(height: 8),
              Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.place_outlined, size: 16, color: C.teal700), Text(' ${L(d?.name)}، ${L(d?.region)}', style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w600))]),
                Stars(s.rating, count: s.reviews),
                InkWell(onTap: () => context.push('/company/${t.companyId}'), child: Row(mainAxisSize: MainAxisSize.min, children: [CoLogo(c, size: 22), const SizedBox(width: 6), Text(L(c?.name), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy))])),
              ]),
              if (camp != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Callout(icon: Icons.local_offer_outlined, tone: Tone.ok, child: Text('${L(camp.title)} — ${tr('خصم ${camp.percent}٪ على كل المواعيد، للحجز حتى ${fmtD(camp.until)}', '${camp.percent}% off every departure when you book by ${fmtD(camp.until)}')}')),
                ),
              const SizedBox(height: 14),
              _facts(st, t, s, camp),
            ]),
          ),
        ),
        SliverToBoxAdapter(child: sec(tr('عن الرحلة', 'About this trip'), Text(L(t.desc), style: const TextStyle(height: 1.6)))),
        SliverToBoxAdapter(child: _meet(context, t, s.next, sec)),
        SliverToBoxAdapter(
          child: sec(tr('البرنامج يوم بيوم', 'Day by day'), Column(children: [
            for (final x in t.itinerary)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 16, backgroundColor: C.teal50, child: Text('${x['day']}', style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w800))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(L(x['title']), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
                      if (L(x['text']).isNotEmpty) Text(L(x['text']), style: const TextStyle(color: C.muted, fontSize: 13.5, height: 1.5)),
                      if (hasLL(x['place'] as Map?))
                        TextButton.icon(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => openUrl(gmapsPlace(x['place'] as Map)), icon: const Icon(Icons.place_outlined, size: 16), label: Text('${(x['place'] as Map)['name'] ?? ''}')),
                    ]),
                  ),
                ]),
              ),
          ])),
        ),
        if (route.length > 1) SliverToBoxAdapter(child: sec(tr('خط سير الرحلة على الخريطة', 'The route on the map'), MapBlock(route, height: 260))),
        SliverToBoxAdapter(
          child: sec(tr('الإقامة والانتقالات', 'Stay & transport'), Column(children: [
            _iconLine(Icons.hotel_outlined, L(t.accommodation)),
            _iconLine(Icons.directions_bus_outlined, L(t.transport)),
          ])),
        ),
        SliverToBoxAdapter(child: sec(tr('السعر يشمل', 'Included'), Column(children: [for (final x in t.included) _tick(L(x), true)]))),
        if (t.excluded.isNotEmpty) SliverToBoxAdapter(child: sec(tr('السعر لا يشمل', 'Not included'), Column(children: [for (final x in t.excluded) _tick(L(x), false)]))),
        if (t.childBands.isNotEmpty)
          SliverToBoxAdapter(
            child: sec(tr('أسعار الأطفال', 'Child prices'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (final b in t.childBands) _box(bandLabel(b.from, b.to), b.price > 0 ? money(st.offerPrice(b.price, camp)) : tr('مجانًا', 'Free')),
                _box(tr('١٢ سنة فأكثر', '12 and over'), tr('سعر الفرد', 'Adult price')),
              ]),
              const SizedBox(height: 8),
              Text(tr('السعر بيتحسب تلقائيًا من سن كل مسافر وقت الحجز، وسعر الطفل عمره ما يزيد عن سعر الفرد.', 'Prices are worked out from each traveller’s age when you book; a child never pays more than an adult.'), style: const TextStyle(color: C.muted, fontSize: 12.5)),
            ])),
          ),
        SliverToBoxAdapter(child: sec(tr('سياسة الحجز والإلغاء', 'Booking & cancellation policy'), Text(L(t.policy), style: const TextStyle(height: 1.6)))),
        SliverToBoxAdapter(
          child: sec(tr('كل المواعيد', 'All departures'), s.deps.isEmpty
              ? Text(tr('لا توجد مواعيد قادمة حاليًا.', 'No upcoming departures right now.'), style: const TextStyle(color: C.muted))
              : Column(children: [for (final dp in s.deps) _depRow(context, st, t, dp, camp)])),
        ),
        SliverToBoxAdapter(child: _reviews(context, st, revs, s, sec)),
        SliverToBoxAdapter(
          child: sec(tr('الشركة المنظمة', 'Organised by'), c == null ? const SizedBox() : SizedBox(height: 150, child: CompanyCard(c))),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 110)),
      ]),
      bottomNavigationBar: s.avail.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(tr('يبدأ من / للفرد', 'From / person'), style: const TextStyle(fontSize: 11.5, color: C.faint)),
                      Row(children: [
                        Text(money(st.offerPrice(s.minPrice, camp)), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 18)),
                        if (camp != null) Text('  ${money(s.minPrice)}', style: const TextStyle(color: C.faint, decoration: TextDecoration.lineThrough, fontSize: 12.5)),
                      ]),
                    ]),
                  ),
                  FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.teal700), onPressed: () => _book(context, t), icon: const Icon(Icons.event_available), label: Text(tr('اختار الموعد واحجز', 'Pick a date & book'))),
                ]),
              ),
            ),
    );
  }

  Widget _facts(AppState st, Trip t, TripStats s, Campaign? camp) {
    Widget f(String k, String v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 11.5, color: C.faint)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 13.5)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          f(tr('المدة', 'Duration'), nightsLabel(t.days)),
          f(tr('أقرب موعد', 'Next departure'), s.next != null ? fmtDS(s.next!.start) : '—'),
          f(tr('يبدأ من', 'From'), money(st.offerPrice(s.minPrice, camp))),
          f(tr('المقاعد', 'Seats left'), '${s.next != null ? s.remaining : 0}'),
        ]),
      ),
    );
  }

  Widget _meet(BuildContext context, Trip t, Departure? next, Widget Function(String, Widget) sec) {
    final m = t.meet;
    if (m == null) return const SizedBox.shrink();
    final mode = (m['mode'] ?? 'bus').toString();
    if (mode == 'flight') {
      final a = (m['airport'] as Map?) ?? {};
      return sec(tr('السفر والتجمع', 'Travel & meeting'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _iconLine(Icons.flight_takeoff, '${tr('السفر بالطيران', 'By air')} – ${a['name'] ?? ''}${(a['terminal'] ?? '').toString().isNotEmpty ? ' · ${tr('صالة', 'Terminal')} ${a['terminal']}' : ''}'),
        if (next?.flightAt != null)
          _iconLine(Icons.schedule, tr('أقرب موعد: الطيارة الساعة ${fmtTime(next!.flightAt)}${next.flightNo.isNotEmpty ? ' (${next.flightNo})' : ''}، والوصول للمطار قبل الساعة ${fmtTime(next.meetAt)}.',
              'Next date: take‑off ${fmtTime(next!.flightAt)}${next.flightNo.isNotEmpty ? ' (${next.flightNo})' : ''}; be at the airport by ${fmtTime(next.meetAt)}.')),
        Text(tr('لازم توصل المطار قبل ميعاد الطيارة بـ٣ ساعات على الأقل.', 'Be at the airport at least 3 hours before take‑off.'), style: const TextStyle(color: C.warn, fontWeight: FontWeight.w600)),
        if (hasLL(a)) Padding(padding: const EdgeInsets.only(top: 10), child: MapBlock([{...a.cast<String, dynamic>(), 'tag': tr('المطار', 'Airport')}], route: false)),
      ]));
    }
    final p = (m['point'] as Map?) ?? {};
    if (mode == 'self' && (p['name'] ?? '').toString().isEmpty) return const SizedBox.shrink();
    return sec(mode == 'self' ? tr('مكان الاستقبال', 'Where we meet you') : tr('نقطة التجمع', 'Meeting point'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _iconLine(mode == 'self' ? Icons.place_outlined : Icons.directions_bus_outlined, '${p['name'] ?? ''}${(p['address'] ?? '').toString().isNotEmpty ? '\n${p['address']}' : ''}'),
      if (next?.meetAt != null) _iconLine(Icons.schedule, tr('أقرب موعد: التجمع الساعة ${fmtTime(next!.meetAt)} يوم ${fmtDS(next.start)}.', 'Next date: meet at ${fmtTime(next!.meetAt)} on ${fmtDS(next.start)}.')),
      if (hasLL(p)) MapBlock([{...p.cast<String, dynamic>(), 'tag': tr('التجمع', 'Meeting')}], route: false),
    ]));
  }

  Widget _iconLine(IconData i, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, size: 19, color: C.teal700), const SizedBox(width: 10), Expanded(child: Text(text, style: const TextStyle(height: 1.5)))]),
      );
  Widget _tick(String text, bool ok) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(ok ? Icons.check_circle_outline : Icons.highlight_off, size: 18, color: ok ? C.ok : C.bad), const SizedBox(width: 8), Expanded(child: Text(text))]),
      );
  Widget _box(String k, String v) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: const TextStyle(fontSize: 12, color: C.faint)), Text(v, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy))]),
      );

  Widget _depRow(BuildContext context, AppState st, Trip t, Departure dp, Campaign? camp) {
    final si = st.seatInfo(dp);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${fmtDW(dp.start)} → ${fmtDS(dp.end)}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 14.5)),
        subtitle: Text([
          if (dp.flightAt != null) '${tr('الطيارة', 'Flight')} ${fmtTime(dp.flightAt)}' else if (dp.meetAt != null) '${tr('التجمع', 'Meeting')} ${fmtTime(dp.meetAt)}',
          si.remaining > 0 ? tr('${si.remaining} متاح', '${si.remaining} left') : tr('مكتمل', 'Sold out'),
        ].join(' · '), style: TextStyle(color: si.remaining == 0 || si.remaining <= 5 ? C.bad : C.muted, fontSize: 12.5)),
        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(st.offerPrice(dp.price, camp)), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
          if (camp != null) Text(money(dp.price), style: const TextStyle(fontSize: 11.5, color: C.faint, decoration: TextDecoration.lineThrough)),
        ]),
        onTap: si.remaining > 0 ? () => _book(context, t, depId: dp.id) : null,
      ),
    );
  }

  Widget _reviews(BuildContext context, AppState st, List<Review> revs, TripStats s, Widget Function(String, Widget) sec) {
    if (revs.isEmpty) return sec(tr('تقييمات المسافرين', 'Traveller reviews'), Text(tr('لسه مفيش تقييمات. التقييم بيكون متاح للمسافرين بعد انتهاء الرحلة.', 'No reviews yet. Travellers can review after the trip ends.'), style: const TextStyle(color: C.muted)));
    final labels = {'organization': tr('التنظيم', 'Organization'), 'service': tr('الخدمة', 'Service'), 'punctuality': tr('الالتزام بالمواعيد', 'Punctuality'), 'company': tr('الشركة', 'Company')};
    num avgOf(String k) => revs.map((r) => r.rating(k)).reduce((a, b) => a + b) / revs.length;
    return sec(tr('تقييمات المسافرين', 'Traveller reviews'), Column(children: [
      Row(children: [
        Text(r1(s.rating), style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(width: 10),
        Expanded(child: Text(tr('${revs.length} تقييم من حجوزات مكتملة', '${revs.length} reviews from completed bookings'), style: const TextStyle(color: C.muted))),
      ]),
      const SizedBox(height: 8),
      for (final e in labels.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(width: 120, child: Text(e.value, style: const TextStyle(fontSize: 13))),
            Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: avgOf(e.key) / 5, minHeight: 7, color: C.sand, backgroundColor: C.line))),
            const SizedBox(width: 8),
            Text(r1(avgOf(e.key)), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ]),
        ),
      const SizedBox(height: 8),
      for (final r in revs.take(6)) Padding(padding: const EdgeInsets.only(bottom: 10), child: ReviewTile(r)),
    ]));
  }

  /// The booking widget as a bottom sheet: pick a departure and the number of travellers.
  Future<void> _book(BuildContext context, Trip t, {String? depId}) async {
    final st = context.read<AppState>();
    final s = st.tripStats(t), camp = st.tripCampaign(t);
    var dep = depId ?? (s.avail.isNotEmpty ? s.avail.first.id : null);
    var n = 2;
    final r = await showModalBottomSheet<(String, int)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        final dp = dep == null ? null : st.departure(dep!);
        final si = dp == null ? null : st.seatInfo(dp);
        if (si != null && n > si.remaining) n = max(1, si.remaining);
        final q = dp == null ? null : st.priceQuote(dp, n, '', t);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('اختر موعد السفر', 'Choose a departure'), style: Theme.of(c).textTheme.titleMedium),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .4),
                child: ListView(shrinkWrap: true, children: [
                  for (final x in s.deps)
                    Builder(builder: (_) {
                      final xi = st.seatInfo(x);
                      return RadioListTile<String>(
                        value: x.id,
                        groupValue: dep,
                        onChanged: xi.remaining > 0 ? (v) => setS(() => dep = v) : null,
                        title: Text(fmtDW(x.start), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${tr('العودة', 'Back')} ${fmtDS(x.end)} · ${xi.remaining > 0 ? tr('${xi.remaining} مقعد', '${xi.remaining} seats') : tr('مكتمل', 'Sold out')}'),
                        secondary: Text(money(st.offerPrice(x.price, camp)), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
                      );
                    }),
                ]),
              ),
              if (dp != null && q != null) ...[
                const Divider(height: 20),
                Row(children: [
                  Expanded(child: Text(tr('عدد المسافرين', 'Travellers'), style: const TextStyle(fontWeight: FontWeight.w700))),
                  IconButton.outlined(onPressed: n <= 1 ? null : () => setS(() => n--), icon: const Icon(Icons.remove)),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('$n', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  IconButton.outlined(onPressed: n >= min(10, si!.remaining) ? null : () => setS(() => n++), icon: const Icon(Icons.add)),
                ]),
                const SizedBox(height: 8),
                Kv('${money(dp.price)} × $n', money(q.subtotal)),
                if (q.discount > 0) Kv(L(q.campaign?.title), '− ${money(q.discount)}', color: C.ok),
                if (t.childBands.isNotEmpty) Text(tr('أسعار الأطفال بتتحسب من السن في الخطوة الجاية.', 'Child prices are applied by age in the next step.'), style: const TextStyle(fontSize: 12, color: C.muted)),
                Kv(tr('الإجمالي', 'Total'), money(q.total), bold: true),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.teal700), onPressed: () => Navigator.pop(c, (dep!, n)), child: Text(tr('احجز الآن', 'Book now')))),
                const SizedBox(height: 6),
                Center(child: Text(tr('المقاعد بتتحجز لك ${st.holdMinutes} دقيقة لحد ما تدفع', 'Seats are held for ${st.holdMinutes} minutes while you pay'), style: const TextStyle(fontSize: 12, color: C.faint))),
              ],
            ]),
          ),
        );
      }),
    );
    if (r == null || !context.mounted) return;
    final target = '/book/${t.id}?dep=${r.$1}&n=${r.$2}';
    if (!st.loggedIn) {
      toast(context, tr('سجّل الدخول أو أنشئ حساب علشان تكمل الحجز.', 'Log in or sign up to continue booking.'));
    }
    context.push(target); // the router sends guests to log in first, then back here
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/art.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart' show linesSummary, gateways;
import 'trip_screen.dart' show bandLabelStr;

void resumeCheckout(BuildContext context, Booking b) => context.push('/book/${b.tripId}?dep=${b.departureId}&n=${b.count}&booking=${b.id}');

/// The ticket QR opens the web site's official verify page (#/verify/<ref>.<token>),
/// which checks the booking on the server (verify_ticket).
String ticketUrl(Booking b) => '${AppConfig.webUrl}#/verify/${b.ticketCode}';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final groups = {
      tr('الحالية', 'Current'): st.bookings.where((b) => ['confirmed', 'pending_payment', 'refund_pending'].contains(b.status)).toList(),
      tr('السابقة', 'Past'): st.bookings.where((b) => b.status == 'completed').toList(),
      tr('الملغاة', 'Cancelled'): st.bookings.where((b) => ['cancelled', 'refunded'].contains(b.status)).toList(),
    };
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('حجوزاتي', 'My bookings')),
          bottom: TabBar(labelColor: C.navy, indicatorColor: C.teal700, tabs: [for (final e in groups.entries) Tab(text: '${e.key} (${e.value.length})')]),
        ),
        body: TabBarView(children: [
          for (final (k, e) in groups.entries.indexed)
            RefreshIndicator(
              onRefresh: st.reload,
              child: e.value.isEmpty
                  ? ListView(children: [
                      EmptyState(
                        icon: Icons.confirmation_number_outlined,
                        title: tr('لا توجد حجوزات هنا', 'Nothing here'),
                        text: k == 0 ? tr('حجوزاتك المؤكدة والقادمة هتظهر هنا.', 'Your confirmed and upcoming bookings appear here.') : tr('هتظهر هنا بعد ما يكون عندك حجوزات.', 'They’ll appear here once you have some.'),
                        action: k == 0 ? FilledButton(onPressed: () => context.go('/trips'), child: Text(tr('احجز رحلة', 'Book a trip'))) : null,
                      ),
                    ])
                  : ListView.separated(padding: const EdgeInsets.all(16), itemCount: e.value.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) => BookingRow(e.value[i])),
            ),
        ]),
      ),
    );
  }
}

class BookingRow extends StatelessWidget {
  final Booking b;
  const BookingRow(this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final t = st.trip(b.tripId), d = st.departure(b.departureId), c = st.company(b.companyId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/me/booking/${b.ref}'),
        child: Row(children: [
          SizedBox(width: 96, height: 104, child: ArtImage(t?.images.first)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [bookingPill(b.status), const Spacer(), Text(b.ref, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11.5, color: C.faint))]),
                const SizedBox(height: 4),
                Text(L(t?.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
                Text('${fmtD(d?.start)} · ${b.count} · ${L(c?.name)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.muted)),
                const SizedBox(height: 4),
                Row(children: [
                  Text(money(b.total), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
                  const Spacer(),
                  if (b.holdLive) Text(tr('أكمل الدفع', 'Complete payment'), style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// "Your trip is tomorrow / today" card (reminderCard() in src/7b-ticket.js).
class ReminderCard extends StatelessWidget {
  final Booking b;
  const ReminderCard(this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final t = st.trip(b.tripId), d = st.departure(b.departureId);
    if (t == null || d == null) return const SizedBox.shrink();
    final m = t.meet ?? {}, flight = m['mode'] == 'flight';
    final place = ((flight ? m['airport'] : m['point']) as Map?) ?? {};
    final isToday = d.start == iso(today);
    final what = flight && d.flightAt != null
        ? tr('الطيارة ${d.flightNo} الساعة ${fmtTime(d.flightAt)} – اوصل ${place['name'] ?? 'المطار'} قبل الساعة ${fmtTime(d.meetAt)}', 'Flight ${d.flightNo} at ${fmtTime(d.flightAt)} — be at ${place['name'] ?? 'the airport'} by ${fmtTime(d.meetAt)}')
        : d.meetAt != null
            ? tr('التجمع الساعة ${fmtTime(d.meetAt)}${place['name'] != null ? ' في ${place['name']}' : ''}', 'Meet at ${fmtTime(d.meetAt)}${place['name'] != null ? ' – ${place['name']}' : ''}')
            : tr('شوف تفاصيل التجمع في الحجز.', 'See the meeting details in your booking.');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: isToday ? C.sand50 : C.teal50, borderRadius: BorderRadius.circular(16), border: Border.all(color: isToday ? C.sand : C.teal)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.alarm, color: isToday ? C.sand700 : C.teal700),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(isToday ? tr('النهارده رحلتك!', 'Your trip is today!') : tr('رحلتك بكرة!', 'Your trip is tomorrow!'), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
              Text(L(t.title), style: const TextStyle(fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Text(what, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          if (hasLL(place)) FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.sand, foregroundColor: C.navy900), onPressed: () => openUrl(gmapsDirections(place)), icon: const Icon(Icons.directions, size: 18), label: Text(tr('الاتجاهات', 'Directions'))),
          OutlinedButton.icon(onPressed: () => context.push('/me/booking/${b.ref}'), icon: const Icon(Icons.confirmation_number_outlined, size: 18), label: Text(tr('التذكرة', 'Ticket'))),
        ]),
      ]),
    );
  }
}

/// Port of viewMyBooking() in src/7-customer.js.
class BookingScreen extends StatelessWidget {
  final String ref;
  final bool isNew;
  const BookingScreen({super.key, required this.ref, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final b = st.bookingByRef(ref);
    if (b == null) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.confirmation_number_outlined, title: tr('الحجز غير موجود', 'Booking not found'), text: tr('تأكد من رقم الحجز.', 'Check the reference.')));
    }
    final t = st.trip(b.tripId), d = st.departure(b.departureId), c = st.company(b.companyId);
    final pays = st.payments.where((p) => p.bookingId == b.id).toList(), rfs = st.refunds.where((r) => r.bookingId == b.id).toList();
    final rev = st.reviews.where((r) => r.bookingId == b.id).firstOrNull;
    final pol = b.status == 'confirmed' ? st.refundPolicy(b) : null;
    final valid = b.status == 'confirmed' || b.status == 'completed';
    final soon = b.status == 'confirmed' && d != null && (d.start == iso(today) || d.start == iso(today.add(const Duration(days: 1))));

    return Scaffold(
      appBar: AppBar(title: Text(tr('تفاصيل الحجز', 'Booking details')), actions: [
        if (t != null) IconButton(tooltip: tr('صفحة الرحلة', 'Trip page'), onPressed: () => context.push('/trip/${t.id}'), icon: const Icon(Icons.open_in_new)),
      ]),
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          if (soon) Padding(padding: const EdgeInsets.only(bottom: 12), child: ReminderCard(b)),
          if (isNew)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Callout(icon: Icons.check_circle, tone: Tone.ok, child: Text('${tr('تم تأكيد حجزك!', 'Your booking is confirmed!')} ${tr('بعتنا الإشعار لك ولشركة ${L(c?.name)}. هتلاقي التذكرة هنا في أي وقت.', 'We notified you and ${L(c?.name)}. Your ticket is always here.')}')),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, children: [bookingPill(b.status), paymentPill(b.paymentStatus)]),
                const SizedBox(height: 10),
                Text(L(t?.title), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 18)),
                const SizedBox(height: 6),
                Row(children: [CoLogo(c, size: 20), const SizedBox(width: 6), Expanded(child: Text('${L(c?.name)} · ${c?.phone ?? ''}', style: const TextStyle(color: C.muted, fontSize: 13)))]),
                const Divider(height: 22),
                Kv(tr('رقم الحجز', 'Booking ref'), b.ref),
                Kv(tr('السفر', 'Departs'), fmtDL(d?.start)),
                Kv(tr('العودة', 'Returns'), fmtD(d?.end)),
                Kv(tr('الوجهة', 'Destination'), L(st.destination(t?.destId ?? '')?.name)),
                Kv(tr('المسافرون', 'Travellers'), '${b.count}'),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (b.holdLive) FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.teal700), onPressed: () => resumeCheckout(context, b), icon: const Icon(Icons.payment), label: Text(tr('أكمل الدفع', 'Complete payment'))),
            if (b.status == 'completed' && rev == null) FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.sand, foregroundColor: C.navy900), onPressed: () => showReviewSheet(context, b), icon: const Icon(Icons.star), label: Text(tr('قيّم الرحلة', 'Review this trip'))),
            if (b.status == 'confirmed' || b.status == 'pending_payment')
              OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: C.bad), onPressed: () => _cancel(context, st, b), child: Text(tr('طلب إلغاء', 'Request cancellation'))),
          ]),
          const SizedBox(height: 12),
          _card(tr('المسافرون', 'Travellers'), Column(children: [
            for (final (k, x) in b.lines.indexed)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(radius: 13, backgroundColor: C.teal50, child: Text('${k + 1}', style: const TextStyle(fontSize: 12, color: C.teal700))),
                title: Text('${x['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${x['age']} ${tr('سنة', 'yrs')} · ${x['kind'] == 'child' ? '${tr('طفل', 'Child')} ${bandLabelStr(x['band'] as String?)}' : tr('بالغ', 'Adult')}${k == 0 && (b.travelers.firstOrNull?['phone'] ?? '').toString().isNotEmpty ? ' · ${b.travelers.first['phone']}' : ''}'),
                trailing: Text(((x['price'] as num?) ?? 0) > 0 ? money(x['price'] as num) : tr('مجانًا', 'Free')),
              ),
          ])),
          _card(tr('الدفع', 'Payment'), Column(children: [
            ...linesSummary(b.lines),
            if (b.discount > 0) Kv('${tr('خصم', 'Discount')} ${b.promo}', '− ${money(b.discount)}', color: C.ok),
            Kv(tr('الإجمالي', 'Total'), money(b.total), bold: true),
            if (b.refunded > 0) Kv(tr('تم رد', 'Refunded'), money(b.refunded), color: C.teal700),
            if (pays.isNotEmpty) const Divider(height: 18),
            for (final p in pays)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text('${L(gateways[p.method]?.$1 ?? p.method)}${p.last4.isNotEmpty ? ' •••• ${p.last4}' : ''} · ${fmtDT(p.createdAt)}', style: const TextStyle(fontSize: 12.5))),
                  paymentPill(p.status),
                  const SizedBox(width: 6),
                  Text(money(p.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
          ])),
          if (rfs.isNotEmpty)
            _card(tr('طلبات الاسترداد', 'Refund requests'), Column(children: [
              for (final r in rfs)
                Row(children: [
                  Expanded(child: Text('${fmtD(r.createdAt)} · ${r.reason}', style: const TextStyle(fontSize: 12.5))),
                  Pill(switch (r.status) { 'approved' => tr('تمت الموافقة', 'Approved'), 'rejected' => tr('مرفوض', 'Declined'), _ => tr('قيد المراجعة', 'Under review') },
                      tone: switch (r.status) { 'approved' => Tone.ok, 'rejected' => Tone.bad, _ => Tone.warn }),
                  const SizedBox(width: 6),
                  Text(money(r.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
            ])),
          if (rev != null)
            _card(tr('تقييمك', 'Your review'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stars(rev.rating('overall')),
              const SizedBox(height: 6),
              Text(rev.text),
              if (rev.replyText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Callout(icon: Icons.reply, child: Text('${tr('رد الشركة', 'Company reply')}: ${rev.replyText}'))),
            ])),
          if (t != null && d != null) _meetCard(t, d),
          if (pol != null)
            _card(tr('لو ألغيت النهارده', 'If you cancel today'), Text(tr('باقي ${pol.days} يوم على السفر، فهتسترد ${pol.pct}٪ = ${money(pol.amount)}', '${pol.days} days before departure, so you’d get ${pol.pct}% = ${money(pol.amount)}'))),
          if (valid && t != null && d != null) ...[
            const SizedBox(height: 8),
            Text(tr('تذكرتك', 'Your ticket'), style: Theme.of(context).textTheme.titleLarge),
            Text(tr('اعرضها من الموبايل على مشرف الرحلة علشان يمسح الكود.', 'Show it on your phone so the host can scan the code.'), style: const TextStyle(color: C.muted, fontSize: 12.5)),
            const SizedBox(height: 10),
            TicketView(b: b, t: t, d: d, c: c, st: st),
          ] else if (b.status == 'pending_payment')
            Callout(icon: Icons.confirmation_number_outlined, child: Text(tr('التذكرة هتظهر هنا أول ما الدفع يتم.', 'Your ticket appears here as soon as payment is done.'))),
        ]),
      ),
    );
  }

  Widget _card(String title, Widget child) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 15.5)), const SizedBox(height: 8), child])),
      );

  Widget _meetCard(Trip t, Departure d) {
    final m = t.meet;
    final route = routePoints(t);
    if (m == null && route.length < 2) return const SizedBox.shrink();
    final flight = m?['mode'] == 'flight';
    final place = ((flight ? m!['airport'] : m?['point']) as Map?) ?? {};
    return _card(flight ? tr('السفر بالطيران', 'Your flight') : tr('التجمع وخط السير', 'Meeting & route'), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      MeetBlock(t: t, d: d),
      if (hasLL(place)) Padding(padding: const EdgeInsets.only(top: 8), child: MapBlock([{...place.cast<String, dynamic>(), 'tag': flight ? tr('المطار', 'Airport') : tr('التجمع', 'Meeting')}], route: false)),
      if (route.length > 1) ...[const SizedBox(height: 10), Text(tr('خط سير الرحلة', 'Trip route'), style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 6), MapBlock(route)],
    ]));
  }

  Future<void> _cancel(BuildContext context, AppState st, Booking b) async {
    String text;
    if (b.status == 'pending_payment') {
      text = tr('الحجز لسه ما اتدفعش. هيتلغى فورًا وهتتفك المقاعد.', 'This booking isn’t paid yet. It will be cancelled immediately and the seats released.');
    } else {
      final p = st.refundPolicy(b);
      text = p.amount > 0
          ? tr('حسب سياسة الرحلة هتسترد ${p.pct}٪ (${money(p.amount)}). الطلب هيتراجع من إدارة Travel U ويرجع المبلغ بنفس طريقة الدفع.', 'Under the trip policy you’ll get ${p.pct}% back (${money(p.amount)}). Travel U will review it and refund to the original payment method.')
          : tr('باقي أقل من ٧ أيام على السفر، فمفيش استرداد حسب سياسة الرحلة. متأكد إنك عايز تلغي؟', 'It’s less than 7 days to departure, so there’s no refund under the policy. Cancel anyway?');
    }
    final reason = await confirmDialog(context, title: tr('إلغاء الحجز', 'Cancel booking'), text: text, ok: tr('تأكيد الإلغاء', 'Confirm cancellation'), danger: true, input: tr('سبب الإلغاء (اختياري)', 'Reason (optional)'));
    if (reason == false) return;
    final why = reason as String;
    try {
      final r = await st.act(() => st.repo.requestCancel(b.id, why.isEmpty ? tr('بدون سبب', 'No reason given') : why));
      if (context.mounted) {
        toast(context, (r is Map && r['kind'] == 'refund_pending') ? tr('تم إرسال طلب الاسترداد. هنبلغك بعد المراجعة.', 'Refund request sent. We’ll notify you after review.') : tr('تم إلغاء الحجز.', 'Booking cancelled.'));
      }
    } catch (e) {
      if (context.mounted) toast(context, e.toString(), bad: true);
    }
  }
}

/// Meeting / flight details for a departure (tkMeetBlock() in src/7b-ticket.js).
class MeetBlock extends StatelessWidget {
  final Trip t;
  final Departure d;
  const MeetBlock({super.key, required this.t, required this.d});
  @override
  Widget build(BuildContext context) {
    final m = t.meet ?? {}, mode = (m['mode'] ?? 'bus').toString();
    if (mode == 'flight') {
      final a = (m['airport'] as Map?) ?? {};
      return _row(Icons.flight_takeoff, '${tr('الطيارة', 'Flight')} ${d.flightNo} ${d.flightAt != null ? tr('الساعة ', 'at ') + fmtTime(d.flightAt) : ''}', '${a['name'] ?? ''}${(a['terminal'] ?? '').toString().isNotEmpty ? ' – ${tr('صالة', 'Terminal')} ${a['terminal']}' : ''}',
          d.meetAt != null ? tr('لازم توصل المطار قبل الساعة ${fmtTime(d.meetAt)} (٣ ساعات على الأقل قبل الطيارة).', 'Be at the airport by ${fmtTime(d.meetAt)} (at least 3 hours before take‑off).') : null);
    }
    final p = (m['point'] as Map?) ?? {};
    if ((p['name'] ?? '').toString().isEmpty && d.meetAt == null) return const SizedBox.shrink();
    return _row(mode == 'self' ? Icons.place_outlined : Icons.directions_bus_outlined,
        '${mode == 'self' ? tr('الاستقبال', 'Check‑in') : tr('تجمع الأتوبيس', 'Coach meeting')}${d.meetAt != null ? ' ${tr('الساعة ', 'at ')}${fmtTime(d.meetAt)}' : ''}',
        '${p['name'] ?? ''}${(p['address'] ?? '').toString().isNotEmpty ? ' – ${p['address']}' : ''}',
        d.meetAt != null ? tr('اوصل قبل الميعاد بربع ساعة. الأتوبيس مش بيستنى.', 'Arrive 15 minutes early — the coach won’t wait.') : null);
  }

  Widget _row(IconData i, String title, String sub, String? warn) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(radius: 18, backgroundColor: C.teal50, child: Icon(i, color: C.teal700, size: 20)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy)),
            if (sub.isNotEmpty) Text(sub),
            if (warn != null) Text(warn, style: const TextStyle(color: C.warn, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ]),
        ),
      ]);
}

/// Front and back of the ticket (ticketHTML() in src/7b-ticket.js).
class TicketView extends StatelessWidget {
  final Booking b;
  final Trip t;
  final Departure d;
  final Company? c;
  final AppState st;
  const TicketView({super.key, required this.b, required this.t, required this.d, required this.c, required this.st});

  @override
  Widget build(BuildContext context) {
    final lines = b.lines, kids = lines.where((x) => x['kind'] == 'child').length, adults = lines.length - kids;
    final paid = ['paid', 'partially_refunded', 'refunded'].contains(b.paymentStatus) ? b.total : 0;
    final due = (b.total - paid).clamp(0, double.infinity);
    final lead = b.travelers.firstOrNull ?? {};
    final url = ticketUrl(b);
    final flight = t.meet?['mode'] == 'flight';
    final pol = L(t.policy), polShort = pol.length > 260 ? '${pol.substring(0, 257)}…' : pol;
    final notes = L(t.o['ticketNotes']);
    final steps = [
      if (flight) ...[
        tr('اوصل المطار قبل ميعاد الطيارة بـ٣ ساعات على الأقل، ومعاك بطاقة الرقم القومي أو جواز السفر لكل مسافر.', 'Reach the airport at least 3 hours before take‑off with ID or passport for every traveller.'),
        tr('اتوجه لصالة السفر المكتوبة على التذكرة، ومندوب الشركة هيقابلك عند كاونتر السفر.', 'Go to the terminal on your ticket; the company rep meets you at check‑in.'),
      ] else ...[
        tr('اوصل نقطة التجمع قبل الميعاد بربع ساعة على الأقل. الأتوبيس بيتحرك في ميعاده.', 'Be at the meeting point at least 15 minutes early. The coach leaves on time.'),
        tr('خلي معاك بطاقة الرقم القومي لكل مسافر بالغ، وشهادة ميلاد أو صورة منها للأطفال.', 'Carry ID for every adult and a birth certificate (or copy) for children.'),
      ],
      tr('اعرض التذكرة (مطبوعة أو على الموبايل) على مشرف الرحلة علشان يمسح الكود.', 'Show this ticket (printed or on your phone) so the host can scan the code.'),
      tr('أي تغيير في الميعاد بيوصلك كإشعار. التذكير بيوصلك قبل الرحلة بيوم ويوم الرحلة.', 'Any change is sent to you as a notification; you’re reminded the day before and on the day.'),
    ];
    Widget lbl(String s) => Text(s, style: const TextStyle(fontSize: 11, color: C.faint));
    Widget cell(String k, String v) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [lbl(k), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 13.5))]));

    final front = Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line), boxShadow: [BoxShadow(color: C.navy.withValues(alpha: .06), blurRadius: 14, offset: const Offset(0, 6))]),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: C.navy,
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const BrandLogo(height: 30, dark: true),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tr('تذكرة رحلة', 'Trip ticket'), style: const TextStyle(color: Color(0xFFC7D5E2), fontSize: 11)),
              Text(tr('إثبات حجز', 'Booking proof'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [CoLogo(c, size: 26), const SizedBox(width: 8), Expanded(child: Text('${L(c?.name)} · ${c?.phone ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)))]),
            const SizedBox(height: 10),
            Text(L(t.title), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 16.5)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                cell(tr('السفر', 'Departs'), fmtDL(d.start)),
                cell(tr('العودة', 'Returns'), fmtDL(d.end)),
                cell(tr('الوجهة والمدة', 'Destination & length'), '${L(st.destination(t.destId)?.name)} · ${nightsLabel(t.days)}'),
                cell(tr('عدد الأفراد', 'Travellers'), tr('${lines.length} ($adults بالغ${kids > 0 ? '، $kids طفل' : ''})', '${lines.length} ($adults adult${adults == 1 ? '' : 's'}${kids > 0 ? ', $kids child${kids == 1 ? '' : 'ren'}' : ''})')),
              ])),
              Column(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(border: Border.all(color: C.line), borderRadius: BorderRadius.circular(10)),
                  child: QrImageView(data: url, size: 118, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: C.navy), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: C.navy)),
                ),
                const SizedBox(height: 4),
                SelectableText(b.ref, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, letterSpacing: 1)),
                SizedBox(width: 130, child: Text(tr('امسح الكود للتحقق من الحجز', 'Scan to verify this booking'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: C.faint))),
              ]),
            ]),
            MeetBlock(t: t, d: d),
            const Divider(height: 22),
            lbl(tr('صاحب الحجز', 'Booked by')),
            Text('${lead['name'] ?? st.me?.name ?? ''}  ${lead['phone'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final (k, x) in lines.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 22, child: Text('${k + 1}', style: const TextStyle(color: C.faint))),
                  Expanded(child: Text('${x['name']}${k == 0 ? ' (${tr('الأساسي', 'lead')})' : ''}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Text('${x['age']} · ${x['kind'] == 'child' ? tr('طفل', 'Child') : tr('بالغ', 'Adult')}   ', style: const TextStyle(fontSize: 12.5, color: C.muted)),
                  Text(((x['price'] as num?) ?? 0) > 0 ? money(x['price'] as num) : tr('مجانًا', 'Free'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ),
            const Divider(height: 20),
            Kv(tr('السعر للفرد (بالغ)', 'Per adult'), money(b.unitPrice)),
            if (b.discount > 0) Kv(tr('الخصم', 'Discount'), '− ${money(b.discount)}', color: C.ok),
            Kv(tr('إجمالي الحجز', 'Booking total'), money(b.total), bold: true),
            Kv(tr('المتبقي على العميل', 'Balance due'), due > 0 ? money(due) : tr('٠ – مدفوع بالكامل', '0 – paid in full'), color: due > 0 ? C.bad : C.ok),
            if (b.refunded > 0) Text(tr('تم رد ${money(b.refunded)} للعميل.', '${money(b.refunded)} refunded.'), style: const TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(height: 8),
            Row(children: [const Icon(Icons.verified, color: C.ok, size: 18), const SizedBox(width: 6), Text(tr('عميل Travel U – حجز مؤكد', 'Travel U customer – confirmed'), style: const TextStyle(color: C.ok, fontWeight: FontWeight.w700))]),
          ]),
        ),
      ]),
    );

    final back = Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('تعليمات وملاحظات', 'Instructions & notes'), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 15.5)),
        const SizedBox(height: 8),
        Text(tr('قبل السفر', 'Before you go'), style: const TextStyle(fontWeight: FontWeight.w700)),
        for (final s in steps) Padding(padding: const EdgeInsets.only(top: 4), child: Text('• $s', style: const TextStyle(fontSize: 13, height: 1.45))),
        if (notes.isNotEmpty) ...[const SizedBox(height: 10), Text(tr('ملاحظات من الشركة', 'Notes from the company'), style: const TextStyle(fontWeight: FontWeight.w700)), Text(notes, style: const TextStyle(fontSize: 13))],
        const SizedBox(height: 10),
        Text(tr('سياسة الإلغاء (مختصرة)', 'Cancellation policy (short)'), style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(polShort, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 10),
        Text(tr('إثبات الحجز عن طريق المنصة', 'Proof of booking through Travel U'), style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(tr('الحجز ده اتعمل واتدفع عن طريق منصة Travel U. امسح الكود أو افتح الرابط علشان تتأكد إنه صحيح وساري.', 'This booking was made and paid through Travel U. Scan the code or open the link to check it’s genuine and valid.'), style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: SelectableText(url, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 11.5, color: C.teal700))),
          IconButton(
            tooltip: tr('نسخ الرابط', 'Copy link'),
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              toast(context, tr('اتنسخ الرابط.', 'Link copied.'));
            },
          ),
        ]),
        const SizedBox(height: 6),
        Text('${L(c?.name)}: ${c?.phone ?? ''} · Travel U: ${AppConfig.supportEmail}', style: const TextStyle(fontSize: 12.5, color: C.muted)),
      ]),
    );
    return Column(children: [front, back]);
  }
}

/// Review form (review-open in src/7-customer.js): five star ratings and at least 20 characters.
Future<void> showReviewSheet(BuildContext context, Booking b) async {
  final st = context.read<AppState>();
  final rows = {'overall': tr('التجربة بشكل عام', 'Overall experience'), 'organization': tr('جودة التنظيم', 'Organization'), 'service': tr('جودة الخدمة', 'Service quality'), 'punctuality': tr('الالتزام بالمواعيد', 'Punctuality'), 'company': tr('الشركة المنظمة', 'Tour company')};
  final ratings = <String, int>{for (final k in rows.keys) k: 0};
  final text = TextEditingController();
  String? err;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      return Padding(
        padding: EdgeInsets.fromLTRB(18, 0, 18, MediaQuery.of(c).viewInsets.bottom + 18),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('قيّم رحلتك', 'Review your trip'), style: Theme.of(c).textTheme.titleLarge),
            Text(L(st.trip(b.tripId)?.title), style: const TextStyle(color: C.muted)),
            const SizedBox(height: 10),
            for (final e in rows.entries)
              Row(children: [
                Expanded(child: Text(e.value)),
                for (var s = 1; s <= 5; s++)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: '$s',
                    onPressed: () => setS(() => ratings[e.key] = s),
                    icon: Icon(s <= ratings[e.key]! ? Icons.star_rounded : Icons.star_outline_rounded, color: C.sand),
                  ),
              ]),
            const SizedBox(height: 8),
            TextField(controller: text, maxLines: 4, decoration: InputDecoration(labelText: tr('اكتب رأيك', 'Your review'), helperText: tr('٢٠ حرف على الأقل. هيتنشر باسمك على صفحة الرحلة.', 'At least 20 characters. Published under your name.'))),
            if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: C.bad))),
            const SizedBox(height: 12),
            BusyButton(
              label: tr('نشر التقييم', 'Publish review'),
              expand: true,
              onPressed: () async {
                if (ratings.values.any((v) => v < 1)) return setS(() => err = tr('اختر عدد النجوم لكل بند.', 'Pick a rating for every row.'));
                if (text.text.trim().length < 20) return setS(() => err = tr('اكتب ٢٠ حرف على الأقل.', 'Write at least 20 characters.'));
                await st.act(() => st.repo.addReview(b.id, ratings, text.text.trim()));
                if (c.mounted) {
                  Navigator.pop(c);
                  toast(context, tr('شكرًا! تم نشر تقييمك.', 'Thanks! Your review is published.'));
                }
              },
            ),
          ]),
        ),
      );
    }),
  );
}

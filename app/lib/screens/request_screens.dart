import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'booking_screens.dart' show resumeCheckout;

/// Vocab from src/6e-requests.js.
const stays = {'any': {'ar': 'أي مستوى', 'en': 'Any'}, 'camp': {'ar': 'كامب / بيت بدوي', 'en': 'Camp / eco‑lodge'}, '3': {'ar': 'فندق ٣ نجوم', 'en': '3‑star hotel'}, '4': {'ar': 'فندق ٤ نجوم', 'en': '4‑star hotel'}, '5': {'ar': 'فندق ٥ نجوم', 'en': '5‑star hotel'}, 'apt': {'ar': 'شقة فندقية', 'en': 'Serviced apartment'}};
const meals = {'none': {'ar': 'بدون وجبات', 'en': 'No meals'}, 'breakfast': {'ar': 'إفطار', 'en': 'Breakfast'}, 'half': {'ar': 'نصف إقامة', 'en': 'Half board'}, 'full': {'ar': 'إقامة كاملة', 'en': 'Full board'}, 'all': {'ar': 'شامل كل شيء', 'en': 'All inclusive'}};
const transports = {'bus': {'ar': 'أتوبيس سياحي', 'en': 'Coach'}, 'flight': {'ar': 'طيران داخلي', 'en': 'Domestic flight'}, 'car': {'ar': 'عربية خاصة بسواق', 'en': 'Private car & driver'}, 'train': {'ar': 'قطار', 'en': 'Train'}, 'own': {'ar': 'هوصل بنفسي', 'en': 'I’ll get there myself'}};

String leftText(String isoTime) {
  final ms = DateTime.tryParse(isoTime)?.difference(DateTime.now()) ?? Duration.zero;
  if (ms.inSeconds <= 0) return tr('انتهت', 'ended');
  final h = ms.inHours, d = h ~/ 24;
  return d >= 1 ? tr('باقي $d يوم', '$d days left') : tr('باقي $h ساعة', '$h h left');
}

/// "Plan your own trip" (viewPlan() in src/6e-requests.js): three steps, then the request goes to every approved company.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  int step = 1;
  final dests = <String>[];
  bool anyDest = false;
  DateTime from = today.add(const Duration(days: 21)), to = today.add(const Duration(days: 24));
  int flex = 0, adults = 2, children = 0, window = 5;
  final budgetMin = TextEditingController(), budgetMax = TextEditingController(), special = TextEditingController();
  String stay = '4', meal = 'half';
  final transport = <String>{'bus'}, types = <String>{};
  final program = <TextEditingController>[];
  String? err;

  int get days => (to.difference(from).inDays + 1).clamp(1, 14);

  void _syncProgram() {
    while (program.length < days) {
      program.add(TextEditingController());
    }
    while (program.length > days) {
      program.removeLast();
    }
  }

  String? _validate1() {
    if (dests.isEmpty && !anyDest) return tr('اختار وجهة واحدة على الأقل، أو "اقترحوا عليّا".', 'Pick at least one destination, or “Suggest one”.');
    if (!from.isAfter(today)) return tr('التاريخ لازم يكون بعد النهارده.', 'The date must be after today.');
    if (to.isBefore(from)) return tr('النهاية لازم تكون بعد البداية.', 'End must be after start.');
    if (to.difference(from).inDays >= 30) return tr('أقصى مدة ٣٠ يوم.', '30 days max.');
    if (adults < 1) return tr('فرد بالغ واحد على الأقل.', 'At least one adult.');
    if (adults + children > 40) return tr('أقصى عدد ٤٠ مسافر.', '40 travellers max.');
    final mn = num.tryParse(budgetMin.text), mx = num.tryParse(budgetMax.text);
    if (mn != null && mx != null && mx < mn) return tr('أعلى الميزانية لازم يكون أكبر من البداية.', 'The budget maximum must be above the minimum.');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    if (st.openRequests.length >= AppConfig.maxOpenRequests) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('خطط رحلتك', 'Plan your trip'))),
        body: EmptyState(
          icon: Icons.explore_outlined,
          title: tr('عندك ${AppConfig.maxOpenRequests} طلبات مفتوحة', 'You have ${AppConfig.maxOpenRequests} open requests'),
          text: tr('اقفل أو ألغِ طلب من طلباتك قبل ما تعمل طلب جديد.', 'Close or cancel one of them before making a new request.'),
          action: FilledButton(onPressed: () => context.pushReplacement('/me/requests'), child: Text(tr('طلباتي', 'My requests'))),
        ),
      );
    }
    _syncProgram();
    final steps = [tr('الأساسيات', 'Basics'), tr('المواصفات', 'Preferences'), tr('البرنامج والإرسال', 'Programme & send')];
    return Scaffold(
      appBar: AppBar(title: Text(tr('خطط رحلتك', 'Plan your trip'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
        Text('${tr('الخطوة', 'Step')} $step / 3 — ${steps[step - 1]}', style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: step / 3, color: C.teal700, backgroundColor: C.line, minHeight: 5, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 16),
        if (step == 1) ..._step1(st),
        if (step == 2) ..._step2(st),
        if (step == 3) ..._step3(st),
        if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Callout(icon: Icons.error_outline, tone: Tone.bad, child: Text(err!))),
        const SizedBox(height: 18),
        Row(children: [
          if (step > 1) OutlinedButton(onPressed: () => setState(() { step--; err = null; }), child: Text(tr('رجوع', 'Back'))),
          if (step > 1) const SizedBox(width: 10),
          Expanded(
            child: step < 3
                ? FilledButton(
                    onPressed: () => setState(() {
                      err = step == 1 ? _validate1() : null;
                      if (err == null) step++;
                    }),
                    child: Text(tr('التالي', 'Next')),
                  )
                : BusyButton(label: tr('ابعت الطلب للشركات', 'Send to companies'), onPressed: () => _send(st)),
          ),
        ]),
      ]),
    );
  }

  Widget _h(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(t, style: Theme.of(context).textTheme.titleMedium));

  Widget _counter(String label, int v, int minV, void Function(int) set) => Row(children: [
        Expanded(child: Text(label)),
        IconButton.outlined(onPressed: v <= minV ? null : () => setState(() => set(v - 1)), icon: const Icon(Icons.remove)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('$v', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        IconButton.outlined(onPressed: () => setState(() => set(v + 1)), icon: const Icon(Icons.add)),
      ]);

  List<Widget> _step1(AppState st) => [
        _h(tr('رايح فين؟ (اختار واحدة أو أكتر)', 'Where to? (one or more)')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final d in st.destinations)
            FilterChip(label: Text(L(d.name)), selected: dests.contains(d.id), onSelected: (on) => setState(() { on ? dests.add(d.id) : dests.remove(d.id); if (dests.isNotEmpty) anyDest = false; })),
          FilterChip(avatar: const Icon(Icons.auto_awesome, size: 16), label: Text(tr('اقترحوا عليّا', 'Suggest one')), selected: anyDest, onSelected: (on) => setState(() { anyDest = on; if (on) dests.clear(); })),
        ]),
        _h(tr('التاريخ', 'Dates')),
        OutlinedButton.icon(
          icon: const Icon(Icons.event),
          label: Text('${fmtD(from)} – ${fmtD(to)}'),
          onPressed: () async {
            final r = await showDateRangePicker(context: context, firstDate: today.add(const Duration(days: 1)), lastDate: today.add(const Duration(days: 540)), initialDateRange: DateTimeRange(start: from, end: to));
            if (r != null) setState(() { from = r.start; to = r.end; });
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          value: flex,
          decoration: InputDecoration(labelText: tr('مرونة التاريخ', 'Date flexibility')),
          items: [(0, tr('التاريخ ثابت', 'Fixed dates')), (1, '± ${tr('يوم', '1 day')}'), (3, '± ${tr('٣ أيام', '3 days')}'), (7, '± ${tr('أسبوع', '1 week')}')].map((x) => DropdownMenuItem(value: x.$1, child: Text(x.$2))).toList(),
          onChanged: (v) => setState(() => flex = v ?? 0),
        ),
        _h(tr('المسافرون', 'Travellers')),
        _counter(tr('الكبار', 'Adults'), adults, 1, (v) => adults = v),
        _counter(tr('الأطفال (تحت ١٢)', 'Children (<12)'), children, 0, (v) => children = v),
        _h(tr('الميزانية للفرد (اختياري)', 'Budget per person (optional)')),
        Row(children: [
          Expanded(child: TextField(controller: budgetMin, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('من (ج.م)', 'From (EGP)')))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: budgetMax, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('إلى (ج.م)', 'To (EGP)')))),
        ]),
      ];

  List<Widget> _step2(AppState st) => [
        _h(tr('مستوى الإقامة', 'Accommodation')),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in stays.entries) ChoiceChip(label: Text(L(e.value)), selected: stay == e.key, onSelected: (_) => setState(() => stay = e.key))]),
        _h(tr('الوجبات', 'Meals')),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in meals.entries) ChoiceChip(label: Text(L(e.value)), selected: meal == e.key, onSelected: (_) => setState(() => meal = e.key))]),
        _h(tr('المواصلات', 'Transport')),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final e in transports.entries) FilterChip(label: Text(L(e.value)), selected: transport.contains(e.key), onSelected: (on) => setState(() => on ? transport.add(e.key) : transport.remove(e.key)))]),
        _h(tr('نوع الرحلة', 'Trip type')),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final c in st.categories) FilterChip(label: Text(L(c.name)), selected: types.contains(c.id), onSelected: (on) => setState(() => on ? types.add(c.id) : types.remove(c.id)))]),
        _h(tr('طلبات خاصة (اختياري)', 'Special requests (optional)')),
        TextField(controller: special, maxLines: 3, maxLength: 1000, decoration: InputDecoration(hintText: tr('مثال: غرفة مطلة على البحر، كرسي متحرك، أكل نباتي…', 'e.g. sea view, wheelchair access, vegetarian food…'))),
      ];

  List<Widget> _step3(AppState st) => [
        Text(tr('اكتب اللي نفسك تعمله كل يوم ($days أيام). ممكن تسيبه فاضي والشركة تقترح البرنامج.', 'Describe what you’d like each day ($days days). Leave it empty and companies will propose one.'), style: const TextStyle(color: C.muted)),
        const SizedBox(height: 10),
        for (var k = 0; k < program.length; k++)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: program[k], decoration: InputDecoration(labelText: '${tr('اليوم', 'Day')} ${k + 1}', hintText: tr('مثال: غطس الصبح وسهرة على البحر', 'e.g. morning dive, evening by the sea')))),
        _h(tr('الشركات تبعت عروض لحد إمتى؟', 'Receive offers for')),
        SegmentedButton<int>(
          segments: [for (final n in [3, 5, 7]) ButtonSegment(value: n, label: Text(tr('$n أيام', '$n days')))],
          selected: {window},
          onSelectionChanged: (s) => setState(() => window = s.first),
        ),
        const SizedBox(height: 14),
        Callout(icon: Icons.info_outline, child: Text(tr('الطلب هيوصل لكل الشركات المعتمدة (${st.approvedCompanies.length}). هيشوفوا مواصفاتك وحروف اسمك الأولى بس، وبيانات التواصل بتظهر للشركة اللي هتحجز عرضها.', 'It goes to every approved company (${st.approvedCompanies.length}). They see your preferences and initials only; contact details go to the company whose offer you book.'))),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Kv(tr('الوجهة', 'Where'), dests.isNotEmpty ? dests.map((x) => L(st.destination(x)?.name)).join('، ') : tr('مقترحة', 'Suggested')),
              Kv(tr('التاريخ', 'When'), '${fmtDS(from)} – ${fmtDS(to)}'),
              Kv(tr('المسافرون', 'Who'), '$adults${children > 0 ? ' + $children' : ''}'),
              Kv(tr('الميزانية', 'Budget'), budgetMax.text.isEmpty ? '—' : money(num.tryParse(budgetMax.text))),
              Kv(tr('الإقامة', 'Stay'), L(stays[stay])),
            ]),
          ),
        ),
      ];

  Future<void> _send(AppState st) async {
    final payload = {
      'dests': dests, 'anyDest': anyDest, 'from': iso(from), 'to': iso(to), 'flex': flex, 'adults': adults, 'children': children,
      'budgetMin': num.tryParse(budgetMin.text) ?? '', 'budgetMax': num.tryParse(budgetMax.text) ?? '', 'stay': stay, 'meals': meal,
      'transport': transport.toList(), 'types': types.toList(), 'special': special.text.trim(),
      'program': [for (var k = 0; k < program.length; k++) {'day': k + 1, 'text': program[k].text.trim()}], 'window': window,
    };
    final id = await st.act(() => st.repo.createTripRequest(payload));
    if (!mounted) return;
    toast(context, tr('طلبك وصل لكل الشركات. هنبلغك أول ما توصلك عروض.', 'Your request went to every company. We’ll tell you as offers arrive.'));
    context.pushReplacement('/me/request/$id');
  }
}

class MyRequestsScreen extends StatelessWidget {
  const MyRequestsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('رحلاتي المخصصة', 'My custom trips'))),
      floatingActionButton: st.openRequests.length < AppConfig.maxOpenRequests ? FloatingActionButton.extended(onPressed: () => context.push('/plan'), icon: const Icon(Icons.add), label: Text(tr('طلب جديد', 'New request'))) : null,
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: st.requests.isEmpty
            ? ListView(children: [EmptyState(icon: Icons.explore_outlined, title: tr('لسه ما عملتش طلبات', 'No requests yet'), text: tr('اكتب الرحلة اللي في دماغك والشركات تبعتلك عروض.', 'Describe the trip you have in mind and operators send you offers.'))])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                itemCount: st.requests.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, k) {
                  final r = st.requests[k];
                  final n = st.requestOffers(r.id).where((o) => o.status == 'sent' || o.status == 'accepted').length;
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      onTap: () => context.push('/me/request/${r.id}'),
                      leading: const CircleAvatar(backgroundColor: C.teal50, child: Icon(Icons.explore_outlined, color: C.teal700)),
                      title: Text('${tr('رحلة إلى ', 'Trip to ')}${st.requestTitle(r)}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 4),
                        requestPill(r.status),
                        const SizedBox(height: 4),
                        Text('${fmtDS(r.from)} – ${fmtDS(r.to)} · ${r.pax}${r.receiving ? ' · ${leftText(r.expiresAt)}' : ''}'),
                      ]),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$n', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.navy)), Text(tr('عروض', 'offers'), style: const TextStyle(fontSize: 11, color: C.muted))]),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// viewMyRequest(): the request summary and the offers, sorted by price or company rating.
class RequestScreen extends StatefulWidget {
  final String id;
  const RequestScreen({super.key, required this.id});
  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen> {
  String sort = 'price';

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final r = st.request(widget.id);
    if (r == null) return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.explore_off_outlined, title: tr('الطلب غير موجود', 'Request not found')));
    int live(Offer o) => (o.status == 'sent' || o.status == 'accepted') ? 0 : 1;
    final offers = st.requestOffers(r.id)
      ..sort((a, b) {
        final l = live(a) - live(b);
        if (l != 0) return l;
        if (sort == 'rating') {
          final p = (st.company(b.companyId)?.platformRating ?? 0).compareTo(st.company(a.companyId)?.platformRating ?? 0);
          return p != 0 ? p : st.companyRating(b.companyId).avg.compareTo(st.companyRating(a.companyId).avg);
        }
        return a.price.compareTo(b.price);
      });
    final askers = st.requestMessages(r.id).map((m) => m.companyId).toSet().where((cid) => !offers.any((o) => o.companyId == cid)).toList();
    final booking = st.bookings.where((b) => b.requestId == r.id && ['confirmed', 'completed', 'refund_pending', 'pending_payment'].contains(b.status)).firstOrNull;
    final canCancel = (r.status == 'open' || r.status == 'accepted') && !(booking != null && booking.paymentStatus == 'paid');

    return Scaffold(
      appBar: AppBar(title: Text(tr('رحلتي المخصصة', 'My custom trip')), actions: [
        if (canCancel)
          TextButton(
            onPressed: () async {
              final ok = await confirmDialog(context, title: tr('إلغاء طلب الرحلة؟', 'Cancel this request?'), text: tr('الطلب هيتقفل والشركات اللي بعتت عروض هيوصلها إشعار.', 'The request closes and companies that offered will be notified.'), ok: tr('إلغاء الطلب', 'Cancel request'), danger: true);
              if (ok == false) return;
              try {
                await st.act(() => st.repo.cancelTripRequest(r.id));
                if (context.mounted) toast(context, tr('تم إلغاء الطلب.', 'Request cancelled.'));
              } catch (e) {
                if (context.mounted) toast(context, e.toString(), bad: true);
              }
            },
            child: Text(tr('إلغاء الطلب', 'Cancel request'), style: const TextStyle(color: C.bad)),
          ),
      ]),
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            requestPill(r.status),
            if (r.receiving) Text('${tr('الشركات تقدر تبعت عروض لحد', 'Offers accepted until')} ${fmtDT(r.expiresAt)}', style: const TextStyle(fontSize: 12.5, color: C.muted)),
          ]),
          const SizedBox(height: 6),
          Text('${tr('رحلة إلى ', 'Trip to ')}${st.requestTitle(r)}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          if (r.status == 'booked' && booking != null)
            Callout(
              icon: Icons.check_circle,
              tone: Tone.ok,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('تم حجز رحلتك المخصصة.', 'Your custom trip is booked.')} ${tr('بيانات التواصل بتاعتك وصلت للشركة.', 'The company now has your contact details.')}'),
                TextButton(onPressed: () => context.push('/me/booking/${booking.ref}'), child: Text(tr('تفاصيل الحجز', 'Booking details'))),
              ]),
            ),
          if (r.status == 'accepted')
            Callout(icon: Icons.timer_outlined, tone: Tone.warn, child: Text(tr('قبلت عرض ولسه الدفع ما اكتملش. لو ما دفعتش خلال ٣٠ دقيقة الطلب بيرجع مفتوح والعروض التانية ترجع متاحة.', 'You accepted an offer but haven’t paid yet. If unpaid within 30 minutes, the request reopens and other offers become available again.'))),
          const SizedBox(height: 10),
          _summary(st, r),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Text(tr('العروض (${offers.length})', 'Offers (${offers.length})'), style: Theme.of(context).textTheme.titleMedium)),
            if (offers.length > 1)
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [ButtonSegment(value: 'price', label: Text(tr('السعر', 'Price'))), ButtonSegment(value: 'rating', label: Text(tr('التقييم', 'Rating')))],
                selected: {sort},
                onSelectionChanged: (s) => setState(() => sort = s.first),
              ),
          ]),
          const SizedBox(height: 10),
          if (offers.isEmpty)
            Card(
              child: EmptyState(
                icon: Icons.mail_outline,
                title: r.receiving ? tr('لسه مفيش عروض', 'No offers yet') : tr('ما وصلتش عروض', 'No offers arrived'),
                text: r.receiving ? tr('طلبك وصل لكل الشركات. هنبلغك أول ما يوصل عرض.', 'Your request went out to every company. We’ll tell you when an offer arrives.') : tr('تقدر تعمل طلب جديد بمواصفات مختلفة.', 'You can make a new request with different preferences.'),
              ),
            ),
          for (final o in offers) Padding(padding: const EdgeInsets.only(bottom: 12), child: _OfferCard(r: r, o: o)),
          if (askers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tr('أسئلة من شركات', 'Questions from companies'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final cid in askers)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  leading: CoLogo(st.company(cid)),
                  title: Text(L(st.company(cid)?.name)),
                  children: [Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: ChatThread(r: r, companyId: cid))],
                ),
              ),
          ],
        ]),
      ),
    );
  }

  Widget _summary(AppState st, TripRequest r) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Kv(tr('التاريخ', 'When'), '${fmtD(r.from)} – ${fmtD(r.to)}'),
            Kv(tr('المسافرون', 'Who'), '${r.adults}${r.children > 0 ? ' + ${r.children}' : ''}'),
            if (r.budgetMax > 0) Kv(tr('الميزانية للفرد', 'Budget per person'), '${tr('حتى', 'up to')} ${money(r.budgetMax)}'),
            Kv(tr('الإقامة', 'Stay'), L(stays[r.stay] ?? stays['any'])),
            Kv(tr('الوجبات', 'Meals'), L(meals[r.meals] ?? '')),
            if (r.transport.isNotEmpty) Kv(tr('المواصلات', 'Transport'), r.transport.map((x) => L(transports[x] ?? x)).join('، ')),
            if (r.special.isNotEmpty) Align(alignment: AlignmentDirectional.centerStart, child: Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.special, style: const TextStyle(color: C.muted)))),
          ]),
        ),
      );
}

class _OfferCard extends StatefulWidget {
  final TripRequest r;
  final Offer o;
  const _OfferCard({required this.r, required this.o});
  @override
  State<_OfferCard> createState() => _OfferCardState();
}

class _OfferCardState extends State<_OfferCard> {
  bool chat = false;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final r = widget.r, o = widget.o, c = st.company(o.companyId), cr = st.companyRating(o.companyId);
    final msgs = st.requestMessages(r.id, o.companyId);
    final canAct = r.status == 'open' && o.status == 'sent';
    final payPending = r.status == 'accepted' && r.acceptedOfferId == o.id;
    final dim = o.status != 'sent' && o.status != 'accepted';
    final matches = <(String, bool)>[
      if (r.dests.isNotEmpty) (tr('الوجهة', 'Destination'), r.dests.contains(o.destId)),
      (tr('التاريخ', 'Dates'), o.start == r.from || (DateTime.tryParse(o.start) != null && daysBetween(r.from, o.start).abs() <= (r.o['flex'] as num? ?? 0))),
      if (r.stay.isNotEmpty && r.stay != 'any') (tr('الإقامة', 'Stay'), o.stayLevel == r.stay),
      if (r.transport.isNotEmpty) (tr('المواصلات', 'Transport'), r.transport.contains(o.transportType)),
    ];
    return Opacity(
      opacity: dim ? .6 : 1,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CoLogo(c, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(L(c?.name), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
                  Row(children: [Stars(cr.avg, count: cr.count, size: 12), const SizedBox(width: 6), PlatformStars(c?.platformRating ?? 0)]),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(money(o.price), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 17)),
                Text('${tr('للفرد', 'per person')} · ${tr('الإجمالي', 'total')} ${money(o.total)}', style: const TextStyle(fontSize: 11, color: C.muted)),
              ]),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (o.status != 'sent') offerPill(o.status),
              if (r.budgetMax > 0)
                o.price <= r.budgetMax
                    ? Pill(tr('في حدود ميزانيتك', 'Within your budget'), tone: Tone.ok)
                    : Pill(tr('أعلى بـ ${((o.price - r.budgetMax) / r.budgetMax * 100).round()}٪', '${((o.price - r.budgetMax) / r.budgetMax * 100).round()}% over budget'), tone: Tone.warn),
              for (final m in matches) Pill('${m.$2 ? '✓' : '✗'} ${m.$1}', tone: m.$2 ? Tone.teal : Tone.mute),
            ]),
            const SizedBox(height: 8),
            Text(o.title, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 15.5)),
            const SizedBox(height: 4),
            Text('${L(st.destination(o.destId)?.name ?? o.destId)} · ${fmtDS(o.start)} – ${fmtD(o.end)}', style: const TextStyle(color: C.muted, fontSize: 13)),
            Text('${o.stay.isNotEmpty ? o.stay : L(stays[o.stayLevel] ?? stays['any'])} · ${o.transport.isNotEmpty ? o.transport : L(transports[o.transportType] ?? '')}', style: const TextStyle(color: C.muted, fontSize: 13)),
            if (o.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(o.notes)),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(tr('البرنامج والخدمات', 'Programme & services'), style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w600, fontSize: 14)),
              children: [
                for (final p in o.program)
                  ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Text('${tr('اليوم', 'Day')} ${p['day']}', style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w700)), title: Text(L(p['title'])), subtitle: L(p['text']).isEmpty ? null : Text(L(p['text']))),
                for (final x in o.included) Row(children: [const Icon(Icons.check, size: 16, color: C.ok), const SizedBox(width: 6), Expanded(child: Text(L(x)))]),
                for (final x in o.excluded) Row(children: [const Icon(Icons.close, size: 16, color: C.bad), const SizedBox(width: 6), Expanded(child: Text(L(x)))]),
              ],
            ),
            Text('${tr('العرض صالح حتى', 'Valid until')} ${fmtD(o.validUntil)}', style: const TextStyle(fontSize: 11.5, color: C.faint)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (canAct || payPending) BusyButton(label: payPending ? tr('أكمل الدفع', 'Complete payment') : tr('قبول وحجز', 'Accept & book'), color: C.teal700, onPressed: () => _accept(context, st, r, o)),
              if (canAct)
                OutlinedButton(
                  onPressed: () async {
                    final ok = await confirmDialog(context, title: tr('اعتذار عن العرض؟', 'Decline this offer?'), text: tr('هنبلغ ${L(c?.name)} إنك مش مهتم بالعرض ده. الشركة تقدر تبعتلك عرض معدّل طول ما الطلب مفتوح.', 'We’ll tell ${L(c?.name)} you’re not interested. They can send a revised offer while the request is open.'), ok: tr('اعتذار', 'Decline'), danger: true);
                    if (ok == false) return;
                    try {
                      await st.act(() => st.repo.declineOffer(o.id));
                      if (context.mounted) toast(context, tr('تم الاعتذار عن العرض.', 'Offer declined.'));
                    } catch (e) {
                      if (context.mounted) toast(context, e.toString(), bad: true);
                    }
                  },
                  child: Text(tr('اعتذار', 'Decline')),
                ),
              OutlinedButton.icon(onPressed: () => setState(() => chat = !chat), icon: const Icon(Icons.mail_outline, size: 18), label: Text('${tr('رسائل', 'Messages')}${msgs.isNotEmpty ? ' (${msgs.length})' : ''}')),
            ]),
            if (chat) Padding(padding: const EdgeInsets.only(top: 12), child: ChatThread(r: r, companyId: o.companyId)),
          ]),
        ),
      ),
    );
  }

  Future<void> _accept(BuildContext context, AppState st, TripRequest r, Offer o) async {
    if (o.status == 'sent') {
      final ok = await confirmDialog(context,
          title: tr('قبول العرض والحجز', 'Accept and book'),
          text: tr('هتقبل عرض ${L(st.company(o.companyId)?.name)}: ${money(o.price)} للفرد × ${r.pax} = ${money(o.total)}. بعدها هتكتب بيانات المسافرين وتدفع. العروض التانية بتتقفل بعد ما الدفع يتم.',
              'You’re accepting ${L(st.company(o.companyId)?.name)}: ${money(o.price)} per person × ${r.pax} = ${money(o.total)}. Next you’ll enter traveller details and pay. Other offers close once payment completes.'),
          ok: tr('قبول ومتابعة الدفع', 'Accept & pay'));
      if (ok == false) return;
    }
    final res = await st.act(() => st.repo.acceptOffer(o.id));
    if (!context.mounted) return;
    final pending = st.bookings.where((b) => b.requestId == r.id && b.holdLive).firstOrNull;
    if (pending != null) return resumeCheckout(context, pending);
    context.push('/book/${res['tripId']}?dep=${res['depId']}&n=${res['n']}');
  }
}

class ChatThread extends StatefulWidget {
  final TripRequest r;
  final String companyId;
  const ChatThread({super.key, required this.r, required this.companyId});
  @override
  State<ChatThread> createState() => _ChatThreadState();
}

class _ChatThreadState extends State<ChatThread> {
  final ctl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final msgs = st.requestMessages(widget.r.id, widget.companyId);
    final open = widget.r.status == 'open' || widget.r.status == 'accepted';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (msgs.isEmpty) Text(tr('لسه مفيش رسائل. اسأل الشركة عن أي تفصيلة.', 'No messages yet. Ask the company anything.'), style: const TextStyle(color: C.muted, fontSize: 13)),
      for (final m in msgs)
        Align(
          alignment: m.sender == 'customer' ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 300),
            decoration: BoxDecoration(color: m.sender == 'customer' ? C.teal50 : C.cream, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.text), Text(ago(m.createdAt), style: const TextStyle(fontSize: 10.5, color: C.faint))]),
          ),
        ),
      if (open) ...[
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: ctl, maxLength: 1000, minLines: 1, maxLines: 3, decoration: InputDecoration(hintText: tr('اكتب رسالتك…', 'Write a message…'), counterText: ''))),
          const SizedBox(width: 6),
          IconButton.filled(
            onPressed: () async {
              final t = ctl.text.trim();
              if (t.isEmpty) return;
              try {
                await st.act(() => st.repo.sendRequestMessage(widget.r.id, widget.companyId, t));
                ctl.clear();
              } catch (e) {
                if (context.mounted) toast(context, e.toString(), bad: true);
              }
            },
            icon: const Icon(Icons.send),
          ),
        ]),
      ],
    ]);
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/art.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../widgets/common.dart';
import 'trip_screen.dart';

/// Egyptian mobile check (normPhone() in src/4-store.js).
bool validPhone(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  return RegExp(r'^(0|20|0020)?1[0125]\d{8}$').hasMatch(d);
}

/// Payment methods; the server simulates them until a real gateway is connected
/// (settings.paymentMode = 'gateway' turns the simulation off, see README).
const gateways = {
  'card': ({'ar': 'بطاقة بنكية', 'en': 'Bank card'}, {'ar': 'فيزا · ماستركارد · ميزة', 'en': 'Visa, Mastercard, Meeza'}, Color(0xFF1E3F5B), 'CARD'),
  'fawry': ({'ar': 'فوري', 'en': 'Fawry'}, {'ar': 'ادفع بكود من أي منفذ فوري', 'en': 'Pay with a code at any Fawry outlet'}, Color(0xFFF6B800), 'fawry'),
  'wallet': ({'ar': 'المحافظ الإلكترونية', 'en': 'Mobile wallets'}, {'ar': 'فودافون كاش · اتصالات كاش · أورانج كاش · WE Pay', 'en': 'Vodafone Cash, Etisalat Cash, Orange Cash, WE Pay'}, Color(0xFFE60000), 'CASH'),
  'instapay': ({'ar': 'إنستاباي', 'en': 'InstaPay'}, {'ar': 'تحويل لحظي من تطبيق البنك', 'en': 'Instant transfer from your bank app'}, Color(0xFF4B2A82), 'IPN'),
};

/// Port of viewCheckout() in src/7-customer.js.
class CheckoutScreen extends StatefulWidget {
  final String tripId;
  final String? depId, bookingId;
  final int? n;
  const CheckoutScreen({super.key, required this.tripId, this.depId, this.n, this.bookingId});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _Traveller {
  final name = TextEditingController(), age = TextEditingController(), phone = TextEditingController();
  Map<String, dynamic> toJson(bool lead) => {'name': name.text.trim(), 'age': age.text.trim(), 'phone': lead ? phone.text.trim() : ''};
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  int step = 1;
  String? depId, bookingId, idem;
  late int n;
  final travellers = <_Traveller>[];
  final form1 = GlobalKey<FormState>();
  final code = TextEditingController();
  String appliedCode = '';
  bool terms = false, termsErr = false;
  String method = 'card';
  bool otpSent = false;
  String? fawryCode;
  final card = TextEditingController(), holder = TextEditingController(), exp = TextEditingController(), cvv = TextEditingController(), wPhone = TextEditingController(), otp = TextEditingController();
  final payForm = GlobalKey<FormState>();
  Timer? timer;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppState>();
    final t = st.trip(widget.tripId);
    depId = widget.depId;
    final b = widget.bookingId == null ? null : st.booking(widget.bookingId!);
    if (b != null && b.holdLive) {
      // resume a booking that is still holding its seats
      bookingId = b.id;
      depId = b.departureId;
      n = b.count;
      step = 3;
      idem = AppState.newKey('idem');
      for (final x in b.travelers) {
        travellers.add(_Traveller()
          ..name.text = '${x['name'] ?? ''}'
          ..age.text = '${x['age'] ?? ''}'
          ..phone.text = '${x['phone'] ?? ''}');
      }
    } else {
      n = t != null && st.isMyPrivate(t) ? _privSeats(st, t) : (widget.n ?? 1).clamp(1, 10);
      _resize(st);
    }
    wPhone.text = st.me?.phone ?? '';
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && step == 3) setState(() {});
    });
  }

  int _privSeats(AppState st, Trip t) => st.departures.where((d) => d.tripId == t.id).map((d) => d.seats).firstOrNull ?? 1;

  void _resize(AppState st) {
    while (travellers.length < n) {
      final x = _Traveller();
      if (travellers.isEmpty) {
        x.name.text = st.me?.name ?? '';
        x.phone.text = st.me?.phone ?? '';
      }
      travellers.add(x);
    }
    while (travellers.length > n) {
      travellers.removeLast();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> get travellerJson => [for (var k = 0; k < travellers.length; k++) travellers[k].toJson(k == 0)];

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final t = st.trip(widget.tripId);
    if (t == null || (t.status != 'active' && !st.isMyPrivate(t))) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.explore_off_outlined, title: tr('الرحلة غير متاحة', 'Trip not available')));
    }
    final dep = depId == null ? null : st.departure(depId!);
    if (dep == null) return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.event_busy, title: tr('اختر موعدًا من صفحة الرحلة', 'Pick a date on the trip page')));
    final b = bookingId == null ? null : st.booking(bookingId!);
    final q = st.priceQuote(dep, n, appliedCode, t, travellerJson);
    final steps = [tr('المسافرون', 'Travellers'), tr('المراجعة', 'Review'), tr('الدفع', 'Payment')];
    return Scaffold(
      appBar: AppBar(title: Text(tr('الحجز', 'Booking'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
        Row(children: [
          for (var k = 0; k < steps.length; k++) ...[
            CircleAvatar(radius: 13, backgroundColor: k + 1 <= step ? C.navy : C.line, child: k + 1 < step ? const Icon(Icons.check, size: 15, color: Colors.white) : Text('${k + 1}', style: TextStyle(color: k + 1 == step ? Colors.white : C.muted, fontSize: 12.5, fontWeight: FontWeight.w700))),
            const SizedBox(width: 6),
            Flexible(child: Text(steps[k], overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: k + 1 == step ? FontWeight.w800 : FontWeight.w500, color: k + 1 == step ? C.navy : C.muted, fontSize: 13))),
            if (k < steps.length - 1) const Expanded(child: Divider(indent: 6, endIndent: 6)),
          ],
        ]),
        const SizedBox(height: 14),
        _summary(st, t, dep, b, q),
        const SizedBox(height: 14),
        if (step == 1) _step1(st, t, dep),
        if (step == 2) _step2(st, t, dep, q),
        if (step == 3) _step3(st, t, b),
      ]),
    );
  }

  Widget _summary(AppState st, Trip t, Departure dep, Booking? b, Quote q) {
    final lines = b != null ? b.lines : q.lines;
    final discount = b?.discount ?? q.discount, total = b?.total ?? q.total;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: 110, width: double.infinity, child: ArtImage(t.images.first)),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(L(t.title), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 15.5)),
            const SizedBox(height: 4),
            Row(children: [CoLogo(st.company(t.companyId), size: 20), const SizedBox(width: 6), Text(L(st.company(t.companyId)?.name), style: const TextStyle(color: C.muted, fontSize: 13))]),
            const Divider(height: 20),
            Kv(tr('السفر', 'Departs'), fmtDL(dep.start)),
            Kv(tr('العودة', 'Returns'), fmtD(dep.end)),
            Kv(tr('المسافرون', 'Travellers'), '$n'),
            if (lines.isNotEmpty) ...linesSummary(lines),
            if (discount > 0) Kv('${tr('خصم', 'Discount')} ${b != null ? b.promo : (q.campaign != null ? L(q.campaign!.title) : appliedCode.toUpperCase())}', '− ${money(discount)}', color: C.ok),
            Kv(tr('الإجمالي', 'Total'), money(total), bold: true),
            if (b != null && b.status == 'pending_payment') ...[
              const SizedBox(height: 8),
              Callout(icon: Icons.timer_outlined, tone: Tone.warn, child: Text('${tr('المقاعد محجوزة لك لمدة', 'Seats held for')} ${_left(b.holdUntil)}', style: const TextStyle(fontWeight: FontWeight.w700))),
            ],
          ]),
        ),
      ]),
    );
  }

  String _left(String? until) {
    final ms = until == null ? 0 : DateTime.parse(until).difference(DateTime.now()).inSeconds;
    if (ms <= 0) return '00:00';
    return '${(ms ~/ 60).toString().padLeft(2, '0')}:${(ms % 60).toString().padLeft(2, '0')}';
  }

  // ---------- step 1: who's travelling ----------
  Widget _step1(AppState st, Trip t, Departure dep) {
    final deps = st.upcomingDeps(t.id), si = st.seatInfo(dep), priv = st.isMyPrivate(t);
    return Form(
      key: form1,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('مين اللي مسافر؟', 'Who’s travelling?'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19)),
        const SizedBox(height: 4),
        Text(tr('الأسماء زي البطاقة أو جواز السفر. بيانات المسافر الأول هي اللي هنتواصل عليها.', 'Names as on ID or passport. We’ll contact the first traveller.'), style: const TextStyle(color: C.muted, fontSize: 13)),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: deps.any((d) => d.id == depId) ? depId : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('الموعد', 'Date')),
          items: [
            for (final d in deps)
              DropdownMenuItem(
                value: d.id,
                enabled: st.seatInfo(d).remaining > 0,
                child: Text('${fmtDS(d.start)} · ${money(d.price)} · ${st.seatInfo(d).remaining > 0 ? tr('${st.seatInfo(d).remaining} متاح', '${st.seatInfo(d).remaining} left') : tr('مكتمل', 'full')}'),
              ),
          ],
          onChanged: (v) => setState(() {
            depId = v;
            final r = st.seatInfo(st.departure(v!)!).remaining;
            if (n > r) n = max(1, r);
            _resize(st);
          }),
        ),
        if (!priv) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(tr('عدد المسافرين', 'Travellers'), style: const TextStyle(fontWeight: FontWeight.w700))),
            IconButton.outlined(onPressed: n <= 1 ? null : () => setState(() { n--; _resize(st); }), icon: const Icon(Icons.remove)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('$n', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            IconButton.outlined(onPressed: n >= min(10, si.remaining) ? null : () => setState(() { n++; _resize(st); }), icon: const Icon(Icons.add)),
          ]),
        ],
        const SizedBox(height: 10),
        for (var k = 0; k < travellers.length; k++)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k == 0 ? tr('المسافر الأساسي', 'Lead traveller') : tr('مسافر ${k + 1}', 'Traveller ${k + 1}'), style: const TextStyle(fontWeight: FontWeight.w700, color: C.teal700)),
                const SizedBox(height: 10),
                TextFormField(
                  controller: travellers[k].name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(labelText: tr('الاسم بالكامل', 'Full name')),
                  validator: (v) => (v ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length >= 2 ? null : tr('الاسم الأول واسم العائلة على الأقل.', 'First and last name at least.'),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  SizedBox(
                    width: 110,
                    child: TextFormField(
                      controller: travellers[k].age,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(labelText: tr('السن', 'Age')),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final a = int.tryParse(v ?? '');
                        return a != null && a >= 0 && a <= 100 ? null : tr('سن غير صحيح.', 'Invalid age.');
                      },
                    ),
                  ),
                  if (k == 0) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: travellers[0].phone,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(labelText: tr('الموبايل', 'Mobile')),
                        validator: (v) => validPhone(v ?? '') ? null : tr('رقم الموبايل غير صحيح.', 'Invalid phone number.'),
                      ),
                    ),
                  ],
                ]),
              ]),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: () {
              if (form1.currentState!.validate()) setState(() => step = 2);
            },
            child: Text(tr('متابعة للمراجعة', 'Continue to review')),
          ),
        ),
      ]),
    );
  }

  // ---------- step 2: review, promo code, terms → hold the seats ----------
  Widget _step2(AppState st, Trip t, Departure dep, Quote q) {
    String hint;
    if (q.campaign != null && appliedCode.isNotEmpty && q.codeOffer != null) {
      hint = tr('عرض "${L(q.campaign!.title)}" (${q.campaign!.percent}٪) أكبر من الكود، فطبقنا العرض. الخصومات مش بتتجمع.', 'The “${L(q.campaign!.title)}” offer (${q.campaign!.percent}%) beats the code, so we applied it. Discounts don’t stack.');
    } else if (q.campaign != null) {
      hint = tr('عرض "${L(q.campaign!.title)}" متطبق تلقائيًا (${q.campaign!.percent}٪). الكود هيتطبق بس لو خصمه أكبر.', '“${L(q.campaign!.title)}” is applied automatically (${q.campaign!.percent}%). A code only applies if it’s bigger.');
    } else if (appliedCode.isNotEmpty) {
      hint = q.code != null ? tr('تم تطبيق خصم ${q.code!.percent}٪', '${q.code!.percent}% off applied') : tr('الكود غير صالح لهذه الرحلة.', 'This code isn’t valid for this trip.');
    } else {
      hint = tr('عندك كود خصم؟ اكتبه هنا.', 'Have a promo code? Enter it here.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('راجع حجزك', 'Review your booking'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19)),
      const SizedBox(height: 10),
      Card(
        child: Column(children: [
          for (var k = 0; k < q.lines.length; k++)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 13, backgroundColor: C.teal50, child: Text('${k + 1}', style: const TextStyle(fontSize: 12, color: C.teal700))),
              title: Text('${q.lines[k]['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${q.lines[k]['age']} ${tr('سنة', 'yrs')} · ${q.lines[k]['kind'] == 'child' ? '${tr('طفل', 'Child')} ${bandLabelStr(q.lines[k]['band'] as String?)}' : tr('بالغ', 'Adult')}'),
              trailing: Text((q.lines[k]['price'] as num) > 0 ? money(q.lines[k]['price'] as num) : tr('مجانًا', 'Free'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ]),
      ),
      TextButton(onPressed: () => setState(() => step = 1), child: Text(tr('تعديل البيانات', 'Edit details'))),
      Row(children: [
        Expanded(child: TextField(controller: code, textDirection: TextDirection.ltr, textCapitalization: TextCapitalization.characters, decoration: InputDecoration(labelText: tr('كود خصم (اختياري)', 'Promo code (optional)')))),
        const SizedBox(width: 8),
        OutlinedButton(onPressed: () => setState(() => appliedCode = code.text.trim()), child: Text(tr('تطبيق', 'Apply'))),
      ]),
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(hint, style: const TextStyle(fontSize: 12.5, color: C.muted))),
      const SizedBox(height: 14),
      Callout(icon: Icons.info_outline, child: Text('${tr('سياسة الإلغاء:', 'Cancellation policy:')} ${L(t.policy)}')),
      const SizedBox(height: 8),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: terms,
        onChanged: (v) => setState(() { terms = v == true; termsErr = false; }),
        title: Text(tr('قرأت وأوافق على الشروط والأحكام وسياسة الإلغاء الخاصة بالرحلة.', 'I have read and accept the terms & conditions and this trip’s cancellation policy.'), style: const TextStyle(fontSize: 13.5)),
        subtitle: termsErr ? Text(tr('لازم توافق على الشروط علشان تكمل.', 'You must accept the terms to continue.'), style: const TextStyle(color: C.bad)) : null,
      ),
      TextButton(onPressed: () => context.push('/page/terms'), child: Text(tr('اقرأ الشروط والأحكام', 'Read the terms & conditions'))),
      const SizedBox(height: 6),
      Row(children: [
        OutlinedButton(onPressed: () => setState(() => step = 1), child: Text(tr('رجوع', 'Back'))),
        const SizedBox(width: 10),
        Expanded(
          child: BusyButton(
            label: tr('متابعة للدفع', 'Continue to payment'),
            onPressed: () async {
              if (!terms) {
                setState(() => termsErr = true);
                return;
              }
              try {
                final b = await st.act(() => st.repo.createBooking(depId!, travellerJson, appliedCode));
                setState(() {
                  bookingId = '${b['id']}';
                  idem = AppState.newKey('idem');
                  step = 3;
                });
              } on AppError catch (e) {
                if (e.code == 'DUPLICATE' && mounted) {
                  final ex = st.bookings.where((x) => x.departureId == depId && (x.status == 'confirmed' || x.holdLive)).firstOrNull;
                  toast(context, e.message, bad: true);
                  if (ex != null) context.pushReplacement('/me/booking/${ex.ref}');
                  return;
                }
                rethrow;
              }
            },
          ),
        ),
      ]),
    ]);
  }

  // ---------- step 3: pay ----------
  Widget _step3(AppState st, Trip t, Booking? b) {
    if (b == null || b.status != 'pending_payment' || !b.holdLive) {
      return EmptyState(
        icon: Icons.timer_off_outlined,
        title: tr('انتهت مهلة حجز المقاعد', 'Your seat hold expired'),
        text: tr('المقاعد رجعت متاحة لغيرك. تقدر تبدأ الحجز من جديد لو لسه فيه أماكن.', 'The seats were released. Start again if seats are still available.'),
        action: FilledButton(onPressed: () => context.pushReplacement('/trip/${t.id}'), child: Text(tr('ابدأ الحجز من جديد', 'Start again'))),
      );
    }
    final failed = st.payments.where((p) => p.bookingId == b.id && p.status == 'failed').lastOrNull;
    final payLabel = method == 'fawry'
        ? (fawryCode != null ? tr('تم الدفع في فوري', 'I paid at Fawry') : tr('اطلع كود فوري', 'Get Fawry code'))
        : method == 'wallet'
            ? (otpSent ? tr('ادفع ${money(b.total)}', 'Pay ${money(b.total)}') : tr('ابعت كود التأكيد', 'Send confirmation code'))
            : method == 'instapay'
                ? tr('حوّلت المبلغ', 'I’ve sent it')
                : tr('ادفع ${money(b.total)}', 'Pay ${money(b.total)}');
    return Form(
      key: payForm,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr('اختر طريقة الدفع', 'Choose how to pay'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 19))),
          const Icon(Icons.lock_outline, size: 16, color: C.muted),
          Text(' ${b.ref}', textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
        ]),
        if (failed != null) ...[
          const SizedBox(height: 10),
          Callout(icon: Icons.warning_amber_rounded, tone: Tone.bad, child: Text('${tr('فشلت عملية الدفع السابقة.', 'The last payment attempt failed.')} ${L(failed.failReason)} ${tr('لم يتم خصم أي مبلغ.', 'Nothing was charged.')}')),
        ],
        const SizedBox(height: 10),
        for (final e in gateways.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: method == e.key ? C.teal700 : C.line, width: method == e.key ? 2 : 1)),
            child: RadioListTile<String>(
              value: e.key,
              groupValue: method,
              onChanged: (v) => setState(() { method = v!; otpSent = false; fawryCode = null; }),
              title: Text(L(e.value.$1), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
              subtitle: Text(L(e.value.$2), style: const TextStyle(fontSize: 12)),
              secondary: Container(
                width: 52, height: 34, alignment: Alignment.center,
                decoration: BoxDecoration(color: e.value.$3, borderRadius: BorderRadius.circular(8)),
                child: Text(e.value.$4, style: TextStyle(color: e.key == 'fawry' ? C.navy : Colors.white, fontWeight: FontWeight.w900, fontSize: 11)),
              ),
            ),
          ),
        const SizedBox(height: 6),
        _methodForm(b),
        const SizedBox(height: 14),
        BusyButton(label: payLabel, icon: Icons.lock, expand: true, color: C.teal700, onPressed: () => _pay(st, b)),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () async {
              final ok = await confirmDialog(context, title: tr('إلغاء الحجز؟', 'Cancel this booking?'), text: tr('هنفك حجز المقاعد ومش هيتم خصم أي مبلغ.', 'We’ll release the seats. Nothing will be charged.'), ok: tr('إلغاء الحجز', 'Cancel booking'), danger: true);
              if (ok == false) return;
              await st.act(() => st.repo.requestCancel(b.id, 'customer_abandoned'));
              if (!mounted) return;
              toast(context, tr('تم إلغاء الحجز وفك المقاعد.', 'Booking cancelled and seats released.'));
              context.pop();
            },
            child: Text(tr('إلغاء الحجز', 'Cancel booking'), style: const TextStyle(color: C.bad)),
          ),
        ),
      ]),
    );
  }

  Widget _methodForm(Booking b) {
    final ltr = TextDirection.ltr;
    switch (method) {
      case 'card':
        return Column(children: [
          TextFormField(
            controller: card, textDirection: ltr, keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(16), _CardFormatter()],
            decoration: InputDecoration(labelText: tr('رقم البطاقة', 'Card number'), hintText: '4242 4242 4242 4242'),
            validator: (v) => (v ?? '').replaceAll(' ', '').length == 16 ? null : tr('رقم البطاقة ١٦ رقم.', 'Card number must be 16 digits.'),
          ),
          const SizedBox(height: 10),
          TextFormField(controller: holder, textDirection: ltr, decoration: InputDecoration(labelText: tr('الاسم على البطاقة', 'Name on card')), validator: (v) => (v ?? '').trim().isEmpty ? tr('مطلوب', 'Required') : null),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextFormField(controller: exp, textDirection: ltr, decoration: InputDecoration(labelText: tr('الانتهاء', 'Expiry'), hintText: 'MM/YY'), validator: (v) => RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(v ?? '') ? null : tr('بالشكل MM/YY', 'Use MM/YY'))),
            const SizedBox(width: 10),
            Expanded(child: TextFormField(controller: cvv, textDirection: ltr, keyboardType: TextInputType.number, obscureText: true, decoration: const InputDecoration(labelText: 'CVV'), validator: (v) => RegExp(r'^\d{3,4}$').hasMatch(v ?? '') ? null : tr('٣ أو ٤ أرقام', '3 or 4 digits'))),
          ]),
          const SizedBox(height: 8),
          Text(tr('وضع تجريبي: استخدم 4242 4242 4242 4242 لعملية ناجحة، أو 4000 0000 0000 0002 لتجربة رفض البنك. لا تُدخل بيانات بطاقة حقيقية.', 'Test mode: 4242 4242 4242 4242 succeeds, 4000 0000 0000 0002 is declined. Never enter a real card.'), style: const TextStyle(fontSize: 12, color: C.muted)),
        ]);
      case 'wallet':
        return Column(children: [
          TextFormField(controller: wPhone, textDirection: ltr, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('رقم المحفظة', 'Wallet number')), validator: (v) => validPhone(v ?? '') ? null : tr('رقم الموبايل غير صحيح.', 'Invalid phone number.')),
          if (otpSent) ...[
            const SizedBox(height: 10),
            TextFormField(controller: otp, textDirection: ltr, keyboardType: TextInputType.number, maxLength: 6, decoration: InputDecoration(labelText: tr('كود التأكيد المرسل بالرسالة', 'Code sent by SMS'), helperText: tr('وضع تجريبي: الكود هو 123456', 'Test mode: the code is 123456')), validator: (v) => (v ?? '').isEmpty ? tr('مطلوب', 'Required') : null),
          ],
        ]);
      case 'fawry':
        return Column(children: [
          Callout(icon: Icons.info_outline, child: Text(tr('هيطلعلك كود دفع. ادفع بيه في أي منفذ فوري أو من تطبيق myFawry قبل انتهاء المهلة.', 'You’ll get a payment code. Pay it at any Fawry outlet or in the myFawry app before the hold ends.'))),
          if (fawryCode != null)
            Card(
              margin: const EdgeInsets.only(top: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(tr('كود فوري', 'Fawry reference'), style: const TextStyle(color: C.muted)),
                  SelectableText(fawryCode!, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: C.navy, letterSpacing: 2)),
                  Text(tr('وضع تجريبي: اضغط "تم الدفع في فوري" لمحاكاة الدفع.', 'Test mode: press “I paid at Fawry” to simulate payment.'), style: const TextStyle(fontSize: 12, color: C.muted), textAlign: TextAlign.center),
                ]),
              ),
            ),
        ]);
      default:
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Kv(tr('حوّل على عنوان الدفع', 'Send to payment address'), 'rehlati@instapay'),
              Kv(tr('المبلغ', 'Amount'), money(b.total)),
              Kv(tr('اكتب في الملاحظات', 'Put in the note'), b.ref),
              const SizedBox(height: 6),
              Text(tr('وضع تجريبي: اضغط "حوّلت المبلغ" لمحاكاة وصول التحويل.', 'Test mode: press “I’ve sent it” to simulate the transfer arriving.'), style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
        );
    }
  }

  Future<void> _pay(AppState st, Booking b) async {
    var details = <String, dynamic>{};
    if (method == 'card') {
      if (!payForm.currentState!.validate()) return;
      details = {'card': card.text.replaceAll(' ', '')};
    }
    if (method == 'wallet') {
      if (!payForm.currentState!.validate()) return;
      if (!otpSent) {
        await Future.delayed(const Duration(milliseconds: 700));
        setState(() => otpSent = true);
        if (mounted) toast(context, tr('تم إرسال كود التأكيد على رقم المحفظة.', 'Confirmation code sent to the wallet number.'));
        return;
      }
      details = {'phone': wPhone.text.trim(), 'otp': otp.text.trim()};
    }
    if (method == 'fawry' && fawryCode == null) {
      await Future.delayed(const Duration(milliseconds: 600));
      final c = (100000000 + Random.secure().nextInt(900000000)).toString();
      setState(() => fawryCode = '${c.substring(0, 3)} ${c.substring(3, 6)} ${c.substring(6)}');
      return;
    }
    try {
      final res = await st.act(() => st.repo.payBooking(b.id, method, idem!, details));
      if (res['failed'] == true) {
        setState(() {
          idem = AppState.newKey('idem');
          otpSent = false;
        });
        if (mounted) toast(context, L((res['payment'] as Map?)?['data']?['failReason'] ?? (res['payment'] as Map?)?['failReason']), bad: true);
        return;
      }
      if (!mounted) return;
      toast(context, tr('تم الدفع وتأكيد الحجز.', 'Payment complete — booking confirmed.'));
      context.pushReplacement('/me/booking/${b.ref}?new=1');
    } on AppError catch (e) {
      if (e.code == 'EXPIRED') setState(() {});
      rethrow;
    }
  }
}

/// "2 adults × 8,000 · Child 2–5 yrs × 1 = 4,000" rows (linesSummary() in src/7-customer.js).
List<Widget> linesSummary(List<Map<String, dynamic>> lines) {
  final groups = <String, ({Map<String, dynamic> x, int n})>{};
  for (final x in lines) {
    final k = x['kind'] == 'child' ? 'c${x['band']}:${x['price']}' : 'a:${x['price']}';
    groups[k] = (x: x, n: (groups[k]?.n ?? 0) + 1);
  }
  return groups.values.map((g) {
    final price = g.x['price'] as num? ?? 0;
    final lbl = g.x['kind'] == 'child' ? '${tr('طفل', 'Child')} (${bandLabelStr(g.x['band'] as String?)})' : tr('بالغ', 'Adult');
    return Kv('$lbl · ${price > 0 ? money(price) : tr('مجانًا', 'free')} × ${g.n}', money(price * g.n));
  }).toList();
}

class _CardFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = newValue.text.replaceAll(' ', '');
    final b = StringBuffer();
    for (var k = 0; k < d.length; k++) {
      if (k > 0 && k % 4 == 0) b.write(' ');
      b.write(d[k]);
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}

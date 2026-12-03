import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/art.dart';
import '../core/config.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../router.dart';
import '../widgets/common.dart';
import '../widgets/trip_card.dart';
import 'auth_screens.dart' show PasswordField;
import 'booking_screens.dart';
import 'checkout_screen.dart' show validPhone;

/// Customer overview (viewMe() in src/7-customer.js) plus the account menu.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    if (st.me == null) return const Scaffold(); // signed out: the router is moving to the login page
    final me = st.me!;
    final up =st.bookings.where((b) => b.status == 'confirmed').toList()
      ..sort((a, b) => (st.departure(a.departureId)?.start ?? '').compareTo(st.departure(b.departureId)?.start ?? ''));
    final done = st.bookings.where((b) => b.status == 'completed').toList();
    final toReview = done.where((b) => !st.reviews.any((r) => r.bookingId == b.id)).toList();
    final pend = st.bookings.where((b) => b.holdLive).toList();
    final spent = st.bookings.where((b) => b.paymentStatus == 'paid' || b.paymentStatus == 'partially_refunded').fold<num>(0, (a, b) => a + b.retained);
    final soon = up.where((b) {
      final d = st.departure(b.departureId);
      return d != null && (d.start == iso(today) || d.start == iso(today.add(const Duration(days: 1))));
    }).toList();
    final next = up.isNotEmpty ? up.first : null;

    Widget kpi(String l, String v, IconData i) => Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(i, color: C.teal700, size: 20),
                const SizedBox(height: 6),
                Text(v, style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 18)),
                Text(l, style: const TextStyle(fontSize: 11.5, color: C.muted)),
              ]),
            ),
          ),
        );
    Widget item(IconData i, String l, String path, [int badge = 0]) => ListTile(
          leading: Icon(i, color: C.teal700),
          title: Text(l),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (badge > 0) Pill('$badge', tone: Tone.warn), Icon(Lang.ar ? Icons.chevron_left : Icons.chevron_right, color: C.faint)]),
          onTap: () => context.push(path),
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr('أهلًا ${me.firstName}', 'Hi ${me.firstName}'))),
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
          for (final b in soon) Padding(padding: const EdgeInsets.only(bottom: 12), child: ReminderCard(b)),
          for (final b in pend)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Callout(
                icon: Icons.timer_outlined,
                tone: Tone.warn,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${tr('عندك حجز في انتظار الدفع', 'You have a booking awaiting payment')}: ${L(st.trip(b.tripId)?.title)} — ${tr('المقاعد محجوزة لحد', 'seats held until')} ${fmtDT(b.holdUntil)}'),
                  TextButton(onPressed: () => resumeCheckout(context, b), child: Text(tr('أكمل الدفع', 'Complete payment'))),
                ]),
              ),
            ),
          Row(children: [
            kpi(tr('رحلات قادمة', 'Upcoming'), '${up.length}', Icons.event),
            const SizedBox(width: 8),
            kpi(tr('مكتملة', 'Completed'), '${done.length}', Icons.check_circle_outline),
            const SizedBox(width: 8),
            kpi(tr('إجمالي المدفوع', 'Total paid'), fmtN(spent), Icons.account_balance_wallet_outlined),
          ]),
          const SizedBox(height: 12),
          if (next != null) _nextTrip(context, st, next) else Card(child: EmptyState(icon: Icons.explore_outlined, title: tr('مفيش رحلات قادمة', 'No upcoming trips'), text: tr('اختار وجهتك الجاية واحجز في دقايق.', 'Pick your next destination and book in minutes.'), action: FilledButton(onPressed: () => context.go('/trips'), child: Text(tr('تصفح الرحلات', 'Browse trips'))))),
          const SizedBox(height: 12),
          Material(
            color: C.navy,
            borderRadius: BorderRadius.circular(16),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              leading: const Icon(Icons.explore_outlined, color: C.sand),
              title: Text(tr('خطط رحلتك بنفسك', 'Plan your own trip'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: Text(st.openRequests.isEmpty ? tr('اكتب طلبك والشركات تبعتلك عروض.', 'Describe it and operators send you offers.') : tr('عندك ${st.openRequests.length} طلب مفتوح', 'You have ${st.openRequests.length} open request(s)'), style: const TextStyle(color: Color(0xFFC7D5E2))),
              trailing: const Icon(Icons.add_circle_outline, color: Colors.white),
              onTap: () => context.push(st.openRequests.isEmpty ? '/plan' : '/me/requests'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              item(Icons.confirmation_number_outlined, tr('حجوزاتي', 'My bookings'), '/me/bookings'),
              item(Icons.explore_outlined, tr('رحلاتي المخصصة', 'My custom trips'), '/me/requests', st.requests.where((r) => r.receiving).length),
              item(Icons.favorite_border, tr('المفضلة', 'Saved trips'), '/me/favorites'),
              item(Icons.star_outline, tr('تقييماتي', 'My reviews'), '/me/reviews', toReview.length),
              item(Icons.notifications_none, tr('الإشعارات', 'Notifications'), '/me/notifications', st.unread),
              item(Icons.person_outline, tr('بياناتي', 'My details'), '/me/profile'),
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(children: [
              ListTile(leading: const Icon(Icons.language, color: C.teal700), title: Text(Lang.ar ? 'English' : 'العربية'), onTap: st.toggleLang),
              item(Icons.local_offer_outlined, tr('العروض', 'Offers'), '/offers'),
              item(Icons.compare_arrows, tr('قارن الرحلات', 'Compare trips'), '/compare'),
              item(Icons.help_outline, tr('الأسئلة الشائعة', 'FAQ'), '/page/faq'),
              item(Icons.support_agent, tr('تواصل معنا', 'Contact us'), '/page/contact'),
              ListTile(
                leading: const Icon(Icons.logout, color: C.bad),
                title: Text(tr('تسجيل الخروج', 'Log out'), style: const TextStyle(color: C.bad)),
                onTap: () async {
                  await st.logout();
                  if (context.mounted) {
                    toast(context, tr('تم تسجيل الخروج.', 'Logged out.'));
                    context.go('/');
                  }
                },
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Center(child: Text(AppConfig.supportEmail, style: const TextStyle(color: C.faint, fontSize: 12))),
        ]),
      ),
    );
  }

  Widget _nextTrip(BuildContext context, AppState st, Booking b) {
    final t = st.trip(b.tripId), d = st.departure(b.departureId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/me/booking/${b.ref}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: 130, width: double.infinity, child: ArtImage(t?.images.first)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('رحلتك الجاية', 'Your next trip'), style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(L(t?.title), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 16)),
              const SizedBox(height: 6),
              Text('${fmtDL(d?.start)} · ${tr('${b.count} مسافر', '${b.count} travellers')}', style: const TextStyle(color: C.muted)),
              const SizedBox(height: 8),
              if (d != null) Pill(tr('باقي ${daysBetween(today, d.start)} يوم على السفر', '${daysBetween(today, d.start)} days to go'), tone: Tone.ok),
            ]),
          ),
        ]),
      ),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final list = st.notifications;
    return Scaffold(
      appBar: AppBar(title: Text(tr('الإشعارات', 'Notifications')), actions: [
        if (st.unread > 0)
          TextButton(
            onPressed: () async {
              await st.markRead(list.where((n) => !n.read).map((n) => n.id).toList());
              if (context.mounted) toast(context, tr('تم تعليم الكل كمقروء.', 'All marked as read.'));
            },
            child: Text(tr('تعليم الكل كمقروء', 'Mark all read')),
          ),
      ]),
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: list.isEmpty
            ? ListView(children: [EmptyState(icon: Icons.notifications_none, title: tr('لا توجد إشعارات', 'No notifications'), text: tr('هنبلغك هنا بأي جديد في حجوزاتك.', 'Updates about your bookings will appear here.'))])
            : ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, k) {
                  final n = list[k];
                  return ListTile(
                    tileColor: n.read ? null : C.teal50.withValues(alpha: .6),
                    leading: CircleAvatar(backgroundColor: n.read ? C.line : C.teal50, child: Icon(Icons.notifications, color: n.read ? C.faint : C.teal700, size: 20)),
                    title: Text(L(n.title), style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800, color: C.navy)),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(L(n.body)), Text(ago(n.createdAt), style: const TextStyle(fontSize: 11.5, color: C.faint))]),
                    onTap: () {
                      if (!n.read) st.markRead([n.id]).catchError((_) {});
                      openAppLink(context, n.link);
                    },
                  );
                },
              ),
      ),
    );
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final trips = (st.me?.favorites ?? []).map(st.trip).whereType<Trip>().where((t) => st.publicTrips.contains(t)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('المفضلة', 'Saved trips'))),
      body: trips.isEmpty
          ? EmptyState(icon: Icons.favorite_border, title: tr('مفيش رحلات محفوظة', 'No saved trips'), text: tr('اضغط على القلب في أي رحلة علشان تحفظها هنا.', 'Tap the heart on any trip to save it here.'), action: FilledButton(onPressed: () => context.go('/trips'), child: Text(tr('تصفح الرحلات', 'Browse trips'))))
          : ListView.separated(padding: const EdgeInsets.all(16), itemCount: trips.length, separatorBuilder: (_, __) => const SizedBox(height: 14), itemBuilder: (_, k) => TripCard(trips[k])),
    );
  }
}

class MyReviewsScreen extends StatelessWidget {
  const MyReviewsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final done = st.bookings.where((b) => b.status == 'completed').toList();
    final pending = done.where((b) => !st.reviews.any((r) => r.bookingId == b.id)).toList();
    final mine = st.reviews.where((r) => st.bookings.any((b) => b.id == r.bookingId)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('تقييماتي', 'My reviews'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (pending.isNotEmpty) ...[
          Text(tr('بانتظار تقييمك', 'Awaiting your review'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final b in pending)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(L(st.trip(b.tripId)?.title), maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text(fmtD(st.departure(b.departureId)?.start)),
                trailing: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.sand, foregroundColor: C.navy900), onPressed: () => showReviewSheet(context, b), child: Text(tr('قيّم', 'Review'))),
              ),
            ),
          const SizedBox(height: 16),
        ],
        if (mine.isEmpty && pending.isEmpty) EmptyState(icon: Icons.star_outline, title: tr('لا توجد تقييمات بعد', 'No reviews yet'), text: tr('التقييم بيكون متاح بعد انتهاء الرحلة.', 'You can review a trip after it ends.')),
        for (final r in mine)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(L(st.trip(r.tripId)?.title), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy))), Stars(r.rating('overall'))]),
                const SizedBox(height: 6),
                Text(r.text),
                if (r.replyText.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Callout(icon: Icons.reply, child: Text(r.replyText))),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final f1 = GlobalKey<FormState>(), f2 = GlobalKey<FormState>();
  late final AppState st = context.read<AppState>();
  late final name = TextEditingController(text: st.me?.name), phone = TextEditingController(text: st.me?.phone), city = TextEditingController(text: st.me?.city);
  final oldPw = TextEditingController(), newPw = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AppState>().me;
    if (me == null) return const Scaffold();
    final viaPhone = me.via == 'phone';
    return Scaffold(
      appBar: AppBar(title: Text(tr('بياناتي', 'My details'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: f1,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('البيانات الشخصية', 'Personal details'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextFormField(controller: name, decoration: InputDecoration(labelText: tr('الاسم بالكامل', 'Full name')), validator: (v) => (v ?? '').trim().length >= 3 ? null : tr('اكتب اسمك بالكامل.', 'Enter your full name.')),
                const SizedBox(height: 10),
                TextFormField(
                  controller: phone,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: tr('رقم الموبايل', 'Mobile number'), helperText: viaPhone ? tr('رقم الدخول مش بيتغير من هنا.', 'Your login number doesn’t change here.') : null),
                  validator: (v) => (v ?? '').trim().isEmpty ? (viaPhone ? tr('مطلوب', 'Required') : null) : (validPhone(v!) ? null : tr('رقم الموبايل غير صحيح.', 'Invalid phone number.')),
                ),
                const SizedBox(height: 10),
                TextFormField(controller: city, decoration: InputDecoration(labelText: tr('المدينة', 'City'))),
                const SizedBox(height: 10),
                InputDecorator(decoration: InputDecoration(labelText: tr('البريد الإلكتروني', 'Email')), child: Text(me.email, textDirection: TextDirection.ltr)),
                const SizedBox(height: 14),
                BusyButton(
                  label: tr('حفظ', 'Save'),
                  onPressed: () async {
                    if (!f1.currentState!.validate()) return;
                    await st.act(() => st.repo.updateProfile({'name': name.text.trim(), 'phone': phone.text.trim(), 'city': city.text.trim()}));
                    if (context.mounted) toast(context, tr('تم حفظ بياناتك.', 'Your details were saved.'));
                  },
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: f2,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('تغيير كلمة المرور', 'Change password'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                PasswordField(controller: oldPw, label: tr('كلمة المرور الحالية', 'Current password'), validator: (v) => (v ?? '').isEmpty ? tr('مطلوب', 'Required') : null),
                const SizedBox(height: 10),
                PasswordField(controller: newPw, label: tr('كلمة المرور الجديدة', 'New password'), hint: tr('٨ أحرف على الأقل', 'At least 8 characters'), validator: (v) => (v ?? '').length >= 8 ? null : tr('كلمة المرور ٨ أحرف على الأقل.', 'Password must be at least 8 characters.')),
                const SizedBox(height: 14),
                BusyButton(
                  label: tr('تغيير كلمة المرور', 'Change password'),
                  outlined: true,
                  onPressed: () async {
                    if (!f2.currentState!.validate()) return;
                    await st.repo.changePassword(me.email, oldPw.text, newPw.text);
                    oldPw.clear();
                    newPw.clear();
                    if (context.mounted) toast(context, tr('تم تغيير كلمة المرور.', 'Password changed.'));
                  },
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

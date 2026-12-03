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

/// Port of viewHome() in src/6-public.js (plus homeOffers / homePlanBand).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? dest;
  DateTimeRange? dates;

  void _search() {
    final q = <String, String>{if (dest != null) 'dest': dest!, if (dates != null) 'date': iso(dates!.start), if (dates != null) 'to': iso(dates!.end)};
    context.go(Uri(path: '/trips', queryParameters: q.isEmpty ? null : q).toString());
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final trips = st.publicTrips;
    final featuredIds = list<String>(st.settings['featuredTrips']);
    final popular = [...trips]..sort((a, b) => st.tripStats(b).popularity.compareTo(st.tripStats(a).popularity));
    final latest = [...trips]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final dests = st.destinations.where((d) => d.featured).toList();
    final revs = st.reviews.where((r) => r.rating('overall') >= 5 && r.text.length > 40 && st.trip(r.tripId) != null).take(3).toList();
    final featured = featuredIds.map(st.trip).whereType<Trip>().where(trips.contains).toList();

    return RefreshIndicator(
      onRefresh: st.reload,
      child: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          toolbarHeight: 62,
          title: const BrandLogo(height: 38),
          actions: [
            TextButton(onPressed: st.toggleLang, child: Text(Lang.ar ? 'EN' : 'ع', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            const SizedBox(width: 6),
          ],
        ),
        SliverToBoxAdapter(child: _hero(context, st, trips.length)),
        if (st.liveCampaigns.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(tr('عروض المواسم', 'Seasonal offers'), sub: tr('خصومات اتفقنا عليها مع الشركات.', 'Discounts agreed with the operators.'), actionLabel: tr('كل العروض', 'All offers'), onAction: () => context.go('/offers'))),
          SliverToBoxAdapter(child: _campaignRail(context, st)),
        ],
        SliverToBoxAdapter(child: _planBand(context)),
        SliverToBoxAdapter(child: SectionHeader(tr('وجهات مختارة', 'Featured destinations'), sub: tr('من البحر الأحمر إلى واحات الصحراء الغربية.', 'From the Red Sea to the Western Desert oases.'), actionLabel: tr('كل الوجهات', 'All'), onAction: () => context.push('/destinations'))),
        SliverToBoxAdapter(child: _destRail(context, st, dests, trips)),
        if (featured.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(tr('رحلات مختارة', 'Featured trips'))),
          SliverToBoxAdapter(child: TripRail(featured)),
        ],
        SliverToBoxAdapter(child: SectionHeader(tr('الأكثر حجزًا', 'Most booked'), sub: tr('الرحلات اللي المسافرين اختاروها أكتر.', 'The trips travellers chose most.'), actionLabel: tr('عرض الكل', 'View all'), onAction: () => context.go('/trips?sort=popular'))),
        SliverToBoxAdapter(child: TripRail(popular.take(6).toList())),
        SliverToBoxAdapter(child: SectionHeader(tr('أُضيفت حديثًا', 'Recently added'), actionLabel: tr('عرض الكل', 'View all'), onAction: () => context.go('/trips?sort=new'))),
        SliverToBoxAdapter(child: TripRail(latest.take(6).toList())),
        SliverToBoxAdapter(child: _why(context)),
        SliverToBoxAdapter(child: SectionHeader(tr('شركات السياحة على Travel U', 'Tour operators on Travel U'), actionLabel: tr('كل الشركات', 'All operators'), onAction: () => context.push('/companies'))),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 150,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final c in st.rankedCompanies) Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: SizedBox(width: 250, child: CompanyCard(c))),
            ]),
          ),
        ),
        if (revs.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionHeader(tr('قالوا عن رحلاتهم', 'What travellers said'), sub: tr('تقييمات منشورة من حجوزات مكتملة.', 'Published reviews from completed bookings.'))),
          SliverList.list(children: [for (final r in revs) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: ReviewTile(r, showTrip: true))]),
        ],
        SliverToBoxAdapter(child: _footer(context)),
      ]),
    );
  }

  Widget _hero(BuildContext context, AppState st, int nTrips) {
    final h = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
      child: Stack(children: [
        Positioned.fill(child: Image.asset('assets/hero-800.jpg', fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ArtImage('art:nile:1'))),
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.navy900.withValues(alpha: .25), C.navy900.withValues(alpha: .82)])))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Directionality(textDirection: TextDirection.ltr, child: Text('Your Choice. Your Journey.', style: TextStyle(color: C.sand, fontWeight: FontWeight.w700, letterSpacing: .6))),
            const SizedBox(height: 8),
            Text(tr('كل رحلات مصر، من شركات موثوقة، في حجز واحد', 'Every Egyptian trip, from trusted operators, in one booking'), style: h.headlineSmall?.copyWith(color: Colors.white, height: 1.35)),
            const SizedBox(height: 8),
            Text(tr('قارن البرامج والأسعار والمواعيد بين أكثر من شركة سياحة مرخصة، واحجز مقعدك وادفع أونلاين.', 'Compare programmes, prices and dates across licensed tour operators, then book your seat and pay online.'),
                style: const TextStyle(color: Color(0xFFDCE6EE), height: 1.5)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                DropdownButtonFormField<String?>(
                  value: dest,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: tr('رايح فين؟', 'Where to?'), prefixIcon: const Icon(Icons.place_outlined)),
                  items: [DropdownMenuItem(value: null, child: Text(tr('كل الوجهات', 'All destinations'))), for (final d in st.destinations) DropdownMenuItem(value: d.id, child: Text(L(d.name)))],
                  onChanged: (v) => setState(() => dest = v),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final r = await showDateRangePicker(context: context, firstDate: today.add(const Duration(days: 1)), lastDate: today.add(const Duration(days: 540)), initialDateRange: dates);
                    if (r != null) setState(() => dates = r);
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: tr('تاريخ السفر (من – إلى)', 'Travel dates (from – to)'), prefixIcon: const Icon(Icons.event)),
                    child: Text(dates == null ? tr('أي وقت', 'Any time') : '${fmtDS(dates!.start)} – ${fmtDS(dates!.end)}'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: C.teal700), onPressed: _search, icon: const Icon(Icons.search), label: Text(tr('ابحث', 'Search')))),
              ]),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 18, runSpacing: 6, children: [
              _stat('$nTrips', tr('رحلة متاحة الآن', 'trips available now')),
              _stat('${st.approvedCompanies.length}', tr('شركات مرخصة', 'licensed operators')),
              _stat('${r1(st.overallRating)} ★', tr('من ${st.reviews.length} تقييم حقيقي', 'from ${st.reviews.length} verified reviews')),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _stat(String n, String l) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(n, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
        const SizedBox(width: 5),
        Text(l, style: const TextStyle(color: Color(0xFFC7D5E2), fontSize: 12.5)),
      ]);

  Widget _campaignRail(BuildContext context, AppState st) => SizedBox(
        height: 150,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          for (final c in st.liveCampaigns)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: SizedBox(width: 290, child: CampaignCard(c)),
            ),
        ]),
      );

  Widget _planBand(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Material(
          color: C.navy,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.push('/plan'),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                const CircleAvatar(radius: 24, backgroundColor: C.sand, child: Icon(Icons.explore_outlined, color: C.navy)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('مش لاقي اللي في دماغك؟', 'Have something specific in mind?'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(tr('خطط رحلتك بنفسك والشركات تبعتلك عروض.', 'Plan your own trip and get offers from operators.'), style: const TextStyle(color: Color(0xFFC7D5E2))),
                  ]),
                ),
                Icon(Lang.ar ? Icons.chevron_left : Icons.chevron_right, color: Colors.white),
              ]),
            ),
          ),
        ),
      );

  Widget _destRail(BuildContext context, AppState st, List<Destination> dests, List<Trip> trips) => SizedBox(
        height: 170,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: dests.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, k) => DestTile(dests[k], k, trips.where((t) => t.destId == dests[k].id).length, width: 150),
        ),
      );

  Widget _why(BuildContext context) {
    final items = [
      (Icons.verified_user_outlined, tr('شركات راجعنا ورقها', 'Operators we have vetted'), tr('مفيش شركة بتنشر رحلة قبل ما نراجع السجل التجاري وترخيص وزارة السياحة.', 'No company can publish before we review its commercial register and tourism licence.')),
      (Icons.lock_outline, tr('فلوسك محفوظة لحد ما تسافر', 'Your payment is held until you travel'), tr('الشركة بتستلم المبلغ بعد انتهاء الرحلة، ولو اتلغت بيرجعلك حسب السياسة المعلنة.', 'The operator is paid after the trip; if it’s cancelled you’re refunded under the published policy.')),
      (Icons.reviews_outlined, tr('تقييمات من ناس سافرت فعلًا', 'Reviews from people who actually went'), tr('التقييم متاح بس لصاحب حجز مكتمل، مرة واحدة لكل حجز.', 'Only a completed booking can leave a review, once.')),
      (Icons.payments_outlined, tr('ادفع بالطريقة اللي تريحك', 'Pay the way you like'), tr('بطاقة بنكية، فوري، فودافون كاش وباقي المحافظ، أو إنستاباي.', 'Bank card, Fawry, Vodafone Cash and other wallets, or InstaPay.')),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 26, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: C.navy900, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('ليه تحجز من Travel U؟', 'Why book through Travel U?'), style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white)),
        const SizedBox(height: 12),
        for (final x in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(x.$1, color: C.sand),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.$2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text(x.$3, style: const TextStyle(color: Color(0xFFC7D5E2), fontSize: 13, height: 1.45)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _footer(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 26, 16, 30),
        child: Column(children: [
          Wrap(alignment: WrapAlignment.center, children: [
            for (final p in [('faq', tr('الأسئلة الشائعة', 'FAQ')), ('about', tr('من نحن', 'About')), ('terms', tr('الشروط والأحكام', 'Terms')), ('privacy', tr('الخصوصية', 'Privacy')), ('contact', tr('تواصل معنا', 'Contact'))])
              TextButton(onPressed: () => context.push('/page/${p.$1}'), child: Text(p.$2)),
          ]),
          Text('© ${DateTime.now().year} Travel U', style: const TextStyle(color: C.faint, fontSize: 12)),
        ]),
      );
}

class DestTile extends StatelessWidget {
  final Destination d;
  final int index, count;
  final double? width;
  final String? subtitle;
  const DestTile(this.d, this.index, this.count, {super.key, this.width, this.subtitle});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            child: InkWell(
              onTap: () => context.go('/trips?dest=${d.id}'),
              child: Stack(fit: StackFit.expand, children: [
                ArtImage('art:${d.art}:${index % 3}'),
                DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: .65)]))),
                PositionedDirectional(
                  start: 12, end: 12, bottom: 10,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(L(d.name), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    Text(subtitle ?? '${L(d.region)} · ${tr('$count رحلة', '$count trips')}', style: const TextStyle(color: Color(0xFFE6EDF3), fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

class CampaignCard extends StatelessWidget {
  final Campaign c;
  const CampaignCard(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final co = st.company(c.companyId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/trips?offer=${c.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [SeasonChip(c), const Spacer(), Text('−${c.percent}٪', style: const TextStyle(color: C.bad, fontWeight: FontWeight.w900, fontSize: 20))]),
            const SizedBox(height: 8),
            Text(L(c.title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
            const Spacer(),
            Row(children: [
              CoLogo(co, size: 20),
              const SizedBox(width: 6),
              Expanded(child: Text(L(co?.name), style: const TextStyle(fontSize: 12.5, color: C.muted), overflow: TextOverflow.ellipsis)),
              Text(tr('حتى ${fmtDS(c.until)}', 'until ${fmtDS(c.until)}'), style: const TextStyle(fontSize: 12, color: C.faint)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class CompanyCard extends StatelessWidget {
  final Company c;
  const CompanyCard(this.c, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final cr = st.companyRating(c.id), n = st.publicTrips.where((t) => t.companyId == c.id).length;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/company/${c.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CoLogo(c, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(L(c.name), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy), overflow: TextOverflow.ellipsis),
                  Text(L(c.city), style: const TextStyle(fontSize: 12, color: C.faint), overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Text(L(c.desc), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: C.muted)),
            const Spacer(),
            Row(children: [Stars(cr.avg, count: cr.count, size: 12.5), const SizedBox(width: 8), PlatformStars(c.platformRating), const Spacer(), Text(tr('$n رحلة', '$n trips'), style: const TextStyle(fontSize: 12.5, color: C.muted))]),
          ]),
        ),
      ),
    );
  }
}

class ReviewTile extends StatelessWidget {
  final Review r;
  final bool showTrip;
  const ReviewTile(this.r, {super.key, this.showTrip = false});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final t = st.trip(r.tripId), c = st.company(r.companyId);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(r.customerName),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.customerName, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
                Text(showTrip && t != null ? L(t.title) : '${fmtD(r.createdAt)} · ${tr('حجز مؤكد', 'Verified booking')}', style: const TextStyle(fontSize: 12, color: C.faint), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            Stars(r.rating('overall')),
          ]),
          const SizedBox(height: 8),
          Text(r.text, style: const TextStyle(height: 1.5)),
          if (r.replyText.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: C.cream, borderRadius: BorderRadius.circular(10)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${tr('رد', 'Reply from')} ${L(c?.name)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.navy)),
                Text(r.replyText, style: const TextStyle(fontSize: 13)),
              ]),
            ),
        ]),
      ),
    );
  }
}

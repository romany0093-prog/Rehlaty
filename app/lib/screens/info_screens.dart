import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Compare up to 4 trips side by side (viewCompare() in src/6b-offers-compare.js); the best value in each row is marked.
class CompareScreen extends StatelessWidget {
  final String? ids;
  const CompareScreen({super.key, this.ids});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final chosen = (ids != null && ids!.isNotEmpty ? ids!.split(',') : st.compare).map(st.trip).whereType<Trip>().where(st.publicTrips.contains).take(AppState.cmpMax).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('قارن الرحلات', 'Compare trips')), actions: [
        if (st.compare.isNotEmpty)
          TextButton(onPressed: () { for (final id in [...st.compare]) { st.toggleCompare(id); } }, child: Text(tr('مسح', 'Clear'))),
      ]),
      body: chosen.length < 2
          ? EmptyState(
              icon: Icons.compare_arrows,
              title: tr('اختار رحلتين على الأقل', 'Pick at least two trips'),
              text: tr('اضغط زرار المقارنة على أي رحلة (لحد ٤ رحلات) وارجع هنا.', 'Tap the compare button on any trip (up to 4) and come back here.'),
              action: FilledButton(onPressed: () => context.go('/trips'), child: Text(tr('تصفح الرحلات', 'Browse trips'))),
            )
          : _table(context, st, chosen),
    );
  }

  Widget _table(BuildContext context, AppState st, List<Trip> trips) {
    final stats = trips.map(st.tripStats).toList();
    final prices = [for (var k = 0; k < trips.length; k++) st.offerPrice(stats[k].minPrice, st.tripCampaign(trips[k]))];
    final coRatings = [for (final t in trips) st.company(t.companyId)?.platformRating ?? 0];
    final best = <String, int>{
      'price': prices.indexOf(prices.reduce((a, b) => a < b ? a : b)),
      'rating': stats.indexWhere((s) => s.rating == stats.map((x) => x.rating).reduce((a, b) => a > b ? a : b)),
      'co': coRatings.indexOf(coRatings.reduce((a, b) => a > b ? a : b)),
    };
    const w = 170.0;
    Widget cell(Widget child, {bool hl = false}) => Container(width: w, padding: const EdgeInsets.all(10), color: hl ? C.ok50 : null, child: child);
    Widget row(String label, List<Widget> cells, {String? bestKey}) => Container(
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 110, padding: const EdgeInsets.all(10), child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: C.muted, fontSize: 12.5))),
            for (var k = 0; k < cells.length; k++) cell(cells[k], hl: bestKey != null && best[bestKey] == k),
          ]),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            row('', [
              for (final t in trips)
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(height: 90, width: w, child: ArtImage(t.images.first))),
                  const SizedBox(height: 6),
                  InkWell(onTap: () => context.push('/trip/${t.id}'), child: Text(L(t.title), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 13.5))),
                  TextButton(style: TextButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => st.toggleCompare(t.id), child: Text(st.compare.contains(t.id) ? tr('شيل', 'Remove') : tr('أضف', 'Add'))),
                ]),
            ]),
            row(tr('السعر للفرد', 'Price / person'), [for (var k = 0; k < trips.length; k++) Text(money(prices[k]), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy))], bestKey: 'price'),
            row(tr('الوجهة', 'Destination'), [for (final t in trips) Text(L(st.destination(t.destId)?.name))]),
            row(tr('المدة', 'Duration'), [for (final t in trips) Text(nightsLabel(t.days))]),
            row(tr('الشركة', 'Operator'), [for (final t in trips) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(L(st.company(t.companyId)?.name)), PlatformStars(st.company(t.companyId)?.platformRating ?? 0)])], bestKey: 'co'),
            row(tr('تقييم الرحلة', 'Trip rating'), [for (final s in stats) Stars(s.rating, count: s.reviews)], bestKey: 'rating'),
            row(tr('أقرب موعد', 'Next date'), [for (final s in stats) Text(s.next != null ? fmtD(s.next!.start) : '—')]),
            row(tr('المقاعد', 'Seats'), [for (final s in stats) Text('${s.remaining}')]),
            row(tr('الإقامة', 'Stay'), [for (final t in trips) Text(L(t.accommodation), style: const TextStyle(fontSize: 12.5))]),
            row(tr('الانتقالات', 'Transport'), [for (final t in trips) Text(L(t.transport), style: const TextStyle(fontSize: 12.5))]),
            row(tr('عرض الموسم', 'Seasonal offer'), [for (final t in trips) Text(st.tripCampaign(t) != null ? '−${st.tripCampaign(t)!.percent}٪' : '—')]),
          ]),
        ),
      ),
    );
  }
}

/// Seasonal offers and promo codes (viewOffers()).
class OffersScreen extends StatelessWidget {
  const OffersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final camps = st.liveCampaigns, codes = st.livePromos;
    return Scaffold(
      appBar: AppBar(title: Text(tr('العروض', 'Offers'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr('عروض المواسم', 'Seasonal offers'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(tr('الخصم بيتحسب تلقائيًا وقت الحجز، ومش بيتجمع مع أكواد الخصم (بيتطبق الأكبر).', 'Applied automatically at booking; it doesn’t stack with promo codes (the bigger one applies).'), style: const TextStyle(color: C.muted)),
        const SizedBox(height: 10),
        if (camps.isEmpty) Text(tr('مفيش عروض شغالة دلوقتي.', 'No live offers right now.'), style: const TextStyle(color: C.muted)),
        for (final c in camps) Padding(padding: const EdgeInsets.only(bottom: 10), child: SizedBox(height: 140, child: CampaignCard(c))),
        if (codes.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(tr('أكواد الخصم', 'Promo codes'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final o in codes)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.local_offer_outlined, color: C.teal700),
                title: Text(o.code, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: C.navy)),
                subtitle: Text('${tr('خصم ${o.percent}٪', '${o.percent}% off')}${o.dests.isNotEmpty ? ' · ${o.dests.map((d) => L(st.destination(d)?.name)).join('، ')}' : ' · ${tr('كل الرحلات', 'all trips')}'} · ${tr('حتى', 'until')} ${fmtD(o.until)}'),
                trailing: IconButton(
                  tooltip: tr('نسخ', 'Copy'),
                  icon: const Icon(Icons.copy),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: o.code));
                    toast(context, tr('اتنسخ الكود ${o.code}', 'Copied ${o.code}'));
                  },
                ),
              ),
            ),
        ],
      ]),
    );
  }
}

/// Company profile (viewCompany()).
class CompanyScreen extends StatelessWidget {
  final String id;
  const CompanyScreen({super.key, required this.id});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final c = st.company(id);
    if (c == null || c.status != 'approved') return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.business, title: tr('الشركة غير موجودة', 'Company not found')));
    final trips = st.publicTrips.where((t) => t.companyId == c.id).toList(), revs = st.companyReviews(c.id), cr = st.companyRating(c.id);
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(expandedHeight: 180, pinned: true, backgroundColor: C.navy, foregroundColor: Colors.white, flexibleSpace: FlexibleSpaceBar(background: ArtImage(c.cover))),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CoLogo(c, size: 56),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(L(c.name), style: Theme.of(context).textTheme.titleLarge),
                  Text(L(c.city), style: const TextStyle(color: C.muted)),
                ])),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 16, runSpacing: 8, children: [
                if (c.platformRating > 0) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('تقييم Travel U', 'Travel U rating'), style: const TextStyle(fontSize: 11.5, color: C.faint)), PlatformStars(c.platformRating)]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('تقييم العملاء', 'Customer rating'), style: const TextStyle(fontSize: 11.5, color: C.faint)), Stars(cr.avg, count: cr.count)]),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tr('منذ', 'Since'), style: const TextStyle(fontSize: 11.5, color: C.faint)), Text(c.founded, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy))]),
              ]),
              const SizedBox(height: 12),
              Text(L(c.desc), style: const TextStyle(height: 1.6)),
              const SizedBox(height: 12),
              Callout(icon: Icons.verified_user_outlined, tone: Tone.ok, child: Text('${tr('راجعت Travel U السجل التجاري وترخيص وزارة السياحة لهذه الشركة.', 'Travel U checked this company’s commercial register and tourism licence.')}\n${c.license}')),
              const SizedBox(height: 12),
              Card(
                child: Column(children: [
                  if (c.phone.isNotEmpty) ListTile(leading: const Icon(Icons.phone_outlined), title: Text(c.phone, textDirection: TextDirection.ltr), onTap: () => openUrl(Uri.parse('tel:${c.phone}'))),
                  if (c.email.isNotEmpty) ListTile(leading: const Icon(Icons.mail_outline), title: Text(c.email), onTap: () => openUrl(Uri.parse('mailto:${c.email}'))),
                  if (c.website.isNotEmpty) ListTile(leading: const Icon(Icons.language), title: Text(c.website)),
                ]),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(child: SectionHeader('${tr('رحلات', 'Trips by')} ${L(c.name)} (${trips.length})')),
        SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverList.separated(itemCount: trips.length, separatorBuilder: (_, __) => const SizedBox(height: 12), itemBuilder: (_, k) => TripCard(trips[k]))),
        SliverToBoxAdapter(child: SectionHeader(tr('تقييمات العملاء', 'Customer reviews'))),
        if (revs.isEmpty) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(tr('لا توجد تقييمات بعد.', 'No reviews yet.'), style: const TextStyle(color: C.muted)))),
        SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 30), sliver: SliverList.list(children: [for (final r in revs.take(8)) Padding(padding: const EdgeInsets.only(bottom: 10), child: ReviewTile(r))])),
      ]),
    );
  }
}

class DestinationsScreen extends StatelessWidget {
  const DestinationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final trips = st.publicTrips;
    return Scaffold(
      appBar: AppBar(title: Text(tr('الوجهات', 'Destinations'))),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .95),
        itemCount: st.destinations.length,
        itemBuilder: (_, k) {
          final d = st.destinations[k], ts = trips.where((t) => t.destId == d.id).toList();
          final minP = ts.isEmpty ? 0 : ts.map((t) => st.tripStats(t).minPrice).reduce((a, b) => a < b ? a : b);
          return DestTile(d, k, ts.length, subtitle: ts.isEmpty ? '${L(d.region)} · ${tr('قريبًا', 'Coming soon')}' : '${L(d.region)} · ${tr('${ts.length} رحلة من ${money(minP)}', '${ts.length} trips from ${money(minP)}')}');
        },
      ),
    );
  }
}

class CompaniesScreen extends StatelessWidget {
  const CompaniesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final list = st.approvedCompanies;
    return Scaffold(
      appBar: AppBar(title: Text(tr('شركات السياحة', 'Tour operators'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr('كل الشركات دي راجعنا ترخيصها من وزارة السياحة.', 'We have checked the Ministry of Tourism licence of every operator here.'), style: const TextStyle(color: C.muted)),
        const SizedBox(height: 12),
        for (final c in list) Padding(padding: const EdgeInsets.only(bottom: 12), child: SizedBox(height: 150, child: CompanyCard(c))),
      ]),
    );
  }
}

/// FAQ and the static pages managed by the admin (settings.faq / settings.pages).
class PageScreen extends StatelessWidget {
  final String slug;
  const PageScreen({super.key, required this.slug});
  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    if (slug == 'faq') {
      final faq = maps(st.settings['faq']);
      return Scaffold(
        appBar: AppBar(title: Text(tr('الأسئلة الشائعة', 'FAQ'))),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          for (final x in faq) Card(margin: const EdgeInsets.only(bottom: 8), child: ExpansionTile(title: Text(L(x['q']), style: const TextStyle(fontWeight: FontWeight.w700)), childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14), children: [Text(L(x['a']), style: const TextStyle(height: 1.6))])),
        ]),
      );
    }
    final p = (st.settings['pages'] as Map?)?[slug] as Map?;
    if (p == null) return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.article_outlined, title: tr('الصفحة غير موجودة', 'Page not found')));
    return Scaffold(
      appBar: AppBar(title: Text(L(p['title']))),
      body: ListView(padding: const EdgeInsets.all(18), children: [for (final para in L(p['body']).split('\n')) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(para, style: const TextStyle(height: 1.7)))]),
    );
  }
}

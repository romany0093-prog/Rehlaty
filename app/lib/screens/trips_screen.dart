import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import '../widgets/trip_card.dart';

/// Port of viewTrips() / filterTrips() in src/6-public.js.
class TripsScreen extends StatefulWidget {
  final Map<String, String> query;
  const TripsScreen({super.key, required this.query});
  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late Map<String, String> q;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    q = {...widget.query};
    _search.text = q['q'] ?? '';
  }

  @override
  void didUpdateWidget(TripsScreen old) {
    super.didUpdateWidget(old);
    if (old.query.toString() != widget.query.toString()) {
      q = {...widget.query};
      _search.text = q['q'] ?? '';
    }
  }

  void set(String k, String? v) => setState(() {
        if (v == null || v.isEmpty) {
          q.remove(k);
        } else {
          q[k] = v;
        }
      });
  List<String> multi(String k) => (q[k] ?? '').split(',').where((x) => x.isNotEmpty).toList();

  List<Trip> filter(AppState st) {
    var l = st.publicTrips.map((t) => (t: t, s: st.tripStats(t))).toList();
    final k = (q['q'] ?? '').toLowerCase();
    if (k.isNotEmpty) {
      l = l.where((x) => '${L(x.t.title)} ${x.t.title is Map ? (x.t.title as Map).values.join(' ') : ''} ${L(st.destination(x.t.destId)?.name)} ${L(st.company(x.t.companyId)?.name)}'.toLowerCase().contains(k)).toList();
    }
    if (multi('dest').isNotEmpty) l = l.where((x) => multi('dest').contains(x.t.destId)).toList();
    if (multi('cat').isNotEmpty) l = l.where((x) => multi('cat').contains(x.t.catId)).toList();
    if (q['co'] != null) l = l.where((x) => x.t.companyId == q['co']).toList();
    if (q['offer'] != null) {
      final cp = st.campaigns.where((c) => c.id == q['offer']).firstOrNull;
      l = l.where((x) => cp != null && cp.tripIds.contains(x.t.id)).toList();
    }
    if (q['deals'] == '1') l = l.where((x) => st.tripCampaign(x.t) != null).toList();
    final dur = q['dur'];
    if (dur != null) {
      l = l.where((x) {
        final d = x.t.days;
        return dur == '1' ? d == 1 : dur == '2-3' ? d >= 2 && d <= 3 : dur == '4-5' ? d >= 4 && d <= 5 : d >= 6;
      }).toList();
    }
    final from = q['date'] ?? '', to = (q['to'] != null && (from.isEmpty || q['to']!.compareTo(from) >= 0)) ? q['to']! : '';
    if (from.isNotEmpty || to.isNotEmpty) {
      l = l.where((x) => x.s.deps.any((d) => (from.isEmpty || d.start.compareTo(from) >= 0) && (to.isEmpty || d.start.compareTo(to) <= 0))).toList();
    }
    final mn = num.tryParse(q['min'] ?? ''), mx = num.tryParse(q['max'] ?? ''), rt = num.tryParse(q['rating'] ?? '');
    if (mn != null) l = l.where((x) => x.s.minPrice >= mn).toList();
    if (mx != null) l = l.where((x) => x.s.minPrice <= mx).toList();
    if (rt != null) l = l.where((x) => x.s.rating >= rt).toList();
    if (q['avail'] == '1') l = l.where((x) => x.s.avail.isNotEmpty).toList();
    final sort = q['sort'] ?? 'popular';
    l.sort((a, b) => switch (sort) {
          'price_asc' => a.s.minPrice.compareTo(b.s.minPrice),
          'price_desc' => b.s.minPrice.compareTo(a.s.minPrice),
          'rating' => b.s.rating.compareTo(a.s.rating),
          'new' => b.t.createdAt.compareTo(a.t.createdAt),
          _ => b.s.popularity.compareTo(a.s.popularity),
        });
    return l.map((x) => x.t).toList();
  }

  String title(AppState st) {
    final off = st.campaigns.where((c) => c.id == q['offer']).firstOrNull;
    if (off != null) return L(off.title);
    final d = multi('dest');
    if (d.length == 1) return '${tr('رحلات ', 'Trips to ')}${L(st.destination(d.first)?.name)}';
    return tr('كل الرحلات', 'All trips');
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final list = filter(st);
    final active = q.keys.where((k) => k != 'sort' && k != 'q').length;
    final sorts = [('popular', tr('الأكثر طلبًا', 'Most popular')), ('price_asc', tr('السعر: الأقل أولًا', 'Price: low to high')), ('price_desc', tr('السعر: الأعلى أولًا', 'Price: high to low')), ('rating', tr('الأعلى تقييمًا', 'Highest rated')), ('new', tr('الأحدث', 'Recently added'))];
    return Scaffold(
      appBar: AppBar(title: Text(title(st))),
      body: RefreshIndicator(
        onRefresh: st.reload,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (v) => set('q', v.trim()),
                decoration: InputDecoration(
                  hintText: tr('ابحث باسم الرحلة أو الشركة', 'Search trip or company'),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { _search.clear(); set('q', null); }),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                OutlinedButton.icon(onPressed: () => _filters(context, st), icon: const Icon(Icons.tune, size: 18), label: Text(tr('الفلاتر', 'Filters') + (active > 0 ? ' ($active)' : ''))),
                const SizedBox(width: 10),
                Expanded(child: Text(tr('${list.length} رحلة', '${list.length} trips'), style: const TextStyle(color: C.muted))),
                PopupMenuButton<String>(
                  initialValue: q['sort'] ?? 'popular',
                  onSelected: (v) => set('sort', v),
                  itemBuilder: (_) => [for (final s in sorts) PopupMenuItem(value: s.$1, child: Text(s.$2))],
                  child: Row(children: [const Icon(Icons.sort, size: 18, color: C.teal700), const SizedBox(width: 4), Text(sorts.firstWhere((s) => s.$1 == (q['sort'] ?? 'popular')).$2, style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w600))]),
                ),
              ]),
            ),
          ),
          if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.explore_outlined,
                title: tr('مفيش رحلات بالشروط دي', 'No trips match these filters'),
                text: tr('جرّب توسّع نطاق السعر أو تشيل فلتر التاريخ.', 'Try a wider price range or remove the date filter.'),
                action: FilledButton(onPressed: () => setState(() { q.clear(); _search.clear(); }), child: Text(tr('مسح الفلاتر', 'Clear filters'))),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              sliver: SliverList.separated(itemCount: list.length, separatorBuilder: (_, __) => const SizedBox(height: 14), itemBuilder: (_, k) => TripCard(list[k])),
            ),
        ]),
      ),
    );
  }

  Future<void> _filters(BuildContext context, AppState st) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        void upd(String k, String? v) {
          set(k, v);
          setS(() {});
        }

        void toggle(String k, String id) {
          final cur = multi(k);
          cur.contains(id) ? cur.remove(id) : cur.add(id);
          upd(k, cur.join(','));
        }

        Widget h(String t) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 8), child: Text(t, style: Theme.of(c).textTheme.titleMedium));
        Widget chips(List<(String, String)> items, bool Function(String) on, void Function(String) tap) =>
            Wrap(spacing: 8, runSpacing: 8, children: [for (final x in items) FilterChip(label: Text(x.$2), selected: on(x.$1), onSelected: (_) => tap(x.$1))]);
        final minCtl = TextEditingController(text: q['min'] ?? ''), maxCtl = TextEditingController(text: q['max'] ?? '');
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: .85,
          maxChildSize: .95,
          builder: (c, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
            Row(children: [
              Expanded(child: Text(tr('الفلاتر', 'Filters'), style: Theme.of(c).textTheme.titleLarge)),
              TextButton(onPressed: () { setState(() => q.removeWhere((k, _) => k != 'sort' && k != 'q')); setS(() {}); }, child: Text(tr('مسح الكل', 'Clear all'))),
            ]),
            h(tr('الوجهة', 'Destination')),
            chips([for (final d in st.destinations) (d.id, L(d.name))], (id) => multi('dest').contains(id), (id) => toggle('dest', id)),
            h(tr('السعر للفرد (ج.م)', 'Price per person (EGP)')),
            Row(children: [
              Expanded(child: TextField(controller: minCtl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('من', 'Min')), onChanged: (v) => set('min', v.trim()))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: maxCtl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('إلى', 'Max')), onChanged: (v) => set('max', v.trim()))),
            ]),
            h(tr('تاريخ السفر', 'Travel date')),
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(q['date'] == null && q['to'] == null ? tr('أي وقت', 'Any time') : '${q['date'] != null ? fmtDS(q['date']) : '…'} – ${q['to'] != null ? fmtDS(q['to']) : '…'}'),
              onPressed: () async {
                final r = await showDateRangePicker(context: c, firstDate: today.add(const Duration(days: 1)), lastDate: today.add(const Duration(days: 540)));
                if (r != null) {
                  set('date', iso(r.start));
                  upd('to', iso(r.end));
                }
              },
            ),
            h(tr('المدة', 'Duration')),
            chips([('', tr('أي مدة', 'Any')), ('1', tr('يوم واحد', '1 day')), ('2-3', tr('٢–٣ أيام', '2–3 days')), ('4-5', tr('٤–٥ أيام', '4–5 days')), ('6', tr('٦ أيام أو أكثر', '6+ days'))],
                (v) => (q['dur'] ?? '') == v, (v) => upd('dur', v)),
            h(tr('نوع الرحلة', 'Trip type')),
            chips([for (final x in st.categories) (x.id, L(x.name))], (id) => multi('cat').contains(id), (id) => toggle('cat', id)),
            h(tr('الشركة', 'Operator')),
            chips([('', tr('كل الشركات', 'All operators')), for (final x in st.approvedCompanies) (x.id, L(x.name))], (v) => (q['co'] ?? '') == v, (v) => upd('co', v)),
            h(tr('التقييم', 'Rating')),
            chips([('', tr('أي تقييم', 'Any')), ('4.5', '4.5+ ★'), ('4', '4+ ★')], (v) => (q['rating'] ?? '') == v, (v) => upd('rating', v)),
            const SizedBox(height: 8),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: q['avail'] == '1', onChanged: (v) => upd('avail', v ? '1' : null), title: Text(tr('فيها مقاعد متاحة فقط', 'Only with seats available'))),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: q['deals'] == '1', onChanged: (v) => upd('deals', v ? '1' : null), title: Text(tr('عليها عروض الموسم فقط', 'Only with seasonal offers'))),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('اعرض ${filter(st).length} رحلة', 'Show ${filter(st).length} trips'))),
          ]),
        );
      }),
    );
  }
}

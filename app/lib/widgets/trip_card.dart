import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/art.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../data/models.dart';
import 'common.dart';

/// Port of tripCard() in src/6-public.js.
class TripCard extends StatelessWidget {
  final Trip t;
  final double? width;
  const TripCard(this.t, {super.key, this.width});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final s = st.tripStats(t), c = st.company(t.companyId), dest = st.destination(t.destId), camp = st.tripCampaign(t), cr = st.companyRating(t.companyId);
    final low = s.next != null && s.remaining > 0 && s.remaining <= 5;
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/trip/${t.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(fit: StackFit.expand, children: [
                ArtImage(t.images.first),
                PositionedDirectional(
                  top: 10, start: 10,
                  child: camp != null ? SeasonChip(camp) : _tag(L(st.category(t.catId)?.name)),
                ),
                if (camp != null)
                  PositionedDirectional(top: 44, start: 10, child: _tag('−${camp.percent}٪', bg: C.bad, fg: Colors.white)),
                PositionedDirectional(
                  top: 6, end: 6,
                  child: Row(children: [
                    _round(context, st.compare.contains(t.id) ? Icons.check : Icons.compare_arrows, st.compare.contains(t.id), () {
                      if (!st.toggleCompare(t.id)) toast(context, tr('تقدر تقارن ٤ رحلات بحد أقصى.', 'You can compare up to 4 trips.'), bad: true);
                    }),
                    const SizedBox(width: 6),
                    _round(context, st.isFav(t.id) ? Icons.favorite : Icons.favorite_border, st.isFav(t.id), () => toggleFavorite(context, t.id)),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.place_outlined, size: 15, color: C.teal700),
                  const SizedBox(width: 3),
                  Expanded(child: Text(L(dest?.name), style: const TextStyle(color: C.teal700, fontWeight: FontWeight.w600, fontSize: 13), overflow: TextOverflow.ellipsis)),
                  Stars(s.rating, count: s.reviews, size: 12.5),
                ]),
                const SizedBox(height: 4),
                Text(L(t.title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 15, height: 1.35)),
                const SizedBox(height: 6),
                Row(children: [
                  CoLogo(c, size: 20),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${L(c?.name)} · ${cr.count > 0 ? '${r1(cr.avg)} ★' : tr('جديد', 'New')}', style: const TextStyle(fontSize: 12.5, color: C.muted), overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.schedule, size: 14, color: C.faint),
                  const SizedBox(width: 3),
                  Text(nightsLabel(t.days), style: const TextStyle(fontSize: 12.5, color: C.muted)),
                  const SizedBox(width: 10),
                  const Icon(Icons.event, size: 14, color: C.faint),
                  const SizedBox(width: 3),
                  Text(s.next != null ? fmtDS(s.next!.start) : tr('لا توجد مواعيد', 'No dates'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
                ]),
                const Divider(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('يبدأ من / للفرد', 'From / person'), style: const TextStyle(fontSize: 11.5, color: C.faint)),
                      if (camp != null) Text(money(s.minPrice), style: const TextStyle(fontSize: 12, color: C.faint, decoration: TextDecoration.lineThrough)),
                      Text(money(st.offerPrice(s.minPrice, camp)), style: const TextStyle(fontWeight: FontWeight.w800, color: C.navy, fontSize: 17)),
                    ]),
                  ),
                  if (s.next != null)
                    Text(s.remaining > 0 ? tr('متبقي ${s.remaining} مقعد', '${s.remaining} seats left') : tr('مكتمل', 'Sold out'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.remaining == 0 || low ? C.bad : C.ok)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tag(String text, {Color bg = Colors.white, Color fg = C.navy}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg.withValues(alpha: .92), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _round(BuildContext context, IconData icon, bool on, VoidCallback onTap) => Material(
        color: Colors.white.withValues(alpha: .92),
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(7), child: Icon(icon, size: 19, color: on ? C.bad : C.navy))),
      );
}

Future<void> toggleFavorite(BuildContext context, String tripId) async {
  final st = context.read<AppState>();
  if (!st.loggedIn) {
    toast(context, tr('سجّل الدخول لحفظ الرحلات.', 'Log in to save trips.'));
    context.push('/login');
    return;
  }
  try {
    final on = await st.toggleFav(tripId);
    if (context.mounted) toast(context, on ? tr('تمت الإضافة للمفضلة.', 'Saved.') : tr('أزيلت من المفضلة.', 'Removed from saved.'));
  } catch (e) {
    if (context.mounted) toast(context, e.toString(), bad: true);
  }
}

/// Horizontal rail of trip cards.
class TripRail extends StatelessWidget {
  final List<Trip> trips;
  const TripRail(this.trips, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 400,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: trips.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, k) => TripCard(trips[k], width: 280),
        ),
      );
}

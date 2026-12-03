import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/i18n.dart';
import 'models.dart';
import 'repo.dart';

class SeatInfo {
  final int seats, booked, held;
  SeatInfo(this.seats, this.booked, this.held);
  int get remaining => max(0, seats - booked - held);
}

class TripStats {
  final List<Departure> deps, avail;
  final Departure? next;
  final num minPrice, rating, popularity;
  final int reviews, remaining;
  TripStats(this.deps, this.avail, this.next, this.minPrice, this.rating, this.reviews, this.remaining, this.popularity);
}

class Quote {
  final num subtotal, discount;
  final List<Map<String, dynamic>> lines;
  final Campaign? campaign;
  final PromoCode? code, codeOffer;
  Quote(this.subtotal, this.discount, this.lines, this.campaign, this.code, this.codeOffer);
  num get total => subtotal - discount;
}

/// App-wide state: the public catalogue, the signed-in customer's own data, and the
/// selectors the web app has in src/4-store.js (tripStats, seatInfo, priceQuote…).
class AppState extends ChangeNotifier {
  final repo = Repo();
  SharedPreferences? _prefs;
  StreamSubscription<AuthState>? _authSub;

  bool loading = true;
  String? loadError;
  String? notice;

  Map<String, dynamic> settings = {};
  List<Destination> destinations = [];
  List<TripCategory> categories = [];
  List<Company> companies = [];
  List<Trip> trips = [];
  List<Departure> departures = [];
  List<Review> reviews = [];
  Map<String, SeatInfo> _seats = {};

  Profile? me;
  List<Booking> bookings = [];
  List<Payment> payments = [];
  List<Refund> refunds = [];
  List<Notif> notifications = [];
  List<TripRequest> requests = [];
  List<Offer> offers = [];
  List<RequestMessage> messages = [];
  List<String> compare = [];

  // ---------- lifecycle ----------
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    Lang.code = _prefs!.getString('lang') ?? 'ar';
    compare = _prefs!.getStringList('compare') ?? [];
    _authSub = repo.sb.auth.onAuthStateChange.listen((e) {
      if (e.event == AuthChangeEvent.signedOut && me != null) reload();
    });
    await reload();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void retry() {
    loading = true;
    notifyListeners();
    reload();
  }

  Future<void> reload() async {
    try {
      await repo.housekeeping();
      final r = await Future.wait([
        repo.fetchAll('settings'), repo.fetchAll('destinations'), repo.fetchAll('categories'), repo.fetchAll('companies'),
        repo.fetchAll('trips'), repo.fetchAll('departures'), repo.fetchAll('reviews'), repo.seatCounts(),
      ]);
      settings = ((r[0].firstWhere((x) => x['id'] == 'main', orElse: () => {'data': {}})['data'] as Map?) ?? {}).cast<String, dynamic>();
      destinations = r[1].map(Destination.from).toList();
      categories = r[2].map(TripCategory.from).toList();
      companies = r[3].map(Company.from).toList();
      trips = r[4].map(Trip.from).toList();
      departures = r[5].map(Departure.from).toList();
      reviews = r[6].map(Review.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      _seats = {for (final x in r[7]) x['departure_id'].toString(): SeatInfo(0, i(x['booked']), i(x['held']))};
      try {
        await _loadMine();
      } on AppError catch (e) {
        if (e.code != 'ROLE' && e.code != 'SUSPENDED') rethrow;
        notice = e.message; // signed out; the shell shows this once
      }
      loadError = null;
    } catch (e) {
      loadError = e is AppError ? e.message : toAppError(e.toString()).message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _loadMine() async {
    final id = repo.uid;
    if (id == null) {
      me = null;
      bookings = []; payments = []; refunds = []; notifications = []; requests = []; offers = []; messages = [];
      return;
    }
    final r = await Future.wait([
      repo.fetchAll('profiles', eq: 'id', val: id), repo.fetchAll('bookings', eq: 'customer_id', val: id), repo.fetchAll('payments', eq: 'customer_id', val: id),
      repo.fetchAll('refunds', eq: 'customer_id', val: id), repo.fetchAll('notifications', eq: 'to_user', val: id),
      repo.fetchAll('trip_requests', eq: 'customer_id', val: id), repo.fetchAll('request_offers'), repo.fetchAll('request_messages'),
    ]);
    me = r[0].isEmpty ? null : Profile.from(r[0].first);
    if (me != null && (me!.status == 'suspended' || me!.role != 'customer')) {
      final wrongRole = me!.role != 'customer';
      await repo.logout();
      me = null;
      loadError = null;
      throw AppError(wrongRole ? 'ROLE' : 'SUSPENDED', wrongRole
          ? tr('التطبيق للمسافرين. الشركات والإدارة يستخدموا لوحة التحكم على الموقع.', 'The app is for travellers. Companies and admins use the dashboard on the web site.')
          : tr('هذا الحساب موقوف. تواصل مع خدمة العملاء.', 'This account is suspended. Contact support.'));
    }
    bookings = r[1].map(Booking.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    payments = r[2].map(Payment.from).toList();
    refunds = r[3].map(Refund.from).toList();
    notifications = r[4].map(Notif.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    requests = r[5].map(TripRequest.from).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    offers = r[6].map(Offer.from).toList();
    messages = r[7].map(RequestMessage.from).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  /// Run a server action, then reload so seats, bookings and notifications are fresh.
  Future<T> act<T>(Future<T> Function() f) async {
    try {
      return await f();
    } finally {
      await reload();
    }
  }

  // ---------- language & compare ----------
  void toggleLang() {
    Lang.code = Lang.ar ? 'en' : 'ar';
    _prefs?.setString('lang', Lang.code);
    notifyListeners();
  }

  static const cmpMax = 4;
  bool toggleCompare(String id) {
    if (compare.contains(id)) {
      compare.remove(id);
    } else {
      if (compare.length >= cmpMax) return false;
      compare.add(id);
    }
    _prefs?.setStringList('compare', compare);
    notifyListeners();
    return true;
  }

  // ---------- auth ----------
  Future<void> login(String ident, String pw) async {
    await repo.login(ident, pw);
    await _afterSignIn();
  }

  Future<void> register({required String name, required String email, required String password, String? phone, required String via}) async {
    await repo.registerCustomer(name: name, email: email, password: password, phone: phone, via: via);
    await _afterSignIn();
  }

  Future<void> _afterSignIn() async {
    try {
      await _loadMine();
    } finally {
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await repo.logout();
    await reload();
  }

  // ---------- lookups ----------
  T? _by<T>(List<T> l, bool Function(T) f) {
    for (final x in l) {
      if (f(x)) return x;
    }
    return null;
  }

  Company? company(String id) => _by(companies, (c) => c.id == id);
  Trip? trip(String id) => _by(trips, (t) => t.id == id);
  Departure? departure(String id) => _by(departures, (d) => d.id == id);
  Destination? destination(String id) => _by(destinations, (d) => d.id == id);
  TripCategory? category(String id) => _by(categories, (c) => c.id == id);
  Booking? bookingByRef(String ref) => _by(bookings, (b) => b.ref == ref);
  Booking? booking(String id) => _by(bookings, (b) => b.id == id);
  TripRequest? request(String id) => _by(requests, (r) => r.id == id);
  Offer? offer(String id) => _by(offers, (o) => o.id == id);

  bool get loggedIn => me != null;
  int get holdMinutes => i(settings['holdMinutes'], 15);
  int get unread => notifications.where((x) => !x.read).length;
  List<Company> get approvedCompanies => companies.where((c) => c.status == 'approved').toList();

  bool isMyPrivate(Trip t) => t.status == 'private' && me != null && t.requestCustomer == me!.id;
  List<Trip> get publicTrips => trips.where((t) => t.status == 'active' && company(t.companyId)?.status == 'approved').toList();

  SeatInfo seatInfo(Departure d) {
    final x = _seats[d.id];
    return SeatInfo(d.seats, x?.booked ?? 0, x?.held ?? 0);
  }

  bool isBookable(Departure d) => d.status == 'open' && (DateTime.tryParse(d.start)?.isAfter(today) ?? false);
  List<Departure> upcomingDeps(String tripId) => departures.where((d) => d.tripId == tripId && isBookable(d)).toList()..sort((a, b) => a.start.compareTo(b.start));

  List<Review> tripReviews(String tripId) => reviews.where((r) => r.tripId == tripId).toList();
  List<Review> companyReviews(String cid) => reviews.where((r) => r.companyId == cid).toList();
  num _avg(Iterable<num> v) => v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;
  ({num avg, int count}) companyRating(String cid) {
    final r = companyReviews(cid);
    return (avg: _avg(r.map((x) => x.rating('company'))), count: r.length);
  }
  num get overallRating => _avg(reviews.map((r) => r.rating('overall')));

  TripStats tripStats(Trip t) {
    final deps = upcomingDeps(t.id), avail = deps.where((d) => seatInfo(d).remaining > 0).toList(), revs = tripReviews(t.id);
    final next = avail.isNotEmpty ? avail.first : (deps.isNotEmpty ? deps.first : null);
    final minPrice = avail.isNotEmpty ? avail.map((d) => d.price).reduce(min) : (deps.isNotEmpty ? deps.map((d) => d.price).reduce(min) : t.basePrice);
    final booked = deps.fold<int>(0, (a, d) => a + seatInfo(d).booked);
    return TripStats(deps, avail, next, minPrice, _avg(revs.map((r) => r.rating('overall'))), revs.length, avail.isNotEmpty ? seatInfo(avail.first).remaining : 0, t.popular + booked * 3);
  }

  // ---------- seasonal offers & promo codes ----------
  List<Campaign> get campaigns => maps(settings['campaigns']).map(Campaign.new).toList();
  List<PromoCode> get promoCodes => maps(settings['offers']).map(PromoCode.new).toList();
  String campaignState(Campaign c) {
    final t = iso(today);
    return !c.active ? 'off' : t.compareTo(c.from) < 0 ? 'upcoming' : t.compareTo(c.until) > 0 ? 'ended' : 'live';
  }
  List<Campaign> get liveCampaigns => campaigns.where((c) => campaignState(c) == 'live' && company(c.companyId)?.status == 'approved').toList();
  List<PromoCode> get livePromos => promoCodes.where((o) => o.active && o.until.compareTo(iso(today)) >= 0).toList();
  Campaign? tripCampaign(Trip t) {
    final l = liveCampaigns.where((c) => c.companyId == t.companyId && c.tripIds.contains(t.id)).toList()..sort((a, b) => b.percent.compareTo(a.percent));
    return l.isEmpty ? null : l.first;
  }
  num offerPrice(num price, Campaign? c) => c == null ? price : price - (price * c.percent / 100).round();

  // ---------- child prices (same rules as the server's _traveller_price) ----------
  ChildBand? bandOf(Trip t, dynamic age) {
    final a = int.tryParse('${age ?? ''}');
    if (a == null) return null;
    for (final b in t.childBands) {
      if (a >= b.from && a <= b.to) return b;
    }
    return null;
  }
  num travellerPrice(Trip t, dynamic age, num adult) {
    final b = bandOf(t, age);
    return b == null ? adult : min(adult, max(0, b.price));
  }
  List<Map<String, dynamic>> priceLines(Trip t, Departure d, List<Map<String, dynamic>> travelers) => travelers.map((x) {
        final b = bandOf(t, x['age']);
        return {'name': x['name'], 'age': x['age'], 'kind': b == null ? 'adult' : 'child', 'band': b == null ? null : '${b.from}-${b.to}', 'price': travellerPrice(t, x['age'], d.price)};
      }).toList();

  /// Same rule as the server: the bigger of (seasonal offer, promo code) applies — they never stack.
  Quote priceQuote(Departure d, int count, String code, Trip t, [List<Map<String, dynamic>>? travelers]) {
    final lines = travelers != null && travelers.isNotEmpty ? priceLines(t, d, travelers) : <Map<String, dynamic>>[];
    final subtotal = lines.isNotEmpty ? lines.fold<num>(0, (s, x) => s + (x['price'] as num)) : d.price * count;
    PromoCode? codeOffer;
    num codeDisc = 0;
    if (code.trim().isNotEmpty) {
      codeOffer = _by(livePromos, (o) => o.code.toUpperCase() == code.trim().toUpperCase() && (o.dests.isEmpty || o.dests.contains(t.destId)));
      if (codeOffer != null) codeDisc = (subtotal * codeOffer.percent / 100).round();
    }
    final camp = tripCampaign(t);
    final campDisc = camp == null ? 0 : (subtotal * camp.percent / 100).round();
    final useCamp = campDisc > 0 && campDisc >= codeDisc;
    return Quote(subtotal, useCamp ? campDisc : codeDisc, lines, useCamp ? camp : null, useCamp ? null : codeOffer, codeOffer);
  }

  ({int days, int pct, num amount}) refundPolicy(Booking b) {
    final d = departure(b.departureId);
    final days = d == null ? 0 : daysBetween(today, d.start);
    final pct = days >= 14 ? 100 : days >= 7 ? 50 : 0;
    return (days: days, pct: pct, amount: (b.retained * pct / 100).round());
  }

  /// Travel U's own rating first, then customer reviews (rankedCompanies() on the web).
  List<Company> get rankedCompanies {
    final l = approvedCompanies.where((c) => publicTrips.any((t) => t.companyId == c.id)).toList();
    l.sort((a, b) {
      final p = b.platformRating.compareTo(a.platformRating);
      if (p != 0) return p;
      return companyRating(b.id).avg.compareTo(companyRating(a.id).avg);
    });
    return l;
  }

  // ---------- customer actions ----------
  bool isFav(String tripId) => me?.favorites.contains(tripId) ?? false;
  Future<bool> toggleFav(String tripId) async {
    final f = [...?me?.favorites];
    final on = !f.contains(tripId);
    on ? f.add(tripId) : f.remove(tripId);
    me!.o['favorites'] = f;
    notifyListeners();
    try {
      await repo.setFavorites(f);
    } catch (e) {
      on ? f.remove(tripId) : f.add(tripId);
      notifyListeners();
      rethrow;
    }
    return on;
  }

  Future<void> markRead(List<String> ids) async {
    if (ids.isEmpty) return;
    for (final n in notifications) {
      if (ids.contains(n.id)) n.o['read'] = true;
    }
    notifyListeners();
    await repo.markRead(ids);
  }

  List<Offer> requestOffers(String rid) => offers.where((o) => o.requestId == rid).toList();
  List<RequestMessage> requestMessages(String rid, [String? cid]) => messages.where((m) => m.requestId == rid && (cid == null || m.companyId == cid)).toList();
  List<TripRequest> get openRequests => requests.where((r) => r.status == 'open' || r.status == 'accepted').toList();
  String requestTitle(TripRequest r) => r.dests.isNotEmpty ? r.dests.map((id) => L(destination(id)?.name ?? id)).join('، ') : tr('وجهة تقترحها الشركات', 'Destination suggested by companies');

  static String newKey(String p) => '${p}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random.secure().nextInt(1 << 32).toRadixString(36)}';
}

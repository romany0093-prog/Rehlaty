/// Rows from Supabase. Like the web app (MAP in src/4b-cloud.js), every table has a few
/// real columns plus a `data` jsonb with the rest of the object; flat() merges them
/// into one camelCase map and the classes below read from it.
library;

Map<String, dynamic> flat(Map<String, dynamic> row, Map<String, String> cols) {
  final o = <String, dynamic>{...?(row['data'] as Map?)?.cast<String, dynamic>()};
  cols.forEach((k, col) {
    if (row.containsKey(col)) o[k] = row[col];
  });
  return o;
}

num n(dynamic v, [num d = 0]) => v == null ? d : v is num ? v : num.tryParse(v.toString()) ?? d;
int i(dynamic v, [int d = 0]) => n(v, d).round();
String s(dynamic v) => v == null ? '' : v.toString();
List<T> list<T>(dynamic v) => v is List ? v.whereType<T>().toList() : <T>[];
List<Map<String, dynamic>> maps(dynamic v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : [];

class Destination {
  final String id, art;
  final dynamic name, region;
  final bool featured;
  Destination(Map<String, dynamic> o)
      : id = s(o['id']), art = o['art'] == null ? 'sea' : s(o['art']), name = o['name'], region = o['region'], featured = o['featured'] == true;
  static Destination from(Map<String, dynamic> r) => Destination(flat(r, {'id': 'id'}));
}

class TripCategory {
  final String id;
  final dynamic name;
  TripCategory(Map<String, dynamic> o) : id = s(o['id']), name = o['name'];
  static TripCategory from(Map<String, dynamic> r) => TripCategory(flat(r, {'id': 'id'}));
}

class Company {
  final Map<String, dynamic> o;
  Company(this.o);
  static Company from(Map<String, dynamic> r) =>
      Company(flat(r, {'id': 'id', 'status': 'status', 'commission': 'commission', 'platformRating': 'platform_rating', 'createdAt': 'created_at'}));
  String get id => s(o['id']);
  String get status => s(o['status']);
  dynamic get name => o['name'];
  dynamic get city => o['city'];
  dynamic get desc => o['desc'];
  String get color => s(o['color']);
  String get phone => s(o['phone']);
  String get email => s(o['email']);
  String get website => s(o['website']);
  String get license => s(o['license']);
  String get founded => s(o['founded']);
  String? get logo => o['logo'] as String?;
  String get cover => o['cover'] == null ? 'art:sea:0' : s(o['cover']);
  int get platformRating => i(o['platformRating']);
}

class ChildBand {
  final int from, to;
  final num price;
  ChildBand(this.from, this.to, this.price);
}

class Trip {
  final Map<String, dynamic> o;
  Trip(this.o);
  static Trip from(Map<String, dynamic> r) => Trip(flat(r, {'id': 'id', 'companyId': 'company_id', 'status': 'status', 'createdAt': 'created_at'}));
  String get id => s(o['id']);
  String get companyId => s(o['companyId']);
  String get status => s(o['status']);
  String get createdAt => s(o['createdAt']);
  String get destId => s(o['destId']);
  String get catId => s(o['catId']);
  int get days => i(o['days'], 1);
  dynamic get title => o['title'];
  dynamic get summary => o['summary'];
  dynamic get desc => o['desc'];
  dynamic get accommodation => o['accommodation'];
  dynamic get transport => o['transport'];
  dynamic get policy => o['policy'];
  List<Map<String, dynamic>> get itinerary => maps(o['itinerary']);
  List get included => o['included'] is List ? o['included'] as List : const [];
  List get excluded => o['excluded'] is List ? o['excluded'] as List : const [];
  List<String> get images {
    final l = list<String>(o['images'] ?? o['img']);
    return l.isEmpty ? ['art:sea:0'] : l;
  }
  num get basePrice => n(o['basePrice']);
  num get popular => n(o['popular']);
  Map<String, dynamic>? get meet => (o['meet'] as Map?)?.cast<String, dynamic>();
  String get requestId => s(o['requestId']);
  String get requestCustomer => s(o['requestCustomer']);
  List<ChildBand> get childBands {
    final l = maps(o['childBands']).map((b) => ChildBand(i(b['from']), i(b['to']), n(b['price']))).toList();
    l.sort((a, b) => a.from.compareTo(b.from));
    return l;
  }
}

class Departure {
  final Map<String, dynamic> o;
  Departure(this.o);
  static Departure from(Map<String, dynamic> r) => Departure(flat(r, {
        'id': 'id', 'tripId': 'trip_id', 'companyId': 'company_id', 'start': 'start_date', 'end': 'end_date', 'price': 'price', 'seats': 'seats', 'status': 'status'
      }));
  String get id => s(o['id']);
  String get tripId => s(o['tripId']);
  String get start => s(o['start']);
  String get end => s(o['end']);
  num get price => n(o['price']);
  int get seats => i(o['seats']);
  String get status => s(o['status']);
  String? get meetAt => o['meetAt'] as String?;
  String? get flightAt => o['flightAt'] as String?;
  String get flightNo => s(o['flightNo']);
}

class Review {
  final Map<String, dynamic> o;
  Review(this.o);
  static Review from(Map<String, dynamic> r) => Review(flat(r, {
        'id': 'id', 'bookingId': 'booking_id', 'tripId': 'trip_id', 'companyId': 'company_id', 'customerId': 'customer_id', 'customerName': 'customer_name',
        'ratings': 'ratings', 'text': 'text', 'reply': 'reply', 'createdAt': 'created_at'
      }));
  String get id => s(o['id']);
  String get bookingId => s(o['bookingId']);
  String get tripId => s(o['tripId']);
  String get companyId => s(o['companyId']);
  String get customerName => s(o['customerName']).isEmpty ? 'مسافر' : s(o['customerName']);
  num rating(String k) => n((o['ratings'] as Map?)?[k]);
  String get text => s(o['text']);
  String get replyText => s((o['reply'] as Map?)?['text']);
  String get createdAt => s(o['createdAt']);
}

class Booking {
  final Map<String, dynamic> o;
  Booking(this.o);
  static Booking from(Map<String, dynamic> r) => Booking(flat(r, {
        'id': 'id', 'ref': 'ref', 'customerId': 'customer_id', 'companyId': 'company_id', 'tripId': 'trip_id', 'departureId': 'departure_id', 'count': 'count',
        'status': 'status', 'paymentStatus': 'payment_status', 'total': 'total', 'commission': 'commission', 'commissionRate': 'commission_rate',
        'refunded': 'refunded', 'holdUntil': 'hold_until', 'createdAt': 'created_at', 'paidAt': 'paid_at'
      }));
  String get id => s(o['id']);
  String get ref => s(o['ref']);
  String get tripId => s(o['tripId']);
  String get companyId => s(o['companyId']);
  String get departureId => s(o['departureId']);
  int get count => i(o['count']);
  String get status => s(o['status']);
  String get paymentStatus => s(o['paymentStatus']);
  num get total => n(o['total']);
  num get refunded => n(o['refunded']);
  num get discount => n(o['discount']);
  num get unitPrice => n(o['unitPrice']);
  String get promo => s(o['promo']);
  String? get holdUntil => o['holdUntil'] as String?;
  String get createdAt => s(o['createdAt']);
  String get ticketToken => s(o['ticketToken']);
  String get requestId => s(o['requestId']);
  List<Map<String, dynamic>> get travelers => maps(o['travelers']);
  bool get holdLive => status == 'pending_payment' && holdUntil != null && DateTime.parse(holdUntil!).isAfter(DateTime.now());
  num get retained => total - refunded;
  /// a booking's price lines (old bookings: everyone at the unit price)
  List<Map<String, dynamic>> get lines {
    final l = maps(o['lines']);
    if (l.isNotEmpty) return l;
    return travelers.map((x) => {'name': x['name'], 'age': x['age'], 'kind': 'adult', 'band': null, 'price': unitPrice}).toList();
  }
  String get ticketCode => ticketToken.isEmpty ? ref : '$ref.$ticketToken';
}

class Payment {
  final Map<String, dynamic> o;
  Payment(this.o);
  static Payment from(Map<String, dynamic> r) => Payment(flat(r, {
        'id': 'id', 'bookingId': 'booking_id', 'method': 'method', 'amount': 'amount', 'status': 'status', 'txn': 'txn', 'createdAt': 'created_at'
      }));
  String get bookingId => s(o['bookingId']);
  String get method => s(o['method']);
  num get amount => n(o['amount']);
  String get status => s(o['status']);
  String get createdAt => s(o['createdAt']);
  dynamic get failReason => o['failReason'];
  String get last4 => s((o['meta'] as Map?)?['last4']);
}

class Refund {
  final Map<String, dynamic> o;
  Refund(this.o);
  static Refund from(Map<String, dynamic> r) => Refund(flat(r, {
        'id': 'id', 'bookingId': 'booking_id', 'amount': 'amount', 'pct': 'pct', 'status': 'status', 'reason': 'reason', 'createdAt': 'created_at'
      }));
  String get bookingId => s(o['bookingId']);
  num get amount => n(o['amount']);
  String get status => s(o['status']);
  String get reason => s(o['reason']);
  String get createdAt => s(o['createdAt']);
}

class Notif {
  final Map<String, dynamic> o;
  Notif(this.o);
  static Notif from(Map<String, dynamic> r) =>
      Notif(flat(r, {'id': 'id', 'to': 'to_user', 'title': 'title', 'body': 'body', 'link': 'link', 'read': 'read', 'createdAt': 'created_at'}));
  String get id => s(o['id']);
  dynamic get title => o['title'];
  dynamic get body => o['body'];
  String get link => s(o['link']);
  bool get read => o['read'] == true;
  String get createdAt => s(o['createdAt']);
}

class TripRequest {
  final Map<String, dynamic> o;
  TripRequest(this.o);
  static TripRequest from(Map<String, dynamic> r) => TripRequest(flat(r, {
        'id': 'id', 'customerId': 'customer_id', 'status': 'status', 'expiresAt': 'expires_at', 'acceptedOfferId': 'accepted_offer_id',
        'acceptedAt': 'accepted_at', 'createdAt': 'created_at'
      }));
  String get id => s(o['id']);
  String get status => s(o['status']);
  String get expiresAt => s(o['expiresAt']);
  String get acceptedOfferId => s(o['acceptedOfferId']);
  String get createdAt => s(o['createdAt']);
  List<String> get dests => list<String>(o['dests']);
  bool get anyDest => o['anyDest'] == true;
  String get from => s(o['from']);
  String get to => s(o['to']);
  int get adults => i(o['adults']);
  int get children => i(o['children']);
  int get pax => adults + children;
  num get budgetMax => n(o['budgetMax']);
  String get stay => s(o['stay']);
  String get meals => s(o['meals']);
  List<String> get transport => list<String>(o['transport']);
  String get special => s(o['special']);
  List<Map<String, dynamic>> get program => maps(o['program']);
  bool get receiving => status == 'open' && (DateTime.tryParse(expiresAt)?.isAfter(DateTime.now()) ?? false);
}

class Offer {
  final Map<String, dynamic> o;
  Offer(this.o);
  static Offer from(Map<String, dynamic> r) => Offer(flat(r, {
        'id': 'id', 'requestId': 'request_id', 'companyId': 'company_id', 'status': 'status', 'price': 'price', 'total': 'total',
        'tripId': 'trip_id', 'departureId': 'departure_id', 'createdAt': 'created_at', 'updatedAt': 'updated_at'
      }));
  String get id => s(o['id']);
  String get requestId => s(o['requestId']);
  String get companyId => s(o['companyId']);
  String get status => s(o['status']);
  num get price => n(o['price']);
  num get total => n(o['total']);
  String get title => s(o['title']);
  String get destId => s(o['destId']);
  String get start => s(o['start']);
  String get end => s(o['end']);
  String get stay => s(o['stay']);
  String get stayLevel => s(o['stayLevel']);
  String get transport => s(o['transport']);
  String get transportType => s(o['transportType']);
  String get notes => s(o['notes']);
  String get validUntil => s(o['validUntil']);
  List<Map<String, dynamic>> get program => maps(o['program']);
  List get included => o['included'] is List ? o['included'] as List : const [];
  List get excluded => o['excluded'] is List ? o['excluded'] as List : const [];
}

class RequestMessage {
  final Map<String, dynamic> o;
  RequestMessage(this.o);
  static RequestMessage from(Map<String, dynamic> r) => RequestMessage(flat(r, {
        'id': 'id', 'requestId': 'request_id', 'companyId': 'company_id', 'sender': 'sender', 'text': 'text', 'createdAt': 'created_at'
      }));
  String get requestId => s(o['requestId']);
  String get companyId => s(o['companyId']);
  String get sender => s(o['sender']);
  String get text => s(o['text']);
  String get createdAt => s(o['createdAt']);
}

class Profile {
  final Map<String, dynamic> o;
  Profile(this.o);
  static Profile from(Map<String, dynamic> r) => Profile(flat(r, {
        'id': 'id', 'username': 'username', 'email': 'email', 'role': 'role', 'name': 'name', 'phone': 'phone', 'city': 'city',
        'status': 'status', 'companyId': 'company_id', 'favorites': 'favorites', 'createdAt': 'created_at'
      }));
  String get id => s(o['id']);
  String get role => s(o['role']);
  String get name => s(o['name']);
  String get firstName => name.split(' ').first;
  String get email => s(o['email']);
  String get phone => s(o['phone']);
  String get city => s(o['city']);
  String get status => s(o['status']);
  String get via => s(o['via']);
  List<String> get favorites => list<String>(o['favorites']);
}

/// Seasonal offer agreed with a company (settings.campaigns).
class Campaign {
  final Map<String, dynamic> o;
  Campaign(this.o);
  String get id => s(o['id']);
  String get season => s(o['season']);
  dynamic get title => o['title'];
  dynamic get note => o['note'];
  String get companyId => s(o['companyId']);
  List<String> get tripIds => list<String>(o['tripIds']);
  num get percent => n(o['percent']);
  String get from => s(o['from']);
  String get until => s(o['until']);
  bool get active => o['active'] == true;
}

/// Promo code (settings.offers).
class PromoCode {
  final Map<String, dynamic> o;
  PromoCode(this.o);
  String get code => s(o['code']);
  num get percent => n(o['percent']);
  List<String> get dests => list<String>(o['dests']);
  String get until => s(o['until']);
  bool get active => o['active'] == true;
}

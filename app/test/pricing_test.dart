import 'package:flutter_test/flutter_test.dart';
import 'package:travel_u/core/art.dart';
import 'package:travel_u/core/i18n.dart';
import 'package:travel_u/data/app_state.dart';
import 'package:travel_u/data/models.dart';

/// The same pricing rules the server applies in create_booking (supabase/009_*.sql):
/// child bands by age, and the bigger of (seasonal offer, promo code) — never both.
void main() {
  String d(int days) => iso(today.add(Duration(days: days)));

  AppState state() {
    final st = AppState();
    st.companies = [Company({'id': 'c1', 'status': 'approved'})];
    st.trips = [
      Trip({'id': 't1', 'companyId': 'c1', 'status': 'active', 'destId': 'luxor', 'childBands': [{'from': 0, 'to': 1, 'price': 0}, {'from': 2, 'to': 11, 'price': 4000}]}),
      Trip({'id': 't2', 'companyId': 'c1', 'status': 'active', 'destId': 'dahab'}),
    ];
    st.departures = [Departure({'id': 'd1', 'tripId': 't1', 'start': d(30), 'end': d(33), 'price': 10000, 'seats': 20, 'status': 'open'})];
    st.settings = {
      'offers': [{'code': 'NILE10', 'percent': 10, 'dests': ['luxor'], 'until': d(10), 'active': true}],
      'campaigns': <Map<String, dynamic>>[],
    };
    return st;
  }

  test('children are priced by age band and never above the adult price', () {
    final st = state(), t = st.trip('t1')!, dep = st.departure('d1')!;
    final q = st.priceQuote(dep, 3, '', t, [{'name': 'A B', 'age': '35'}, {'name': 'C B', 'age': '5'}, {'name': 'E B', 'age': '1'}]);
    expect(q.lines.map((x) => x['price']), [10000, 4000, 0]);
    expect(q.subtotal, 14000);
    expect(q.total, 14000);
  });

  test('a promo code applies only to its destinations', () {
    final st = state(), dep = st.departure('d1')!;
    expect(st.priceQuote(dep, 2, 'nile10', st.trip('t1')!).discount, 2000);
    expect(st.priceQuote(dep, 2, 'NILE10', st.trip('t2')!).discount, 0);
  });

  test('seasonal offer and promo code never stack: the bigger one wins', () {
    final st = state(), dep = st.departure('d1')!, t = st.trip('t1')!;
    st.settings['campaigns'] = [{'id': 'cp', 'companyId': 'c1', 'tripIds': ['t1'], 'percent': 15, 'from': d(-1), 'until': d(5), 'active': true}];
    final q = st.priceQuote(dep, 2, 'NILE10', t);
    expect(q.discount, 3000);
    expect(q.campaign?.id, 'cp');
    expect(q.code, isNull);
  });

  test('refund policy: 100% from 14 days, 50% from 7, then nothing', () {
    final st = state();
    Booking b(int days) {
      st.departures = [Departure({'id': 'd1', 'tripId': 't1', 'start': d(days), 'end': d(days + 3), 'price': 10000, 'seats': 20, 'status': 'open'})];
      return Booking({'id': 'b', 'departureId': 'd1', 'total': 20000, 'refunded': 0});
    }
    expect(st.refundPolicy(b(20)).amount, 20000);
    expect(st.refundPolicy(b(10)).amount, 10000);
    expect(st.refundPolicy(b(3)).amount, 0);
  });

  test('destination artwork is a stable SVG', () {
    final a = scene('nile', 1), b = scene('nile', 1);
    expect(a, b);
    expect(a, startsWith('<svg'));
    expect(a, endsWith('</svg>'));
  });

  test('Arabic dates use Latin digits', () {
    expect(latn('١٢ ديسمبر ٢٠٢٦'), '12 ديسمبر 2026');
  });
}

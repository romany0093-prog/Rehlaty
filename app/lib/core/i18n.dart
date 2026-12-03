import 'package:intl/intl.dart';

/// Port of tr() / L() and the formatting helpers in src/2-base.js.
/// Arabic is the default; the app is RTL in Arabic and LTR in English.
class Lang {
  static String code = 'ar';
  static bool get ar => code == 'ar';
}

/// tr(ar, en): every UI string goes through here.
String tr(String ar, String en) => Lang.ar ? ar : en;

/// L(obj): pick a bilingual data field {ar, en} (or return a plain string).
String L(dynamic o) {
  if (o == null) return '';
  if (o is String) return o;
  if (o is Map) {
    final ar = (o['ar'] ?? '').toString(), en = (o['en'] ?? '').toString();
    return Lang.ar ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
  }
  return o.toString();
}

const _arDigits = '٠١٢٣٤٥٦٧٨٩';
/// Dates and numbers use Latin digits in both languages (like ar-EG-u-nu-latn on the web).
String latn(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r), i = _arDigits.indexOf(ch);
    b.write(i >= 0 ? '$i' : ch);
  }
  return b.toString();
}

String get _loc => Lang.ar ? 'ar' : 'en_GB';

String fmtN(num? n) => NumberFormat('#,##0', 'en_US').format((n ?? 0).round());
String money(num? n) => Lang.ar ? '${fmtN(n)} ج.م' : 'EGP ${fmtN(n)}';

DateTime? parseD(dynamic d) {
  if (d == null) return null;
  if (d is DateTime) return d;
  return DateTime.tryParse(d.toString())?.toLocal();
}

String _f(dynamic d, String pattern) {
  final x = parseD(d);
  return x == null ? '—' : latn(DateFormat(pattern, _loc).format(x));
}

String fmtD(dynamic d) => _f(d, 'd MMM y');
String fmtDS(dynamic d) => _f(d, 'd MMM');
String fmtDW(dynamic d) => _f(d, 'EEE d MMM');
String fmtDL(dynamic d) => _f(d, 'EEEE d MMMM');
String fmtDT(dynamic d) => _f(d, 'd MMM, HH:mm');
String fmtTime(dynamic d) => parseD(d) == null ? '' : _f(d, 'h:mm a');

String ago(dynamic d) {
  final x = parseD(d);
  if (x == null) return '';
  final m = DateTime.now().difference(x).inMinutes;
  if (m < 1) return tr('الآن', 'just now');
  if (m < 60) return tr('منذ $m دقيقة', '$m min ago');
  final h = (m / 60).round();
  if (h < 24) return tr('منذ $h ساعة', '$h h ago');
  final dd = (h / 24).round();
  if (dd < 30) return tr('منذ $dd يوم', '$dd d ago');
  return fmtD(x);
}

String nightsLabel(int days) => days <= 1 ? tr('يوم واحد', '1 day') : tr('$days أيام / ${days - 1} ليالٍ', '$days days / ${days - 1} nights');

DateTime get today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
int daysBetween(dynamic a, dynamic b) {
  final x = parseD(a)!, y = parseD(b)!;
  return DateTime(y.year, y.month, y.day).difference(DateTime(x.year, x.month, x.day)).inDays;
}

String r1(num n) => ((n * 10).round() / 10).toStringAsFixed(1);
String initials(String? n) => (n ?? '?').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();

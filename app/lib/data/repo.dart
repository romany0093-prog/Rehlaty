import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/i18n.dart';

/// Everything that talks to Supabase. Bookings, payments, cancellations, reviews and
/// custom-trip requests go through the same Postgres functions the web site calls
/// (supabase/00x_*.sql), so seat locking, pricing and permissions stay on the server.
class AppError implements Exception {
  final String code, message;
  AppError(this.code, this.message);
  @override
  String toString() => message;
}

class Repo {
  SupabaseClient get sb => Supabase.instance.client;
  String? get uid => sb.auth.currentUser?.id;

  Future<List<Map<String, dynamic>>> fetchAll(String table, {String? eq, Object? val}) async {
    const page = 1000;
    final out = <Map<String, dynamic>>[];
    for (var from = 0;; from += page) {
      var q = sb.from(table).select();
      if (eq != null) q = q.eq(eq, val!);
      final rows = await q.range(from, from + page - 1);
      out.addAll(rows.cast<Map<String, dynamic>>());
      if (rows.length < page) break;
    }
    return out;
  }

  Future<T> rpc<T>(String name, [Map<String, dynamic>? params]) async {
    try {
      return await sb.rpc(name, params: params) as T;
    } on PostgrestException catch (e) {
      throw toAppError(e.message);
    } on AuthException catch (e) {
      throw toAppError(e.message);
    }
  }

  Future<void> housekeeping() async {
    try {
      await sb.rpc('housekeeping');
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> seatCounts() async => ((await rpc<dynamic>('seat_counts')) as List? ?? []).cast<Map<String, dynamic>>();

  // ---------- auth ----------
  Future<void> login(String ident, String password) async {
    final email = await rpc<dynamic>('resolve_login', {'p_ident': ident.trim(), 'p_password': password});
    if (email == null || email.toString().isEmpty) throw AppError('BAD_LOGIN', tr('اسم المستخدم أو كلمة المرور غير صحيحة.', 'Username or password is incorrect.'));
    try {
      await sb.auth.signInWithPassword(email: email.toString(), password: password);
    } on AuthException catch (e) {
      throw toAppError(e.message);
    }
  }

  Future<void> registerCustomer({required String name, required String email, required String password, String? phone, required String via}) async {
    await rpc<dynamic>('register_account', {
      'p_username': null, 'p_email': email.trim(), 'p_password': password, 'p_name': name.trim(), 'p_phone': (phone ?? '').isEmpty ? null : phone,
      'p_role': 'customer', 'p_company': null, 'p_via': via == 'phone' ? 'phone' : 'email',
    });
    await login(via == 'phone' ? phone! : email, password);
  }

  Future<void> logout() => sb.auth.signOut();

  /// Same flow as the web (src/6d-reset.js): the Edge Function always answers the same,
  /// so nobody can probe which accounts exist. The e-mail link opens the web site's reset page.
  Future<void> sendPasswordReset(String ident) async {
    try {
      await sb.functions.invoke('password-reset', body: {'ident': ident.trim(), 'redirectTo': AppConfig.webUrl});
    } on FunctionException catch (e) {
      throw toAppError('${e.details ?? e.reasonPhrase ?? ''}');
    }
  }

  Future<void> changePassword(String email, String oldPw, String newPw) async {
    try {
      await sb.auth.signInWithPassword(email: email, password: oldPw);
    } on AuthException {
      throw AppError('BAD_PW', tr('كلمة المرور الحالية غير صحيحة.', 'Current password is wrong.'));
    }
    try {
      await sb.auth.updateUser(UserAttributes(password: newPw));
    } on AuthException catch (e) {
      throw toAppError(e.message);
    }
  }

  Future<void> updateProfile(Map<String, dynamic> cols) => _wrap(() => sb.from('profiles').update(cols).eq('id', uid!));
  Future<void> setFavorites(List<String> ids) => _wrap(() => sb.from('profiles').update({'favorites': ids}).eq('id', uid!));
  Future<void> markRead(List<String> ids) => _wrap(() => sb.from('notifications').update({'read': true}).inFilter('id', ids));

  Future<void> _wrap(Future<dynamic> Function() f) async {
    try {
      await f();
    } on PostgrestException catch (e) {
      throw toAppError(e.message);
    }
  }

  // ---------- booking ----------
  Future<Map<String, dynamic>> createBooking(String depId, List<Map<String, dynamic>> travelers, String? code) async =>
      (await rpc<dynamic>('create_booking', {'p_dep': depId, 'p_travelers': travelers, 'p_code': (code ?? '').isEmpty ? null : code}) as Map).cast<String, dynamic>();

  Future<Map<String, dynamic>> payBooking(String bookingId, String method, String idem, Map<String, dynamic> details) async {
    final r = (await rpc<dynamic>('pay_booking', {'p_booking': bookingId, 'p_method': method, 'p_idem': idem, 'p_details': details}) as Map).cast<String, dynamic>();
    if (r['error'] != null) throw toAppError(r['error'].toString());
    return r;
  }

  Future<dynamic> requestCancel(String bookingId, String reason) => rpc<dynamic>('request_cancel', {'p_booking': bookingId, 'p_reason': reason});
  Future<dynamic> addReview(String bookingId, Map<String, int> ratings, String text) => rpc<dynamic>('add_review', {'p_booking': bookingId, 'p_ratings': ratings, 'p_text': text});

  // ---------- custom trip requests ----------
  Future<String> createTripRequest(Map<String, dynamic> p) async => (await rpc<dynamic>('create_trip_request', {'p': p})).toString();
  Future<dynamic> cancelTripRequest(String id) => rpc<dynamic>('cancel_trip_request', {'p_id': id});
  Future<dynamic> declineOffer(String id) => rpc<dynamic>('decline_offer', {'p_offer': id});
  Future<Map<String, dynamic>> acceptOffer(String id) async => (await rpc<dynamic>('accept_offer', {'p_offer': id}) as Map).cast<String, dynamic>();
  Future<dynamic> sendRequestMessage(String rid, String cid, String text) => rpc<dynamic>('send_request_message', {'p_request': rid, 'p_company': cid, 'p_text': text});
}

/// Server error codes → friendly text (port of cloudMsg() in src/4b-cloud.js).
AppError toAppError(String raw) {
  final m = raw.trim(), code = m.split(':').first.trim(), extra = m.contains(':') ? m.split(':')[1].trim() : '';
  final M = <String, String Function()>{
    'DUPLICATE': () => tr('لديك حجز على نفس الموعد بالفعل ($extra).', 'You already have a booking on this date ($extra).'),
    'NO_SEATS': () => (int.tryParse(extra) ?? 0) > 0 ? tr('المتاح الآن $extra مقاعد فقط.', 'Only $extra seats are left.') : tr('اكتملت المقاعد في هذا الموعد.', 'This date is fully booked.'),
    'DEP_CLOSED': () => tr('هذا الموعد لم يعد متاحًا. اختر موعدًا آخر.', 'This date is no longer available.'),
    'UNAVAILABLE': () => tr('هذه الرحلة غير متاحة للحجز حاليًا.', 'This trip is not available right now.'),
    'SUSPENDED': () => tr('حسابك موقوف.', 'Your account is suspended.'),
    'AUTH': () => tr('سجّل الدخول كعميل لإتمام الحجز.', 'Log in as a customer to book.'),
    'FORBIDDEN': () => tr('غير مسموح.', 'Not allowed.'),
    'NOT_COMPLETED': () => tr('التقييم متاح بعد انتهاء الرحلة فقط.', 'You can review only after the trip ends.'),
    'DUP_REVIEW': () => tr('قيّمت هذا الحجز من قبل.', 'You already reviewed this booking.'),
    'EXPIRED': () => tr('انتهت مهلة حجز المقاعد. ابدأ الحجز من جديد.', 'The seat hold expired. Please start again.'),
    'STATE': () => tr('تمت معالجة هذا الطلب بالفعل.', 'Already processed.'),
    'EMAIL_TAKEN': () => tr('البريد مسجل بالفعل. سجّل الدخول بدلًا من ذلك.', 'This email is already registered. Log in instead.'),
    'PHONE_TAKEN': () => tr('رقم الموبايل ده مسجل بحساب تاني. سجّل الدخول بيه أو استرجع كلمة المرور.', 'This mobile number is already registered. Log in or recover your password.'),
    'WEAK_PASSWORD': () => tr('كلمة المرور ٨ أحرف على الأقل.', 'Password must be at least 8 characters.'),
    'LOCKED': () => tr('محاولات دخول كتير غلط. استنى ربع ساعة أو استرجع كلمة المرور.', 'Too many failed attempts. Wait 15 minutes or reset your password.'),
    'RATE_LIMIT': () => tr('طلبات كتير من نفس الشبكة. حاول تاني بعد شوية.', 'Too many requests from this network. Try again later.'),
    'BAD_PHONE': () => tr('رقم الموبايل غير صحيح.', 'Invalid phone number.'),
    'BAD_NAME': () => tr('الاسم من ٢ إلى ٨٠ حرف.', 'Name must be 2–80 characters.'),
    'BAD_EMAIL': () => tr('اكتب بريدًا صحيحًا.', 'Enter a valid email.'),
    'BAD_TRAVELER': () => tr('بيانات المسافرين غير مكتملة أو طويلة جدًا.', 'Traveller details are incomplete or too long.'),
    'GATEWAY_REQUIRED': () => tr('الدفع الإلكتروني متاح من بوابة الدفع فقط.', 'Payment is only available through the payment gateway.'),
    'BAD_IDEM': () => tr('حدث خطأ في الدفع. حاول تاني.', 'Payment error. Try again.'),
    'SHORT_TEXT': () => tr('اكتب ٢٠ حرف على الأقل.', 'Write at least 20 characters.'),
    'NOT_FOUND': () => tr('غير موجود أو مبقاش متاح.', 'Not found or no longer available.'),
    'MAX_REQUESTS': () => tr('عندك ${AppConfig.maxOpenRequests} طلبات مفتوحة. اقفل أو ألغِ طلب قبل ما تعمل جديد.', 'You already have ${AppConfig.maxOpenRequests} open requests. Close or cancel one first.'),
    'REQ_DEST': () => tr('اختار وجهة واحدة على الأقل، أو "اقترحوا عليّا".', 'Pick at least one destination, or “Suggest one”.'),
    'REQ_DATES': () => tr('التواريخ مش مظبوطة: لازم تبدأ بعد النهارده والنهاية بعد البداية.', 'Dates must start after today and end after they start.'),
    'REQ_PAX': () => tr('فرد بالغ واحد على الأقل، وبحد أقصى ٤٠ مسافر.', 'At least one adult, 40 travellers max.'),
    'REQ_CLOSED': () => tr('الطلب ده مبقاش بيستقبل عروض.', 'This request is no longer receiving offers.'),
    'OFFER_STATE': () => tr('العرض ده مبقاش متاح.', 'This offer is no longer available.'),
    'OFFER_EXPIRED': () => tr('صلاحية العرض ده انتهت. اطلب من الشركة تحدّثه.', 'This offer has expired. Ask the company to update it.'),
    'MSG_TEXT': () => tr('اكتب رسالة (لحد ١٠٠٠ حرف).', 'Write a message (up to 1000 characters).'),
  };
  if (M[code] != null) return AppError(code, M[code]!());
  if (RegExp('Invalid login credentials', caseSensitive: false).hasMatch(m)) return AppError('BAD_LOGIN', tr('اسم المستخدم أو كلمة المرور غير صحيحة.', 'Username or password is incorrect.'));
  if (RegExp('row-level security|permission denied', caseSensitive: false).hasMatch(m)) return AppError('FORBIDDEN', tr('مش مسموح لحسابك بالتعديل ده.', 'Your account isn’t allowed to make this change.'));
  if (RegExp('Failed host lookup|SocketException|network|ClientException', caseSensitive: false).hasMatch(m)) {
    return AppError('NETWORK', tr('مفيش اتصال بالسيرفر. اتأكد من الإنترنت وحاول تاني.', 'Can’t reach the server. Check your connection and try again.'));
  }
  return AppError(code, m.isEmpty ? tr('حدث خطأ غير متوقع.', 'Something went wrong.') : m);
}

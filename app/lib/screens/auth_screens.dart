import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/art.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart' show validPhone;

final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

class _AuthScaffold extends StatelessWidget {
  final String art, title, sub;
  final List<Widget> children;
  const _AuthScaffold({required this.art, required this.title, required this.sub, required this.children});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(slivers: [
          SliverAppBar(
            expandedHeight: 190,
            pinned: true,
            backgroundColor: C.navy,
            foregroundColor: Colors.white,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(fit: StackFit.expand, children: [
                ArtImage(art),
                DecoratedBox(decoration: BoxDecoration(color: C.navy900.withValues(alpha: .45))),
                const Center(child: BrandLogo(height: 54, dark: true)),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
            sliver: SliverList.list(children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(sub, style: const TextStyle(color: C.muted)),
              const SizedBox(height: 20),
              ...children,
            ]),
          ),
        ]),
      );
}

class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  const PasswordField({super.key, required this.controller, required this.label, this.hint, this.validator});
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool show = false;
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        obscureText: !show,
        textDirection: TextDirection.ltr,
        validator: widget.validator,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.hint,
          suffixIcon: IconButton(
            tooltip: show ? tr('إخفاء كلمة المرور', 'Hide password') : tr('إظهار كلمة المرور', 'Show password'),
            icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => show = !show),
          ),
        ),
      );
}

void _afterAuth(BuildContext context, String? next) {
  final st = context.read<AppState>();
  toast(context, tr('أهلًا ${st.me?.firstName ?? ''}', 'Welcome, ${st.me?.firstName ?? ''}'));
  if (next != null && next.startsWith('/')) {
    context.pushReplacement(next);
  } else if (context.canPop()) {
    context.pop();
  } else {
    context.go('/me');
  }
}

/// Port of viewLogin() in src/6-public.js.
class LoginScreen extends StatefulWidget {
  final String? next;
  const LoginScreen({super.key, this.next});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final ident = TextEditingController(), pw = TextEditingController();
  String? err;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    return _AuthScaffold(
      art: 'art:sinai:2',
      title: tr('تسجيل الدخول', 'Log in'),
      sub: tr('ادخل علشان تتابع حجوزاتك.', 'Log in to manage your bookings.'),
      children: [
        Form(
          key: form,
          child: Column(children: [
            TextFormField(
              controller: ident,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              decoration: InputDecoration(labelText: tr('الإيميل أو رقم الموبايل أو اسم المستخدم', 'Email, mobile number or username')),
              validator: (v) => (v ?? '').trim().isEmpty ? tr('مطلوب', 'Required') : null,
            ),
            const SizedBox(height: 12),
            PasswordField(controller: pw, label: tr('كلمة المرور', 'Password'), validator: (v) => (v ?? '').isEmpty ? tr('مطلوب', 'Required') : null),
          ]),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(onPressed: () => context.push(Uri(path: '/forgot', queryParameters: ident.text.trim().isEmpty ? null : {'u': ident.text.trim()}).toString()), child: Text(tr('نسيت كلمة المرور؟', 'Forgot password?'))),
        ),
        if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Callout(icon: Icons.error_outline, tone: Tone.bad, child: Text(err!))),
        BusyButton(
          label: tr('دخول', 'Log in'),
          expand: true,
          onPressed: () async {
            if (!form.currentState!.validate()) return;
            setState(() => err = null);
            try {
              await st.login(ident.text, pw.text);
              if (context.mounted) _afterAuth(context, widget.next);
            } catch (e) {
              setState(() => err = e.toString());
            }
          },
        ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(tr('ما عندكش حساب؟', 'No account?'), style: const TextStyle(color: C.muted)),
          TextButton(onPressed: () => context.pushReplacement(Uri(path: '/register', queryParameters: widget.next == null ? null : {'next': widget.next}).toString()), child: Text(tr('أنشئ حساب', 'Sign up'))),
        ]),
        const SizedBox(height: 8),
        Text(tr('شركات السياحة والإدارة بيدخلوا من لوحة التحكم على الموقع.', 'Tour companies and admins sign in on the web site dashboard.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.faint)),
      ],
    );
  }
}

/// Port of viewRegister(): the customer's login is their e-mail or their mobile number.
class RegisterScreen extends StatefulWidget {
  final String? next;
  const RegisterScreen({super.key, this.next});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController(), pw = TextEditingController();
  String via = 'email';
  bool terms = false, termsErr = false;
  String? err;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    final phoneF = TextFormField(
      controller: phone,
      textDirection: TextDirection.ltr,
      keyboardType: TextInputType.phone,
      decoration: InputDecoration(
        labelText: via == 'phone' ? tr('رقم الموبايل (واتساب)', 'Mobile number (WhatsApp)') : tr('رقم الموبايل (اختياري)', 'Mobile number (optional)'),
        hintText: '01xxxxxxxxx',
        helperText: via == 'phone' ? tr('ده اسم المستخدم بتاعك: هتدخل بيه.', 'This is your username: you log in with it.') : null,
      ),
      validator: (v) => (v ?? '').trim().isEmpty ? (via == 'phone' ? tr('مطلوب', 'Required') : null) : (validPhone(v!) ? null : tr('رقم الموبايل غير صحيح.', 'Invalid phone number.')),
    );
    final emailF = TextFormField(
      controller: email,
      textDirection: TextDirection.ltr,
      keyboardType: TextInputType.emailAddress,
      decoration: InputDecoration(
        labelText: tr('البريد الإلكتروني', 'Email'),
        helperText: via == 'phone' ? tr('مطلوب كمان، علشان التأكيدات والفواتير واسترجاع الحساب.', 'Also required, for confirmations, invoices and account recovery.') : tr('ده اسم المستخدم بتاعك: هتدخل بيه.', 'This is your username: you log in with it.'),
        helperMaxLines: 2,
      ),
      validator: (v) => _emailRe.hasMatch((v ?? '').trim()) ? null : tr('اكتب بريدًا صحيحًا.', 'Enter a valid email.'),
    );
    return _AuthScaffold(
      art: 'art:coast:0',
      title: tr('إنشاء حساب مسافر', 'Create a traveller account'),
      sub: tr('دقيقة واحدة وتقدر تحجز وتتابع رحلاتك.', 'One minute and you can book and track your trips.'),
      children: [
        Text(tr('اسم المستخدم بتاعك هيكون', 'Your username will be'), style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy)),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'email', icon: const Icon(Icons.mail_outline), label: Text(tr('الإيميل', 'My email'))),
            ButtonSegment(value: 'phone', icon: const Icon(Icons.phone_iphone), label: Text(tr('رقم الموبايل', 'Mobile number'))),
          ],
          selected: {via},
          onSelectionChanged: (s) => setState(() => via = s.first),
        ),
        const SizedBox(height: 16),
        Form(
          key: form,
          child: Column(children: [
            TextFormField(controller: name, decoration: InputDecoration(labelText: tr('الاسم بالكامل', 'Full name')), validator: (v) => (v ?? '').trim().length >= 3 ? null : tr('اكتب اسمك بالكامل.', 'Enter your full name.')),
            const SizedBox(height: 12),
            ...(via == 'phone' ? [phoneF, const SizedBox(height: 12), emailF] : [emailF, const SizedBox(height: 12), phoneF]),
            const SizedBox(height: 12),
            PasswordField(controller: pw, label: tr('كلمة المرور', 'Password'), hint: tr('٨ أحرف على الأقل', 'At least 8 characters'), validator: (v) => (v ?? '').length >= 8 ? null : tr('كلمة المرور ٨ أحرف على الأقل.', 'Password must be at least 8 characters.')),
          ]),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: terms,
          onChanged: (v) => setState(() { terms = v == true; termsErr = false; }),
          title: Text(tr('أوافق على الشروط والأحكام', 'I agree to the terms & conditions')),
          subtitle: termsErr ? Text(tr('لازم توافق على الشروط.', 'You must accept the terms.'), style: const TextStyle(color: C.bad)) : null,
          secondary: IconButton(icon: const Icon(Icons.open_in_new, size: 18), onPressed: () => context.push('/page/terms')),
        ),
        if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Callout(icon: Icons.error_outline, tone: Tone.bad, child: Text(err!))),
        BusyButton(
          label: tr('إنشاء الحساب', 'Create account'),
          expand: true,
          onPressed: () async {
            final ok = form.currentState!.validate();
            if (!terms) setState(() => termsErr = true);
            if (!ok || !terms) return;
            setState(() => err = null);
            try {
              await st.register(name: name.text, email: email.text, password: pw.text, phone: phone.text.replaceAll(' ', ''), via: via);
              if (context.mounted) {
                toast(context, tr('تم إنشاء حسابك.', 'Account created.'));
                _afterAuth(context, widget.next);
              }
            } catch (e) {
              setState(() => err = e.toString());
            }
          },
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(tr('عندك حساب؟', 'Have an account?'), style: const TextStyle(color: C.muted)),
          TextButton(onPressed: () => context.pushReplacement(Uri(path: '/login', queryParameters: widget.next == null ? null : {'next': widget.next}).toString()), child: Text(tr('سجّل الدخول', 'Log in'))),
        ]),
      ],
    );
  }
}

/// Password reset by e-mail (src/6d-reset.js). The link in the e-mail opens the web site,
/// where the new password is set; then the customer logs in here with it.
class ForgotScreen extends StatefulWidget {
  final String? initial;
  const ForgotScreen({super.key, this.initial});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  late final ident = TextEditingController(text: widget.initial ?? '');
  bool sent = false;

  @override
  Widget build(BuildContext context) {
    final st = context.read<AppState>();
    return _AuthScaffold(
      art: 'art:nile:2',
      title: tr('نسيت كلمة المرور؟', 'Forgot your password?'),
      sub: tr('اكتب الإيميل أو اسم المستخدم، وهنبعتلك رابط تختار بيه كلمة مرور جديدة.', 'Enter your email or username and we’ll send you a link to choose a new password.'),
      children: sent
          ? [
              Callout(icon: Icons.mark_email_read_outlined, tone: Tone.ok, child: Text(tr('لو الحساب موجود، بعتنا رابط على الإيميل المسجل. الرابط صالح لمدة ساعة، وبيفتح صفحة Travel U علشان تختار كلمة المرور الجديدة، وبعدها ادخل بيها هنا.', 'If the account exists, we sent a link to its email. It works for one hour and opens the Travel U site where you choose the new password; then log in with it here.'))),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => context.pop(), child: Text(tr('رجوع لتسجيل الدخول', 'Back to log in'))),
              TextButton(onPressed: () => setState(() => sent = false), child: Text(tr('جرّب بيانات تانية', 'Try something else'))),
            ]
          : [
              TextField(controller: ident, textDirection: TextDirection.ltr, decoration: InputDecoration(labelText: tr('الإيميل أو اسم المستخدم', 'Email or username'))),
              const SizedBox(height: 8),
              Text(tr('سجلت برقم الموبايل؟ اكتب الإيميل اللي سجلت بيه، أو استرجع الحساب بكود واتساب من الموقع.', 'Signed up with your mobile? Enter the email you registered, or use the WhatsApp code on the web site.'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
              const SizedBox(height: 16),
              BusyButton(
                label: tr('ابعت الرابط', 'Send the link'),
                expand: true,
                onPressed: () async {
                  final v = ident.text.trim();
                  if (v.isEmpty) return toast(context, tr('اكتب الإيميل أو اسم المستخدم.', 'Enter your email or username.'), bad: true);
                  if (validPhone(v)) return toast(context, tr('الاسترجاع بالموبايل متاح من الموقع. أو اكتب الإيميل هنا.', 'Mobile recovery is on the web site. Or enter your email here.'), bad: true);
                  await st.repo.sendPasswordReset(v);
                  setState(() => sent = true);
                },
              ),
            ],
    );
  }
}

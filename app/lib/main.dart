import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/i18n.dart';
import 'core/theme.dart';
import 'data/app_state.dart';
import 'router.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en_GB');
  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseKey);
  final state = AppState();
  runApp(ChangeNotifierProvider.value(value: state, child: TravelUApp(state: state)));
  state.init();
}

class TravelUApp extends StatefulWidget {
  final AppState state;
  const TravelUApp({super.key, required this.state});
  @override
  State<TravelUApp> createState() => _TravelUAppState();
}

class _TravelUAppState extends State<TravelUApp> {
  late final router = buildRouter(widget.state);

  @override
  Widget build(BuildContext context) {
    final st = context.watch<AppState>();
    final ar = Lang.ar;
    return MaterialApp.router(
      title: 'Travel U',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(ar),
      locale: Locale(ar ? 'ar' : 'en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      routerConfig: router,
      builder: (context, child) {
        if (st.loading) return const _Splash();
        if (st.loadError != null && st.trips.isEmpty) return _LoadError(st);
        return child!;
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: C.cream,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BrandLogo(height: 64),
            SizedBox(height: 28),
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6, color: C.teal700)),
          ]),
        ),
      );
}

class _LoadError extends StatelessWidget {
  final AppState st;
  const _LoadError(this.st);
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_rounded, size: 48, color: C.teal700),
              const SizedBox(height: 14),
              Text(tr('تعذر الاتصال بالسيرفر', 'Can’t reach the server'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(st.loadError ?? '', textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
              const SizedBox(height: 18),
              FilledButton(onPressed: st.retry, child: Text(tr('حاول تاني', 'Try again'))),
            ]),
          ),
        ),
      );
}

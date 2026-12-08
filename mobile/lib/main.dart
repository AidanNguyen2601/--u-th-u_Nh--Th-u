import 'core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'core/format.dart';
import 'core/session.dart';
import 'core/ui_prefs.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('vi_VN');
  final ui = UiPrefs();
  await ui.load();
  final s = Session();
  runApp(MultiProvider(
    providers: [ChangeNotifierProvider.value(value: s), ChangeNotifierProvider.value(value: ui)],
    child: const SiamApp(),
  ));
  await s.init();
}

class SiamApp extends StatelessWidget {
  const SiamApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ui = context.watch<UiPrefs>();
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.primary, primary: AppColors.primary, surface: Colors.white);
    return MaterialApp(
      title: 'Siam Brothers · Đấu thầu'.tr,
      debugShowCheckedModeBanner: false,
      locale: Locale(ui.lang),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: AppColors.bg,
        appBarTheme: AppBarTheme(backgroundColor: AppColors.navy, foregroundColor: Colors.white, elevation: 0),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.border)),
        ),
        inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
        useMaterial3: true,
      ),
      // Co chu theo cau hinh nguoi dung
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(ui.textScale)),
        child: child!,
      ),
      // Doi bo mau thi dung lai man hinh de moi cho deu nhan mau moi
      home: KeyedSubtree(
        key: ValueKey('${ui.paletteKey}-${ui.lang}'),
        child: Consumer<Session>(
          builder: (c, s, _) {
            if (s.loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
            return s.loggedIn ? const HomeShell() : const LoginScreen();
          },
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'app_router.dart';
import 'core/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Locale FR par défaut pour intl (dates, monnaies…)
  Intl.defaultLocale = 'fr_FR';
  // Charge les données de formatage FR pour éviter LocaleDataException.
  await initializeDateFormatting('fr_FR');

  runApp(const ProviderScope(child: ImmowinApp()));
}

class ImmowinApp extends ConsumerWidget {
  const ImmowinApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final seed = ref.watch(seedColorProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Immowin',
      theme: buildLight(seed),
      darkTheme: buildDark(seed),
      themeMode: mode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,

      // Localisation (FR prioritaire, EN en fallback)
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('fr'), // au cas où certains widgets ne précisent pas le pays
        Locale('en', 'US'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Force FR par défaut, mais respecte la langue de l’appareil si supportée.
      locale: const Locale('fr', 'FR'),
      localeResolutionCallback: (deviceLocale, supported) {
        if (deviceLocale == null) return const Locale('fr', 'FR');
        // Si la langue de l'appareil est supportée (fr ou en), on l'utilise.
        for (final l in supported) {
          if (l.languageCode == deviceLocale.languageCode) {
            return l;
          }
        }
        // Sinon on retombe sur FR.
        return const Locale('fr', 'FR');
      },
    );
  }
}

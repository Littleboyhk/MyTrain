// TEMPORARY VERIFICATION ENTRYPOINT — delete after the marker check.
//
// Mirrors main() exactly (Supabase.initialize, SharedPreferences,
// GlassQuality, theme, locale) but opens straight onto LiveTrackingScreen so the
// live tracking screen can be reached against the real backend without driving
// the home screen search.
//
//   flutter run -d chrome -t lib/main_live_probe.dart
//
// TRAIN CHOSEN FOR THE PASS-THROUGH + GAP-HANDOFF CASE, from the real PGT live
// board at 21:46 IST on 13-Aug-2026: 16528 KANNUR → YESVANTPUR arrives Palakkad
// Jn 21:57 and departs 22:00, then runs PGT → Kanjikode → Walayar → Ettimadai →
// Madukkarai → Podanur → Coimbatore. Stop, then a chain of pass-throughs that
// the timeline collapses into a gap row, then a stop — i.e. the marker has to
// hand off from a station row to a RailGapRow and back, on the exact stretch in
// the original report, in real time.
//
// The screen's own day selector defaults to TODAY (index 1), which is correct
// here: this train's running instance started today (runDate 13-Aug-2026).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'data/app_settings_controller.dart';
import 'data/language_controller.dart';
import 'data/station_coords.dart';
import 'data/theme_controller.dart';
import 'l10n/app_localizations.dart';
import 'models/train_summary.dart';
import 'screens/live_tracking_screen.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'theme/glass_quality.dart';
import 'widgets/app_text_defaults.dart';
import 'widgets/aurora_background.dart';

const TrainSummary kProbeTrain = TrainSummary(
  number: '16528',
  name: 'YESVANTPUR EXP',
  fromCode: 'CAN',
  fromName: 'KANNUR',
  toCode: 'YPR',
  toName: 'YESVANTPUR JN',
  type: 'MAIL EXPRESS',
  runningDaysMask: '1111111',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GlassQuality.instance.ensureMonitoring();

  StationCoords.tryLoad();

  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      // ignore: deprecated_member_use
      anonKey: SupabaseConfig.anonKey,
    );
    debugPrint('[probe] Supabase configured: ${SupabaseConfig.url}');
  } else {
    debugPrint('[probe] SUPABASE NOT CONFIGURED — no live data will load');
  }

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (e) {
    debugPrint('[probe] prefs unavailable: $e');
  }

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const _ProbeApp(),
    ),
  );
}

class _ProbeApp extends ConsumerWidget {
  const _ProbeApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final language = ref.watch(languageProvider);
    final fontFamily = ref
        .watch(appSettingsProvider.select((s) => s.appFont))
        .googleFamily;
    final reduceEffects = ref.watch(
      appSettingsProvider.select((s) => s.reduceEffects),
    );
    GlassQuality.instance.setReducedEffects(reduceEffects);

    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final effective = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platformBrightness,
    };
    AppColors.palette = effective == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;

    return MaterialApp(
      // Findable window title, so the capture script can foreground this tab.
      title: 'MYTRAIN PROBE 16528',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: AppTheme.themeFor(AppPalette.light, fontFamily: fontFamily),
      darkTheme: AppTheme.themeFor(AppPalette.dark, fontFamily: fontFamily),
      locale: language.locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        // MUST MATCH main.dart. AuroraBackground is the ONLY thing that paints a
        // background anywhere in this app: every Scaffold is
        // `backgroundColor: Colors.transparent`, and the per-screen
        // `Positioned.fill(MeshBackground())` call sites are a documented no-op
        // that renders SizedBox.shrink(). An earlier version of this probe
        // wrapped only AppTextDefaults, and the result was a fully white screen
        // with the station names invisible on it — the times still showed because
        // they carry their own delay colour. If this probe ever renders white
        // again, this wrapper is the first thing to check.
        return AuroraBackground(
          child: AppTextDefaults(child: child ?? const SizedBox.shrink()),
        );
      },
      home: const LiveTrackingScreen(train: kProbeTrain),
    );
  }
}

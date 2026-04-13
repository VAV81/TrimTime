import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'l10n/app_localizations.dart';
import 'screens/auth/auth_wrapper.dart';
import 'providers/auth_provider.dart';
import 'providers/barbers_provider.dart';
import 'providers/appointments_provider.dart';
import 'repositories/auth_repository.dart';
import 'services/supabase_service.dart';
import 'screens/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kProfileMode) {
    _FrameMetricsToLog.start();
  }
  runApp(const SplashApp());
}

/// Лог FPS по монотонным меткам кадров (vsync), а не по настенным часам между редкими
/// вызовами [addTimingsCallback] — иначе после пауз получаются ложные «0 fps» / «0.2 fps».
final class _FrameMetricsToLog {
  _FrameMetricsToLog._();

  static const int _windowUs = 2000000; // 2 с окна по времени движка
  /// Короткий размах (например 0.1 с и 6 кадров) даёт случайный FPS — не печатаем.
  static const int _minSpanUs = 850000;
  static const int _minSamples = 10;

  static final List<_FrameSample> _samples = [];

  static DateTime _lastPrintWall = DateTime.fromMillisecondsSinceEpoch(0);

  static void start() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  static void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      final ts = t.timestampInMicroseconds(FramePhase.vsyncStart);
      _samples.add(
        _FrameSample(
          tsUs: ts,
          buildUs: t.buildDuration.inMicroseconds,
          rasterUs: t.rasterDuration.inMicroseconds,
        ),
      );
    }
    if (_samples.isEmpty) {
      return;
    }
    final newest = _samples.last.tsUs;
    _samples.removeWhere((s) => newest - s.tsUs > _windowUs);

    final nowWall = DateTime.now();
    final minGap = kProfileMode ? 2000 : 1000;
    if (nowWall.difference(_lastPrintWall).inMilliseconds < minGap) {
      return;
    }

    if (_samples.length < 2) {
      _lastPrintWall = nowWall;
      return;
    }

    final spanUs = _samples.last.tsUs - _samples.first.tsUs;
    if (spanUs <= 0) {
      _lastPrintWall = nowWall;
      return;
    }

    if (spanUs < _minSpanUs || _samples.length < _minSamples) {
      _lastPrintWall = nowWall;
      return;
    }

    _lastPrintWall = nowWall;

    final fps = (_samples.length - 1) * 1000000.0 / spanUs;
    var sumB = 0;
    var sumR = 0;
    for (final s in _samples) {
      sumB += s.buildUs;
      sumR += s.rasterUs;
    }
    final n = _samples.length;
    final avgBuildMs = sumB / n / 1000.0;
    final avgRasterMs = sumR / n / 1000.0;

    debugPrint(
      '[FPS] ${fps.clamp(0.0, 999.0).toStringAsFixed(1)} fps | '
      'build ${avgBuildMs.toStringAsFixed(2)} ms | '
      'raster ${avgRasterMs.toStringAsFixed(2)} ms | '
      'n=$n за ${(spanUs / 1000000).toStringAsFixed(2)} s по vsync',
    );
  }
}

final class _FrameSample {
  const _FrameSample({
    required this.tsUs,
    required this.buildUs,
    required this.rasterUs,
  });

  final int tsUs;
  final int buildUs;
  final int rasterUs;
}

Future<Widget> _bootstrapTrimTimeApp() async {
  await initializeDateFormatting('ru_RU', null);

  try {
    await Supabase.initialize(
      url: 'https://uvaxflkatflsekpymhds.supabase.co',
      anonKey:
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV2YXhmbGthdGZsc2VrcHltaGRzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTk3NjE2NzksImV4cCI6MjA3NTMzNzY3OX0.N6s5nUu3d2ywGDQUP5m6yzDad0eBuwxXw2UWnKizxaY',
    );
  } catch (e) {
    print('Supabase не инициализирован: $e');
  }

  final supabaseClient = Supabase.instance.client;
  final supabaseService = SupabaseService(supabaseClient);

  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => AuthProvider(AuthRepository(supabaseClient)),
      ),
      ChangeNotifierProvider(create: (_) => BarbersProvider(supabaseService)),
      ChangeNotifierProvider(
        create: (_) => AppointmentsProvider(supabaseService),
      ),
    ],
    child: const MyApp(),
  );
}

class SplashApp extends StatefulWidget {
  const SplashApp({super.key});

  @override
  State<SplashApp> createState() => _SplashAppState();
}

class _SplashAppState extends State<SplashApp> {
  late final Future<Widget> _initFuture = _bootstrapTrimTimeApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TrimTime',
      theme: ThemeData(primarySwatch: Colors.blue),
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru', '')],
      home: FutureBuilder<Widget>(
        future: _initFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData) {
            return snapshot.data!;
          }
          return const SplashScreen();
        },
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TrimTime',
      theme: ThemeData(primarySwatch: Colors.blue),
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ru', '')],
      home: const AuthWrapper(),
    );
  }
}

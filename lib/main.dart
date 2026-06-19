import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/constants/supabase_constants.dart';
import 'core/services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Status bar style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Validate that --dart-define keys were provided at build time.
  // This crashes immediately with a clear message instead of a cryptic
  // network error deep inside the app.
  SupabaseConstants.assertConfigured();

  // Initialize Supabase using compile-time constants
  await SupabaseService.initialize();

  runApp(
    const ProviderScope(
      child: BangleErpApp(),
    ),
  );
}


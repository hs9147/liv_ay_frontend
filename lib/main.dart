import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:liv_ay_frontend/firebase_options.dart';

import 'core/app_globals.dart';
import 'l10n/app_localizations.dart';
import 'providers/image_styles_provider.dart';
import 'providers/locale_provider.dart';
import 'screens/auth_screen.dart';
import 'services/purchase_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 안드로이드 하단 시스템 내비게이션 바를 앱 배경(검정)에 맞춰 표시
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    systemNavigationBarColor: Colors.black,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // google_mobile_ads / in_app_purchase 는 웹 미지원 — 모바일에서만 초기화
  if (!kIsWeb) {
    await MobileAds.instance.initialize();
    purchaseManager.initialize();
  }

  runApp(const ProviderScope(child: LivAyApp()));
}

class LivAyApp extends ConsumerWidget {
  const LivAyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(imageStylesProvider);
    final locale = ref.watch(localeProvider);
    return MaterialApp(
      title: 'Liv_ay',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        primaryColor: Colors.purpleAccent,
        colorScheme: const ColorScheme.dark(
          primary: Colors.purpleAccent,
          secondary: Colors.cyanAccent,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.black,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF1E1E1E),
          contentTextStyle: const TextStyle(color: Colors.white),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const AuthScreen(),
    );
  }
}

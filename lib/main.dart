import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:liv_ay_frontend/firebase_options.dart';

import 'core/app_colors.dart';
import 'core/app_globals.dart';
import 'l10n/app_localizations.dart';
import 'providers/image_styles_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/self_model_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/auth_screen.dart';
import 'services/deep_link_service.dart';
import 'services/purchase_manager.dart';
import 'services/toss_payment_service.dart';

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

  // 크래시 수집 — Firebase 직후, 나머지 초기화보다 먼저 걸어야 그 초기화가
  // 터지는 것도 잡힌다. Crashlytics는 웹 미지원이라 모바일에서만.
  if (!kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  await DeepLinkService.instance.init();

  // google_mobile_ads / in_app_purchase 는 웹 미지원 — 모바일에서만 초기화
  if (!kIsWeb) {
    await MobileAds.instance.initialize();
    purchaseManager.initialize();
  }

  // 토스 결제창에서 돌아온 주소라면 결과를 챙기고 주소창을 정리한다.
  // (승인은 로그인 이후 MainNavigation에서 이어서 처리)
  TossPaymentService.captureRedirectResult();

  runApp(const ProviderScope(child: LivAyApp()));
}

class LivAyApp extends ConsumerWidget {
  const LivAyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(imageStylesProvider);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    // 어드민 '자체 모델 사용' 저장값을 앱 시작 때 ApiClient에 올린다
    ref.read(selfModelProvider);
    ref.read(selfImageModelsProvider);
    return MaterialApp(
      title: 'Liv_ay',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      themeMode: themeMode,
      theme: ThemeData.light().copyWith(
        scaffoldBackgroundColor: AppColors.light.scaffoldBg,
        primaryColor: AppColors.light.accent,
        colorScheme: ColorScheme.light(
          primary: AppColors.light.accent,
          secondary: AppColors.light.info,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.light.appBarBg,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: AppColors.light.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: IconThemeData(color: AppColors.light.iconPrimary),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: Colors.grey.shade800,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          behavior: SnackBarBehavior.floating,
        ),
        extensions: const [AppColors.light],
      ),
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
      darkTheme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.dark.scaffoldBg,
        primaryColor: AppColors.dark.accent,
        colorScheme: ColorScheme.dark(
          primary: AppColors.dark.accent,
          secondary: AppColors.dark.info,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.dark.appBarBg,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: AppColors.dark.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.dark.cardBg,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          behavior: SnackBarBehavior.floating,
        ),
        extensions: const [AppColors.dark],
      ),
      home: const AuthScreen(),
    );
  }
}

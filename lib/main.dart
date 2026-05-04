import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

// TODO: 터미널에서 'flutterfire configure' 명령어를 실행한 후 아래 주석을 해제하세요.
import 'firebase_options.dart'; 

import 'screens/auth_screen.dart';

void main() async {
  // 1. Flutter 프레임워크 엔진 초기화 보장 (runApp 이전에 비동기 로직을 쓸 때 필수)
  WidgetsFlutterBinding.ensureInitialized();
  
  // 2. Firebase 초기화 (GCP 프로젝트 연동)
  // 실제 프로젝트 환경 세팅이 끝나면 아래 주석을 해제하여 앱 런칭 전 Firebase와 연결합니다.
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 3. Riverpod 상태 관리 적용
  // ProviderScope로 앱의 최상단을 감싸주어야 모든 화면에서 코인/보석 상태를 공유할 수 있습니다.
  runApp(const ProviderScope(child: LivAyApp()));
}

class LivAyApp extends StatelessWidget {
  const LivAyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liv_ay',
      debugShowCheckedModeBanner: false, // 우측 상단 디버그(Debug) 띠 제거
      
      // 4. Liv_ay 전용 글로벌 디자인 테마 적용
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212), // 딥 다크 배경
        primaryColor: Colors.purpleAccent, // 메인 브랜드 컬러
        
        // 포인트 컬러 체계 (버튼, 프로그레스 바 등에 자동 적용)
        colorScheme: const ColorScheme.dark(
          primary: Colors.purpleAccent,
          secondary: Colors.cyanAccent,
        ),
        
        // 모든 화면의 상단 AppBar 공통 디자인
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.black,
          elevation: 0, // 그림자 제거하여 플랫하고 모던하게 연출
          centerTitle: true, // 타이틀 중앙 정렬
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        
        // 스낵바(알림창) 공통 디자인
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF1E1E1E),
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          behavior: SnackBarBehavior.floating, // 화면 하단에서 살짝 떠오르는 형태
        ),
      ),
      
      // 5. 앱 실행 시 가장 먼저 보여줄 화면 (로그인 화면)
      home: const AuthScreen(),
    );
  }
}
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'app_globals.dart';
import '../screens/auth_screen.dart';

/// 현재 로그인 상태인지 확인한다(화면 전환 없이 조회만).
bool isLoggedIn() => FirebaseAuth.instance.currentUser != null;

/// 로그인이 필요한 액션 직전에 호출한다. 이미 로그인 상태면 즉시 true를 반환하고,
/// 아니면 로그인 화면을 띄운 뒤 로그인 성공 시 true, 취소 시 false를 반환한다.
Future<bool> ensureLoggedIn() async {
  if (isLoggedIn()) return true;
  final nav = navigatorKey.currentState;
  if (nav == null) return false;
  final loggedIn = await nav.push<bool>(
    MaterialPageRoute(builder: (_) => const AuthScreen(canDismiss: true)),
  );
  return loggedIn == true;
}

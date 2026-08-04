import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../core/auth_guard.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../services/purchase_manager.dart';
import '../widgets/banner_ad_widget.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'content_creation_hub.dart';
import 'store_screen.dart';
import 'mypage_menu.dart';

class MainNavigation extends ConsumerStatefulWidget {
  const MainNavigation({super.key});

  @override
  ConsumerState<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends ConsumerState<MainNavigation> {
  int _currentIndex = 0;
  final List<Widget> _screens = [
    const HomeScreen(),
    const ContentCreationHubScreen(),
    const StoreScreen(),
    const MypageMenu(),
  ];

  @override
  void initState() {
    super.initState();
    // 토스 결제창에서 돌아온 직후면 승인을 이어서 처리한다(웹 결제 전용).
    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => purchaseManager.completePendingWebPayment(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    if (user.hasPendingWithdraw) {
      return const _WithdrawPendingScreen();
    }
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const BannerAdWidget(),
          BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (i) async {
              // 마이페이지는 계정 정보 전체가 로그인을 전제로 하므로 진입 전에 로그인부터 요구한다.
              if (i == 3 && !isLoggedIn() && !await ensureLoggedIn()) return;
              if (mounted) setState(() => _currentIndex = i);
            },
            type: BottomNavigationBarType.fixed,
            backgroundColor: context.colors.appBarBg,
            selectedItemColor: context.colors.accent,
            unselectedItemColor: context.colors.textTertiary,
            items: [
              BottomNavigationBarItem(icon: const Icon(Icons.home), label: AppLocalizations.of(context).navHome),
              BottomNavigationBarItem(icon: const Icon(Icons.edit), label: AppLocalizations.of(context).navCreator),
              BottomNavigationBarItem(icon: const Icon(Icons.store), label: AppLocalizations.of(context).navStore),
              BottomNavigationBarItem(icon: const Icon(Icons.person), label: AppLocalizations.of(context).navProfile),
            ],
          ),
        ],
      ),
    );
  }
}

class _WithdrawPendingScreen extends ConsumerWidget {
  const _WithdrawPendingScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.colors.cardBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.account_circle_outlined, color: context.colors.textDisabled, size: 80),
                const SizedBox(height: 24),
                Text(
                  AppLocalizations.of(context).navDeletionPending,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context).navDeletionPendingDesc,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 14),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: context.colors.border),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const AuthScreen()),
                          (route) => false,
                        );
                      }
                    },
                    child: Text(AppLocalizations.of(context).navLogout, style: TextStyle(color: context.colors.textSecondary)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      try {
                        await apiClient.cancelWithdraw();
                        await ref.read(userProvider.notifier).fetchMe();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(AppLocalizations.of(context).navCancelDeletionError)),
                          );
                        }
                      }
                    },
                    child: Text(AppLocalizations.of(context).navCancelDeletion, style: TextStyle(color: context.colors.textPrimary)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import 'auth_screen.dart';
import 'home_screen.dart';
import 'content_creation_hub.dart';
import 'store_screen.dart';
import 'profile_menu_screen.dart';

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
    const ProfileMenuScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    if (user.hasPendingWithdraw) {
      return const _WithdrawPendingScreen();
    }
    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.black,
        selectedItemColor: Colors.purpleAccent,
        unselectedItemColor: Colors.white54,
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.home), label: AppLocalizations.of(context).navHome),
          BottomNavigationBarItem(icon: const Icon(Icons.edit), label: AppLocalizations.of(context).navCreator),
          BottomNavigationBarItem(icon: const Icon(Icons.store), label: AppLocalizations.of(context).navStore),
          BottomNavigationBarItem(icon: const Icon(Icons.person), label: AppLocalizations.of(context).navProfile),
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
      backgroundColor: const Color(0xFF1E1E2C),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.account_circle_outlined, color: Colors.white38, size: 80),
                const SizedBox(height: 24),
                Text(
                  AppLocalizations.of(context).navDeletionPending,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.of(context).navDeletionPendingDesc,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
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
                    child: Text(AppLocalizations.of(context).navLogout, style: const TextStyle(color: Colors.white70)),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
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
                    child: Text(AppLocalizations.of(context).navCancelDeletion, style: const TextStyle(color: Colors.white)),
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

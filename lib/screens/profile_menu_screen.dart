import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';
import 'my_page_screen.dart';
import 'creator_dashboard.dart';
import 'transactions_screen.dart';

class ProfileMenuScreen extends ConsumerWidget {
  const ProfileMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('프로필'),
        backgroundColor: Colors.black,
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _buildMenuItem(
            context,
            icon: Icons.person_outline,
            title: '마이페이지',
            subtitle: '프로필, 성인 인증, 회원 탈퇴',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyPageScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          if (user.isProCreator) ...[
            _buildMenuItem(
              context,
              icon: Icons.dashboard_outlined,
              title: 'PRO 크리에이터 스튜디오',
              subtitle: '수익 현황, 정산 신청',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreatorDashboard()),
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
          ],
          _buildMenuItem(
            context,
            icon: Icons.receipt_long_outlined,
            title: '거래 내역',
            subtitle: '코인, 보석, 구매 내역',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TransactionsScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.purpleAccent, size: 28),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Colors.white54, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right, color: Colors.white38),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      onTap: onTap,
    );
  }
}

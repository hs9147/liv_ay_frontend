import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../providers/creator_provider.dart';
import '../screens/media_library_screen.dart';

/// 홈·창작·상점·프로필 공통 AppBar 우측 영역:
/// 미디어 보관함 아이콘(선택) + 🪙 코인 + 💎 젬 + 💰 캐시(PRO 크리에이터만)
class CommonAppBarActions extends ConsumerWidget {
  const CommonAppBarActions({super.key, this.showLibraryIcon = false});

  final bool showLibraryIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final cash = user.isProCreator
        ? (ref.watch(cashBalanceProvider).value ?? 0)
        : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLibraryIcon)
          IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: AppLocalizations.of(context).mediaLibraryTooltip,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MediaLibraryScreen()),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(right: 12.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '🪙 ',
                style: TextStyle(fontSize: 13),
              ),
              Text(
                '${user.coins}',
                style: TextStyle(
                    color: context.colors.warning,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
              const SizedBox(width: 8),
              const Text(
                '💎 ',
                style: TextStyle(fontSize: 13),
              ),
              Text(
                '${user.gems}',
                style: TextStyle(
                    color: context.colors.info,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
              if (user.isProCreator) ...[
                const SizedBox(width: 8),
                Text(
                  '💰 $cash',
                  style: TextStyle(
                      color: context.colors.warning,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

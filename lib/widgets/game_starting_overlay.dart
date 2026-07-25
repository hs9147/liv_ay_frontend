import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 게임 시작(첫 장면 생성 대기) 중 표시하는 커버 이미지 + 메시지 + 중앙 로딩.
/// 싱글: 전체 화면(GameStartingScreen)으로, 멀티: 기존 화면 Stack 위에 겹쳐 사용.
class GameStartingOverlay extends StatelessWidget {
  final String? coverImageUrl;
  final bool isResume;  // 이어하기 여부

  const GameStartingOverlay({
    super.key,
    this.coverImageUrl,
    this.isResume = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (coverImageUrl != null && coverImageUrl!.isNotEmpty)
          CachedNetworkImage(
            imageUrl: coverImageUrl!,
            fit: BoxFit.cover,
            errorWidget: (_, __, ___) => ColoredBox(color: context.colors.scaffoldBg),
          )
        else
          ColoredBox(color: context.colors.scaffoldBg),
        Container(color: Colors.black.withValues(alpha: 0.55)),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: context.colors.accent),
              const SizedBox(height: 16),
              Text(
                isResume
                    ? AppLocalizations.of(context).gameResumeLoading
                    : AppLocalizations.of(context).gameFirstSceneLoading,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 싱글플레이 게임 시작 시 첫 장면 생성 완료 전까지 표시하는 전체 화면.
class GameStartingScreen extends StatelessWidget {
  final String? coverImageUrl;
  final bool isResume;

  const GameStartingScreen({
    super.key,
    this.coverImageUrl,
    this.isResume = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameStartingOverlay(
        coverImageUrl: coverImageUrl,
        isResume: isResume,
      ),
    );
  }
}

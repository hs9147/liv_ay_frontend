import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/self_model_provider.dart';

/// 어드민에게만 보이는 '자체 모델 사용' 스위치. 켜면 게임 AI·이미지·음성을 자체 서버로.
/// 서버의 /admin/self-model이 403이면(어드민 아님) 아무것도 그리지 않는다.
class AdminSelfModelTile extends ConsumerStatefulWidget {
  const AdminSelfModelTile({super.key});

  @override
  ConsumerState<AdminSelfModelTile> createState() => _AdminSelfModelTileState();
}

class _AdminSelfModelTileState extends ConsumerState<AdminSelfModelTile> {
  Map<String, dynamic>? _status;
  bool _failed = false; // 어드민 여부와 상관없는 실패(네트워크·CORS 등)

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final st = await ref.read(apiClientProvider).getSelfModelStatus();
      if (mounted) {
        setState(() {
          _status = st;
          _failed = false;
        });
      }
    } on DioException catch (e) {
      final err = e.error;
      final denied =
          err is ApiException &&
          (err.statusCode == 403 || err.statusCode == 404);
      if (!mounted) return;
      // 어드민이 아니거나 서버가 이 기능을 모르면 칸을 숨긴다. 그 밖의 실패로 숨기면
      // 켜 둔 스위치를 끌 수 없게 되므로(2026-11-26 웹 CORS 실측) 실패 문구와 함께 남긴다.
      setState(() {
        if (denied) {
          _status = null;
          _failed = false;
        } else {
          _failed = true;
        }
      });
    }
  }

  String _llmLine(AppLocalizations l10n, Map<String, dynamic> st) {
    if (st['configured'] != true) return l10n.adminSelfModelNotConfigured;
    if (st['reachable'] != true) return l10n.adminSelfModelUnreachable;
    if (st['model_ready'] != true) return l10n.adminSelfModelModelMissing;
    return l10n.adminSelfModelReady('${st['model']}');
  }

  String _state(AppLocalizations l10n, Object? part) {
    final p = part is Map ? part : const {};
    if (p['configured'] != true) return l10n.adminSelfModelStateNotSet;
    return p['reachable'] == true
        ? l10n.adminSelfModelStateReady
        : l10n.adminSelfModelStateOff;
  }

  /// LLM 상태 한 줄 + 이미지·음성 상태 한 줄
  String _subtitle(AppLocalizations l10n, Map<String, dynamic> st) =>
      '${_llmLine(l10n, st)}\n${l10n.adminSelfModelExtras(_state(l10n, st['image']), _state(l10n, st['tts']))}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = ref.watch(selfModelProvider);
    final st = _status;
    if (st == null && !(_failed && enabled)) return const SizedBox.shrink();
    return Column(
      children: [
        SwitchListTile(
          secondary: Icon(Icons.memory, color: context.colors.accent, size: 28),
          title: Text(
            l10n.adminSelfModelTitle,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            st == null || _failed
                ? l10n.adminSelfModelStatusFailed
                : _subtitle(l10n, st),
            style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
          ),
          value: enabled,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
          onChanged: (v) async {
            await ref.read(selfModelProvider.notifier).setEnabled(v);
            _refresh();
          },
        ),
        Divider(color: context.colors.divider, height: 1),
      ],
    );
  }
}

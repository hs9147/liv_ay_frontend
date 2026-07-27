import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/locale_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/user_provider.dart';
import '../services/audio_manager.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late double _bgmVolume;
  late double _sfxVolume;
  bool _langSaving = false;
  bool _notiSaving = false;

  @override
  void initState() {
    super.initState();
    final audio = ref.read(audioManagerProvider);
    _bgmVolume = audio.bgmVolume;
    _sfxVolume = audio.sfxVolume;
    audio.ensureLoaded().then((_) {
      if (mounted) {
        setState(() {
          _bgmVolume = audio.bgmVolume;
          _sfxVolume = audio.sfxVolume;
        });
      }
    });
  }

  Future<void> _setLanguage({String? uiLanguage, String? gameLanguage}) async {
    setState(() => _langSaving = true);
    try {
      await apiClient.patchLanguage(
          uiLanguage: uiLanguage, gameLanguage: gameLanguage);
      ref.read(userProvider.notifier).updateLanguage(
          uiLanguage: uiLanguage, gameLanguage: gameLanguage);
      if (uiLanguage != null) {
        await ref.read(localeProvider.notifier).setLocale(Locale(uiLanguage));
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).settingsSaveFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).settingsSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _langSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final audio = ref.read(audioManagerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).settingsTitle),
        backgroundColor: context.colors.appBarBg,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        children: [
          // ── 알림 ───────────────────────────────────────────
          _SectionHeader(
            icon: Icons.notifications_outlined,
            title: AppLocalizations.of(context).settingsNotificationSection,
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).settingsNotificationLabel,
                        style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppLocalizations.of(context).settingsNotificationDesc,
                        style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (_notiSaving)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: context.colors.textTertiary),
                  )
                else
                  Switch(
                    value: user.notificationsEnabled,
                    activeColor: context.colors.accent,
                    onChanged: (v) => _toggleNotification(v),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── 테마 ───────────────────────────────────────────
          _SectionHeader(
            icon: Icons.palette_outlined,
            title: AppLocalizations.of(context).settingsThemeSection,
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).settingsThemeLabel,
                  style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
                ),
                const SizedBox(height: 10),
                _ThemeToggle(
                  mode: ref.watch(themeModeProvider),
                  onChanged: (mode) {
                    ref.read(themeModeProvider.notifier).setThemeMode(mode);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── 언어 ───────────────────────────────────────────
          Row(
            children: [
              Icon(Icons.language_outlined,
                  color: context.colors.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).settingsLanguageSection,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_langSaving) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: context.colors.textTertiary),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LangSection(
                  label: 'UI',
                  current: user.uiLanguage,
                  saving: _langSaving,
                  onSelect: (code) => _setLanguage(uiLanguage: code),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Divider(color: context.colors.divider, height: 1),
                ),
                _LangSection(
                  label: AppLocalizations.of(context).settingsGameplayLabel,
                  current: user.gameLanguage,
                  saving: _langSaving,
                  onSelect: (code) => _setLanguage(gameLanguage: code),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── 음량 ───────────────────────────────────────────
          _SectionHeader(icon: Icons.volume_up_outlined, title: AppLocalizations.of(context).settingsVolumeSection),
          const SizedBox(height: 10),
          _SettingsCard(
            child: Column(
              children: [
                _VolumeRow(
                  icon: Icons.music_note_outlined,
                  label: 'BGM',
                  value: _bgmVolume,
                  onChanged: (v) {
                    setState(() => _bgmVolume = v);
                    audio.setBgmVolume(v);
                  },
                ),
                const SizedBox(height: 4),
                _VolumeRow(
                  icon: Icons.graphic_eq,
                  label: AppLocalizations.of(context).settingsSfxLabel,
                  value: _sfxVolume,
                  onChanged: (v) {
                    setState(() => _sfxVolume = v);
                    audio.setSfxVolume(v);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Future<void> _toggleNotification(bool enable) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.dialogBg,
        title: Text(
          enable ? l10n.settingsNotificationConsentTitle : l10n.settingsNotificationRevokeTitle,
          style: TextStyle(color: ctx.colors.textPrimary),
        ),
        content: Text(
          enable ? l10n.settingsNotificationConsentBody : l10n.settingsNotificationRevokeBody,
          style: TextStyle(color: ctx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.confirm, style: TextStyle(color: ctx.colors.textPrimary)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _notiSaving = true);
    try {
      await apiClient.patchNotifications(enable);
      ref.read(userProvider.notifier).updateNotifications(enable);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _notiSaving = false);
    }
  }
}

// ── 섹션 헤더 ────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: context.colors.accent, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

// ── 설정 카드 ─────────────────────────────────────────────────────

class _SettingsCard extends StatelessWidget {
  final Widget child;
  const _SettingsCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

// ── 볼륨 슬라이더 행 ─────────────────────────────────────────────

class _VolumeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _VolumeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: context.colors.iconSecondary, size: 18),
        const SizedBox(width: 8),
        SizedBox(
          width: 52,
          child: Text(label,
              style: TextStyle(color: context.colors.textSecondary, fontSize: 14)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape:
                  const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape:
                  const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value,
              onChanged: onChanged,
              activeColor: context.colors.accent,
              inactiveColor: context.colors.border,
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

// ── 언어 선택 섹션 ────────────────────────────────────────────────

class _LangSection extends StatelessWidget {
  static const _langs = [
    ('ko', '한국어', '🇰🇷'),
    ('en', 'English', '🇺🇸'),
    ('ja', '日本語', '🇯🇵'),
    ('zh', '中文', '🇨🇳'),
  ];

  final String label;
  final String current;
  final bool saving;
  final ValueChanged<String> onSelect;

  const _LangSection({
    required this.label,
    required this.current,
    required this.saving,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: TextStyle(color: context.colors.textTertiary, fontSize: 12)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _langs.map((lang) {
            final (code, name, flag) = lang;
            final selected = current == code;
            return GestureDetector(
              onTap: saving ? null : () => onSelect(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected
                      ? context.colors.accent.withOpacity(0.15)
                      : context.colors.cardBgElevated,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected
                        ? context.colors.accent
                        : context.colors.divider,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(flag, style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: TextStyle(
                        color: selected
                            ? context.colors.accent
                            : context.colors.textTertiary,
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ── 테마 토글 ─────────────────────────────────────────────────────

class _ThemeToggle extends StatelessWidget {
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;
  const _ThemeToggle({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = [
      (ThemeMode.light, Icons.light_mode, l10n.settingsThemeLight),
      (ThemeMode.system, Icons.brightness_auto, l10n.settingsThemeSystem),
      (ThemeMode.dark, Icons.dark_mode, l10n.settingsThemeDark),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final (value, icon, label) = option;
        final selected = mode == value;
        return GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? context.colors.accent.withOpacity(0.15)
                  : context.colors.cardBgElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? context.colors.accent : context.colors.divider,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15,
                    color: selected ? context.colors.accent : context.colors.textTertiary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? context.colors.accent : context.colors.textTertiary,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

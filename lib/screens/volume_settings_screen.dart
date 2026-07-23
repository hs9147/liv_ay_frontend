import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../services/audio_manager.dart';

class VolumeSettingsScreen extends ConsumerStatefulWidget {
  const VolumeSettingsScreen({super.key});

  @override
  ConsumerState<VolumeSettingsScreen> createState() =>
      _VolumeSettingsScreenState();
}

class _VolumeSettingsScreenState extends ConsumerState<VolumeSettingsScreen> {
  late double _bgmVolume;
  late double _sfxVolume;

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

  @override
  Widget build(BuildContext context) {
    final audio = ref.read(audioManagerProvider);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.volumeSettingsTitle),
        backgroundColor: context.colors.appBarBg,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        children: [
          _VolumeRow(
            icon: Icons.music_note_outlined,
            label: 'BGM',
            subtitle: l10n.volumeBgmSubtitle,
            value: _bgmVolume,
            onChanged: (v) {
              setState(() => _bgmVolume = v);
              audio.setBgmVolume(v);
            },
          ),
          const SizedBox(height: 32),
          _VolumeRow(
            icon: Icons.volume_up_outlined,
            label: l10n.volumeSfxLabel,
            subtitle: l10n.volumeSfxSubtitle,
            value: _sfxVolume,
            onChanged: (v) {
              setState(() => _sfxVolume = v);
              audio.setSfxVolume(v);
            },
          ),
        ],
      ),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final double value;
  final ValueChanged<double> onChanged;

  const _VolumeRow({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: context.colors.accent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(
              '${(value * 100).round()}%',
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
                fontFeatures: const [],
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
          ),
          child: Slider(
            value: value,
            onChanged: onChanged,
            activeColor: context.colors.accent,
            inactiveColor: context.colors.border,
          ),
        ),
      ],
    );
  }
}

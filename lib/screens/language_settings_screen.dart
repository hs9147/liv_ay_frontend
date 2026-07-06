import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/locale_provider.dart';
import '../providers/user_provider.dart';

class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState
    extends ConsumerState<LanguageSettingsScreen> {
  static const _supported = [
    _Lang('ko', '한국어', '🇰🇷'),
    _Lang('en', 'English', '🇺🇸'),
    _Lang('ja', '日本語', '🇯🇵'),
    _Lang('zh', '中文', '🇨🇳'),
  ];

  late String _uiLanguage;
  late String _gameLanguage;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _uiLanguage = user.uiLanguage;
    _gameLanguage = user.gameLanguage;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await apiClient.patchLanguage(
        uiLanguage: _uiLanguage,
        gameLanguage: _gameLanguage,
      );
      ref
          .read(userProvider.notifier)
          .updateLanguage(uiLanguage: _uiLanguage, gameLanguage: _gameLanguage);
      await ref.read(localeProvider.notifier).setLocale(Locale(_uiLanguage));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).langSettingsSaved)),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).authGenericError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).authGenericError)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).langSettingsTitle),
        backgroundColor: context.colors.appBarBg,
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text(
                AppLocalizations.of(context).save,
                style: TextStyle(color: context.colors.accent, fontSize: 15),
              ),
            ),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _SectionHeader(
            icon: Icons.phone_android_outlined,
            title: AppLocalizations.of(context).langSettingsUiLanguage,
            subtitle: AppLocalizations.of(context).profileLanguageSettingsSubtitle,
          ),
          ..._supported.map(
            (lang) => _LanguageTile(
              lang: lang,
              selected: _uiLanguage == lang.code,
              onTap: () => setState(() => _uiLanguage = lang.code),
            ),
          ),
          Divider(color: context.colors.divider, height: 24),
          _SectionHeader(
            icon: Icons.auto_stories_outlined,
            title: AppLocalizations.of(context).langSettingsGameLanguage,
            subtitle: AppLocalizations.of(context).langSettingsGameLanguageSub,
          ),
          ..._supported.map(
            (lang) => _LanguageTile(
              lang: lang,
              selected: _gameLanguage == lang.code,
              onTap: () => setState(() => _gameLanguage = lang.code),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Lang {
  final String code;
  final String label;
  final String flag;
  const _Lang(this.code, this.label, this.flag);
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          Icon(icon, color: context.colors.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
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
        ],
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final _Lang lang;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageTile({
    required this.lang,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Text(lang.flag, style: const TextStyle(fontSize: 22)),
      title: Text(
        lang.label,
        style: TextStyle(
          color: selected ? context.colors.textPrimary : context.colors.textSecondary,
          fontSize: 15,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: selected
          ? Icon(Icons.check_circle, color: context.colors.accent)
          : Icon(Icons.radio_button_unchecked, color: context.colors.textDisabled),
    );
  }
}

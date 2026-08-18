import '../l10n/app_localizations.dart';

/// 팸(FAM) 표기. 1,000팸부터는 초팸(CHO-FAM)으로 바꿔 보여준다.
/// 1,000팸 = 1초팸이며, 소수점은 둘째 자리까지 두고 뒤의 0은 떼어낸다.
String formatFam(AppLocalizations l10n, int fam) {
  if (fam < 1000) return '$fam${l10n.unitFam}';

  final trimmed = (fam / 1000)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return '$trimmed${l10n.unitChoFam}';
}

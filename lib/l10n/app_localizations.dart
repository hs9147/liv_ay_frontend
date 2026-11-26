import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Supported: ko · en · ja · zh
/// Usage: final l10n = AppLocalizations.of(context);
class AppLocalizations {
  AppLocalizations(this.locale);
  final Locale locale;

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    _AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static const List<Locale> supportedLocales = [
    Locale('ko'),
    Locale('en'),
    Locale('ja'),
    Locale('zh'),
  ];

  String _t(String key) =>
      _l[locale.languageCode]?[key] ?? _l['ko']![key] ?? key;

  String _f(String key, Map<String, String> args) {
    var s = _t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  /// 백엔드 구조화 에러 코드(ApiException.code)를 로컬라이즈된 문자열로 변환.
  /// 아직 코드가 매핑되지 않은 경우(마이그레이션 전 원문 메시지 등) null을 반환하며,
  /// 호출부는 `?? apiException.message`로 원문 폴백을 사용한다.
  String? errorMessageOrNull(String code, [Map<String, dynamic> params = const {}]) {
    final key = 'error_$code';
    final template = _l[locale.languageCode]?[key] ?? _l['ko']?[key];
    if (template == null) return null;
    var s = template;
    params.forEach((k, v) => s = s.replaceAll('{$k}', v.toString()));
    return s;
  }

  // ── Common ────────────────────────────────────────────────────────────────
  String get cancel => _t('cancel');
  String model3d(String key) => _t('model3d_$key');
  String model3dError(String code) => _l[locale.languageCode]?['model3d_error_$code'] ??
    _l['ko']?['model3d_error_$code'] ?? errorMessageOrNull(code) ?? code;
  String get confirm => _t('confirm');
  String get delete => _t('delete');
  String get close => _t('close');
  String get homeWorkIntroPlayButton => _t('homeWorkIntroPlayButton');
  String get save => _t('save');
  String get retry => _t('retry');
  String get none => _t('none');
  String get later => _t('later');
  String get complete => _t('complete');
  String get allowed => _t('allowed');
  String get denied => _t('denied');
  String get possible => _t('possible');
  String get impossible => _t('impossible');
  String get public => _t('public');
  String get private => _t('private');

  // ── Moderation ──────────────────────────────────────────────────────────────
  String get moderationBlockedTitle => _t('moderationBlockedTitle');
  String get moderationBlockedDesc => _t('moderationBlockedDesc');
  String get moderationCategoryProfanity => _t('moderationCategoryProfanity');
  String get moderationCategoryPersonalInfo =>
      _t('moderationCategoryPersonalInfo');
  String get moderationCategoryCopyright =>
      _t('moderationCategoryCopyright');
  String get moderationCategorySexual => _t('moderationCategorySexual');
  String get moderationCategoryViolence => _t('moderationCategoryViolence');
  String get moderationCategoryPolitics => _t('moderationCategoryPolitics');
  String get moderationCategoryHate => _t('moderationCategoryHate');
  String get moderationCategorySelfHarm =>
      _t('moderationCategorySelfHarm');
  String get moderationCategoryCrime => _t('moderationCategoryCrime');

  // ── Navigation Bar ──────────────────────────────────────────────────────────
  String get navHome => _t('navHome');
  String get navCreator => _t('navCreator');
  String get navStore => _t('navStore');
  String get navProfile => _t('navProfile');
  String get navDeletionPending => _t('navDeletionPending');
  String get navDeletionPendingDesc => _t('navDeletionPendingDesc');
  String get navLogout => _t('navLogout');
  String get navCancelDeletion => _t('navCancelDeletion');
  String get navCancelDeletionError => _t('navCancelDeletionError');

  // ── Usage Screen ─────────────────────────────────────────────────────────────
  String get usageAppbarTitle => _t('usageAppbarTitle');
  String get usageLoadError => _t('usageLoadError');
  String get usageLabelGameTurns => _t('usageLabelGameTurns');
  String get usageLabelImageGen => _t('usageLabelImageGen');
  String get usageLabelEval => _t('usageLabelEval');
  String get usageLabelExtract => _t('usageLabelExtract');
  String usageDailyLabel(String date) => _f('usageDailyLabel', {'date': date});
  String get usageDailyReset => _t('usageDailyReset');
  String get usageGradeUser => _t('usageGradeUser');
  String get usageGradeCreator => _t('usageGradeCreator');
  String get usageGradeProUser => _t('usageGradeProUser');
  String get usageGradeProCreator => _t('usageGradeProCreator');

  // ── Transactions Screen ───────────────────────────────────────────────────────
  String get transAppbarTitle => _t('transAppbarTitle');
  String get transEmpty => _t('transEmpty');
  String get transDailyBonus => _t('transDailyBonus');
  String get transPlayMission => _t('transPlayMission');
  String get transTutorialMission => _t('transTutorialMission');
  String get transAdWatch => _t('transAdWatch');
  String get transGameTurn => _t('transGameTurn');
  String get transGemToCoin => _t('transGemToCoin');
  String get transPurchase => _t('transPurchase');
  String get transCreatorRevenue => _t('transCreatorRevenue');
  String get transCashout => _t('transCashout');

  // ── My Page Screen ────────────────────────────────────────────────────────────
  String get myPageAppbarTitle => _t('myPageAppbarTitle');
  String get myPageNicknameEmpty => _t('myPageNicknameEmpty');
  String myPageCoinsGems(String coins, String gems) =>
      _f('myPageCoinsGems', {'coins': coins, 'gems': gems});
  String get myPageNicknameTooltip => _t('myPageNicknameTooltip');
  String get myPageAdultVerifTitle => _t('myPageAdultVerifTitle');
  String get myPageAdultVerifComplete => _t('myPageAdultVerifComplete');
  String get myPageAdultVerifIncomplete => _t('myPageAdultVerifIncomplete');
  String get myPageVerifyButton => _t('myPageVerifyButton');
  String get myPageNsfwTitle => _t('myPageNsfwTitle');
  String get myPageNsfwDesc => _t('myPageNsfwDesc');
  String get myPageLogoutTitle => _t('myPageLogoutTitle');
  String get myPageWithdrawTitle => _t('myPageWithdrawTitle');
  String get myPageWithdrawDesc => _t('myPageWithdrawDesc');
  String myPageWithdrawCancelTitle(String date) =>
      _f('myPageWithdrawCancelTitle', {'date': date});
  String get myPageWithdrawCancelDesc => _t('myPageWithdrawCancelDesc');
  String get myPageLogoutConfirm => _t('myPageLogoutConfirm');
  String get myPageNicknameDialogTitle => _t('myPageNicknameDialogTitle');
  String get myPageNicknameHint => _t('myPageNicknameHint');
  String get myPageChangeButton => _t('myPageChangeButton');
  String get myPageNicknameChanged => _t('myPageNicknameChanged');
  String get myPageNicknameChangeFailed => _t('myPageNicknameChangeFailed');
  String get myPageNsfwChangeFailed => _t('myPageNsfwChangeFailed');
  String get myPageAdultDialogTitle => _t('myPageAdultDialogTitle');
  String get myPageAdultDialogContent => _t('myPageAdultDialogContent');
  String get myPageAgreeButton => _t('myPageAgreeButton');
  String get myPageDisagreeButton => _t('myPageDisagreeButton');

  // ── Linked Accounts Screen ────────────────────────────────────────────────────
  String linkedUnlinkTitle(String label) =>
      _f('linkedUnlinkTitle', {'label': label});
  String linkedUnlinkContent(String label) =>
      _f('linkedUnlinkContent', {'label': label});
  String get linkedUnlinkButton => _t('linkedUnlinkButton');
  String linkedUnlinkSuccess(String label) =>
      _f('linkedUnlinkSuccess', {'label': label});
  String get linkedGoogleSuccess => _t('linkedGoogleSuccess');
  String linkedGoogleError(String err) => _f('linkedGoogleError', {'err': err});
  String get linkedAppleSuccess => _t('linkedAppleSuccess');
  String linkedAppleError(String err) => _f('linkedAppleError', {'err': err});
  String get linkedEmailSuccess => _t('linkedEmailSuccess');
  String get linkedPhoneSuccess => _t('linkedPhoneSuccess');
  String linkedPhoneVerifCodeSent(String phone) =>
      _f('linkedPhoneVerifCodeSent', {'phone': phone});
  String get linkedPhoneVerified => _t('linkedPhoneVerified');
  String get linkedInvalidCode => _t('linkedInvalidCode');
  String get linkedEmailTitle => _t('linkedEmailTitle');
  String get linkedEmailField => _t('linkedEmailField');
  String get linkedPasswordField => _t('linkedPasswordField');
  String get linkedLinkButton => _t('linkedLinkButton');
  String get linkedPhoneTitle => _t('linkedPhoneTitle');
  String get linkedPhoneField => _t('linkedPhoneField');
  String get linkedPhoneFormat => _t('linkedPhoneFormat');
  String get linkedCodeField => _t('linkedCodeField');
  String get linkedVerifyButton => _t('linkedVerifyButton');
  String get linkedSendCodeButton => _t('linkedSendCodeButton');
  String get linkedReenterPhone => _t('linkedReenterPhone');
  String get linkedAlreadyLinked => _t('linkedAlreadyLinked');
  String get linkedCredentialTaken => _t('linkedCredentialTaken');
  String get linkedAppbarTitle => _t('linkedAppbarTitle');
  String get linkedInfoText => _t('linkedInfoText');
  String get linkedStatusLinked => _t('linkedStatusLinked');
  String get linkedStatusNotLinked => _t('linkedStatusNotLinked');
  String get linkedLastProviderTooltip => _t('linkedLastProviderTooltip');
  String get linkedEmailProviderLabel => _t('linkedEmailProviderLabel');
  String get linkedPhoneProviderLabel => _t('linkedPhoneProviderLabel');

  // ── Creator Dashboard ─────────────────────────────────────────────────────────
  String get dashAppbarTitle => _t('dashAppbarTitle');
  String get dashInitialLoading => _t('dashInitialLoading');
  String get dashLoadError => _t('dashLoadError');
  String get dashRevenueInfoTitle => _t('dashRevenueInfoTitle');
  String dashRevenueRate(String rate) => _f('dashRevenueRate', {'rate': rate});
  String get dashRevenueRule1 => _t('dashRevenueRule1');
  String get dashRevenueRule2 => _t('dashRevenueRule2');

  String get dashCurrentRankLabel => _t('dashCurrentRankLabel');
  String dashTopRank(String rank) => _f('dashTopRank', {'rank': rank});
  String dashAppliedRate(String rate) => _f('dashAppliedRate', {'rate': rate});
  String dashNextRankSteps(String steps) =>
      _f('dashNextRankSteps', {'steps': steps});
  String get dashCashableLabel => _t('dashCashableLabel');
  String dashCashableAmount(String amount) =>
      _f('dashCashableAmount', {'amount': amount});
  String get dashPendingLabel => _t('dashPendingLabel');
  String dashPendingAmount(String amount) =>
      _f('dashPendingAmount', {'amount': amount});
  String get dashCashoutNeedsPro => _t('dashCashoutNeedsPro');
  String dashCashoutMinAmount(String amount) =>
      _f('dashCashoutMinAmount', {'amount': amount});
  String get dashCashoutButton => _t('dashCashoutButton');
  String get dashProBenefit => _t('dashProBenefit');
  String get dashCashoutDialogTitle => _t('dashCashoutDialogTitle');
  String dashCashoutAmount(String amount) =>
      _f('dashCashoutAmount', {'amount': amount});
  String dashCashoutAccountInfo(String account) =>
      _f('dashCashoutAccountInfo', {'account': account});
  String get dashCashoutImmediate => _t('dashCashoutImmediate');
  String get dashBankCodeLabel => _t('dashBankCodeLabel');
  String get dashBankCodeHint => _t('dashBankCodeHint');
  String get dashAccountLabel => _t('dashAccountLabel');
  String get dashAccountHint => _t('dashAccountHint');
  String get dashAccountHolderLabel => _t('dashAccountHolderLabel');
  String get dashAccountHolderHint => _t('dashAccountHolderHint');
  String get dashResidentLabel => _t('dashResidentLabel');
  String get dashResidentHint => _t('dashResidentHint');
  String get dashPayoutAccountTitle => _t('dashPayoutAccountTitle');
  String get dashPayoutAccountNone => _t('dashPayoutAccountNone');
  String get dashPayoutAccountLoading => _t('dashPayoutAccountLoading');
  String get dashPayoutAccountLoadError => _t('dashPayoutAccountLoadError');
  String get dashPayoutAccountRegister => _t('dashPayoutAccountRegister');
  String get dashPayoutAccountChange => _t('dashPayoutAccountChange');
  String get dashPayoutAccountSaved => _t('dashPayoutAccountSaved');
  String get dashPayoutAccountSaveFailed => _t('dashPayoutAccountSaveFailed');
  String get dashPayoutAccountRequired => _t('dashPayoutAccountRequired');
  String get dashSubmitButton => _t('dashSubmitButton');
  String get dashValidationError => _t('dashValidationError');
  String get dashCashoutSuccess => _t('dashCashoutSuccess');
  String dashCashoutScheduled(String date) =>
      _f('dashCashoutScheduled', {'date': date});
  String get dashCashoutFailed => _t('dashCashoutFailed');
  // Profile condition labels
  String get conditionAttendanceDays => _t('conditionAttendanceDays');
  String get conditionEvalScore80 => _t('conditionEvalScore80');
  String get conditionUniqueUsers10 => _t('conditionUniqueUsers10');
  String get conditionPlayCount100 => _t('conditionPlayCount100');
  String get conditionUniqueUsers30 => _t('conditionUniqueUsers30');
  String get conditionRating1535 => _t('conditionRating1535');
  // Multi Session Lobby
  String get sessionMinPlayers => _t('sessionMinPlayers');
  String get sessionStartFailed => _t('sessionStartFailed');
  String get sessionIdCopied => _t('sessionIdCopied');
  String get sessionContentLabel => _t('sessionContentLabel');
  String get sessionIdLabel => _t('sessionIdLabel');
  String get sessionCopyButton => _t('sessionCopyButton');
  String get sessionConflictLabel => _t('sessionConflictLabel');
  String sessionPlayersCount(String current, String max) =>
      _f('sessionPlayersCount', {'current': current, 'max': max});
  String get sessionParticipantsLabel => _t('sessionParticipantsLabel');
  String get sessionStarting => _t('sessionStarting');
  String get sessionWaitingForHost => _t('sessionWaitingForHost');
  String get sessionHostBadge => _t('sessionHostBadge');
  String get sessionMeBadge => _t('sessionMeBadge');
  String get sessionWaitingSlot => _t('sessionWaitingSlot');
  // Report Screen
  String get reportAppbarTitle => _t('reportAppbarTitle');
  String get reportTargetTypeContent => _t('reportTargetTypeContent');
  String get reportTargetTypeComment => _t('reportTargetTypeComment');
  String get reportTargetTypeUser => _t('reportTargetTypeUser');
  String get reportReasonSpam => _t('reportReasonSpam');
  String get reportReasonHate => _t('reportReasonHate');
  String get reportReasonAdult => _t('reportReasonAdult');
  String get reportReasonCopyright => _t('reportReasonCopyright');
  String get reportReasonOther => _t('reportReasonOther');
  String get reportReasonPrivacy => _t('reportReasonPrivacy');
  String get reportSelectReason => _t('reportSelectReason');
  String get reportMinLength => _t('reportMinLength');
  String get reportDetailTitle => _t('reportDetailTitle');
  String get reportDetailPlaceholder => _t('reportDetailPlaceholder');
  String get reportFalseWarning => _t('reportFalseWarning');
  String get reportSubmitLabel => _t('reportSubmitLabel');
  String get reportSuccessWithNote => _t('reportSuccessWithNote');
  String get reportDetailHint => _t('reportDetailHint');
  String get reportSubmitButton => _t('reportSubmitButton');
  String get reportSuccess => _t('reportSuccess');
  String get reportFailed => _t('reportFailed');
  String get reportTypeLabel => _t('reportTypeLabel');
  String get reportReasonLabel => _t('reportReasonLabel');
  String get reportDetailLabel => _t('reportDetailLabel');
  // 사용자 신고 + 고객센터
  String get reportUserTitle => _t('reportUserTitle');
  String reportUserConfirm(String name) => _f('reportUserConfirm', {'name': name});
  String get supportCenterTitle => _t('supportCenterTitle');
  String get supportCenterSubtitle => _t('supportCenterSubtitle');
  String get supportInquiry => _t('supportInquiry');
  String get supportReport => _t('supportReport');
  String get supportTerms => _t('supportTerms');
  String get supportInquiryHint => _t('supportInquiryHint');
  String get supportReportHint => _t('supportReportHint');
  String get supportSubmit => _t('supportSubmit');
  String get supportSubmitted => _t('supportSubmitted');
  String get supportCategoryLabel => _t('supportCategoryLabel');
  String get supportCategoryRequired => _t('supportCategoryRequired');
  String get inquiryCategoryPayment => _t('inquiryCategoryPayment');
  String get inquiryCategoryBug => _t('inquiryCategoryBug');
  String get inquiryCategoryAccount => _t('inquiryCategoryAccount');
  String get inquiryCategoryContent => _t('inquiryCategoryContent');
  String get inquiryCategoryOther => _t('inquiryCategoryOther');
  String get termsTitle => _t('termsTitle');
  // Pro Subscription Screen
  String get proAppbarTitle => _t('proAppbarTitle');
  String get proCurrentPlan => _t('proCurrentPlan');
  String get proUserPlan => _t('proUserPlan');
  String get proCreatorPlan => _t('proCreatorPlan');
  String get proProUserPlan => _t('proProUserPlan');
  String get proProCreatorPlan => _t('proProCreatorPlan');
  String get proSubscribeButton => _t('proSubscribeButton');
  String get proManageButton => _t('proManageButton');
  String get proLoadError => _t('proLoadError');
  String get proFeaturesTitle => _t('proFeaturesTitle');
  String get proBenefit1 => _t('proBenefit1');
  String get proBenefit2 => _t('proBenefit2');
  String get proBenefit3 => _t('proBenefit3');
  String get proBenefit4 => _t('proBenefit4');
  String get proBenefit5 => _t('proBenefit5');
  String get proProPlanLabel => _t('proProPlanLabel');
  String get proFreePlanLabel => _t('proFreePlanLabel');
  String get proEnjoyingLabel => _t('proEnjoyingLabel');
  String get proUpgradePrompt => _t('proUpgradePrompt');
  String get proMonthlyLabel => _t('proMonthlyLabel');
  String get proMonthlyPrice => _t('proMonthlyPrice');
  String get proSubscribingLabel => _t('proSubscribingLabel');
  String get proStartButton => _t('proStartButton');
  String get proLegalText => _t('proLegalText');
  String get proRestoreButton => _t('proRestoreButton');

  // ── Multi Lobby Screen ────────────────────────────────────────────────────────
  String get multiLobbyAppbarTitle => _t('multiLobbyAppbarTitle');
  String get multiLobbyInviteCopied => _t('multiLobbyInviteCopied');
  String get multiLobbyJoinError => _t('multiLobbyJoinError');
  String get multiLobbyContentLoadError => _t('multiLobbyContentLoadError');
  String get multiLobbyAdultBlocked => _t('multiLobbyAdultBlocked');
  String get multiLobbyCreateError => _t('multiLobbyCreateError');
  String get multiLobbyRoomCreateError => _t('multiLobbyRoomCreateError');
  String get multiLobbyInviteTooltip => _t('multiLobbyInviteTooltip');
  String get multiLobbyNewRoom => _t('multiLobbyNewRoom');
  String get multiLobbyJoinCodeHint => _t('multiLobbyJoinCodeHint');
  String get multiLobbyEnterButton => _t('multiLobbyEnterButton');
  String get multiLobbyInviteCode => _t('multiLobbyInviteCode');
  String multiLobbyParticipants(String current, String max) =>
      _f('multiLobbyParticipants', {'current': current, 'max': max});
  String get multiLobbyNewParty => _t('multiLobbyNewParty');
  String get multiLobbyGameRules => _t('multiLobbyGameRules');
  String get multiLobbyIndividualNotice => _t('multiLobbyIndividualNotice');
  String get multiLobbyTempSoloNotice => _t('multiLobbyTempSoloNotice');
  String get multiLobbyStartGame => _t('multiLobbyStartGame');
  String get multiLobbyStartingGame => _t('multiLobbyStartingGame');
  String get multiLobbyNoParty => _t('multiLobbyNoParty');
  String multiLobbyPartyN(String id) => _f('multiLobbyPartyN', {'id': id});
  String get multiLobbyJoinParty => _t('multiLobbyJoinParty');
  String get multiLobbyMyParty => _t('multiLobbyMyParty');
  String get multiLobbyRoomSettings => _t('multiLobbyRoomSettings');
  String get multiLobbyGameMode => _t('multiLobbyGameMode');
  String get multiLobbySyncMode => _t('multiLobbySyncMode');
  String get multiLobbyAsyncMode => _t('multiLobbyAsyncMode');
  String get multiLobbyMaxPlayers => _t('multiLobbyMaxPlayers');
  String get multiLobbyMaxPlayersFixed => _t('multiLobbyMaxPlayersFixed');
  String get multiLobbyPartySize => _t('multiLobbyPartySize');
  String get multiLobbyTurnTimeLimit => _t('multiLobbyTurnTimeLimit');
  String get multiLobbyNoTimeLimit => _t('multiLobbyNoTimeLimit');
  String get multiLobbyTimeoutChange => _t('multiLobbyTimeoutChange');
  String get multiLobbyTimeoutNone => _t('multiLobbyTimeoutNone');
  String get multiLobbyTimeoutMinor => _t('multiLobbyTimeoutMinor');
  String get multiLobbyTimeoutModerate => _t('multiLobbyTimeoutModerate');
  String get multiLobbyTimeoutDrastic => _t('multiLobbyTimeoutDrastic');
  String get multiLobbyCharacterSelection => _t('multiLobbyCharacterSelection');
  String get multiLobbyCharSelPlayer => _t('multiLobbyCharSelPlayer');
  String get multiLobbyCharSelRandom => _t('multiLobbyCharSelRandom');
  String get multiLobbyRandomCharacter => _t('multiLobbyRandomCharacter');
  String get multiLobbyRandomCharLabel => _t('multiLobbyRandomCharLabel');
  String get multiLobbyCharPublic => _t('multiLobbyCharPublic');
  String get multiLobbyAllowLateJoin => _t('multiLobbyAllowLateJoin');
  String get multiLobbyAllowPartyChange => _t('multiLobbyAllowPartyChange');
  String get multiLobbySelectCharacter => _t('multiLobbySelectCharacter');
  String get multiLobbyCharacterSelectionPending =>
      _t('multiLobbyCharacterSelectionPending');
  String get multiLobbyCharacterIdHint => _t('multiLobbyCharacterIdHint');
  String get multiLobbyJoinVotePending => _t('multiLobbyJoinVotePending');
  String get multiLobbyLeaveParty => _t('multiLobbyLeaveParty');
  String get multiLobbyLeaveConfirmTitle => _t('multiLobbyLeaveConfirmTitle');
  String get multiLobbyLeaveConfirmContent => _t('multiLobbyLeaveConfirmContent');
  String get multiLobbyLeaveConfirmSoloContent => _t('multiLobbyLeaveConfirmSoloContent');
  String get multiLobbyPartyNameHint => _t('multiLobbyPartyNameHint');
  String get multiLobbyKickConfirmTitle => _t('multiLobbyKickConfirmTitle');
  String multiLobbyKickConfirmContent(String nickname) =>
      _f('multiLobbyKickConfirmContent', {'nickname': nickname});
  String get multiLobbyKickConfirmButton => _t('multiLobbyKickConfirmButton');

  // ── AppBar / Common widgets ───────────────────────────────────────────────
  String get mediaLibraryTooltip => _t('mediaLibraryTooltip');

  // ── Home ──────────────────────────────────────────────────────────────────
  String get homeAppbarTitle => _t('homeAppbarTitle');
  String get homeJoinSessionTooltip => _t('homeJoinSessionTooltip');
  String get homeSearchPlaceholder => _t('homeSearchPlaceholder');
  String get homeMultiSessionStartFailed => _t('homeMultiSessionStartFailed');
  String get homeMultiSessionJoinTitle => _t('homeMultiSessionJoinTitle');
  String get homeSessionIdHint => _t('homeSessionIdHint');
  String get homeJoinButton => _t('homeJoinButton');
  String get homeMultiSessionJoinFailed => _t('homeMultiSessionJoinFailed');
  String get homeGameStartFailed => _t('homeGameStartFailed');
  String get homeInitialLoading => _t('homeInitialLoading');
  String get gameFirstSceneLoading => _t('gameFirstSceneLoading');
  String get gameResumeLoading => _t('gameResumeLoading');
  String get homeNameChoiceTitle => _t('homeNameChoiceTitle');
  String get homeNameChoiceNickname => _t('homeNameChoiceNickname');
  String get homeNameChoiceCharacter => _t('homeNameChoiceCharacter');
  String get homeNameChoiceCustom => _t('homeNameChoiceCustom');
  String get homeNameChoiceCustomHint => _t('homeNameChoiceCustomHint');
  String get homeNameChoiceCustomGemNotice => _t('homeNameChoiceCustomGemNotice');
  String get homeNameChoiceGemInsufficient => _t('homeNameChoiceGemInsufficient');
  String get homeGameSessionsLoadFailed => _t('homeGameSessionsLoadFailed');
  String get homeGameSlotFullTitle => _t('homeGameSlotFullTitle');
  String get homeGameSlotFullContent => _t('homeGameSlotFullContent');
  String get homeGameSlotLabel => _t('homeGameSlotLabel');
  String get homeGameDeleteTitle => _t('homeGameDeleteTitle');
  String homeGameDeleteConfirm(String title) =>
      _f('homeGameDeleteConfirm', {'title': title});
  String get homeGameDeleteFailed => _t('homeGameDeleteFailed');
  String get homeContentPlayAlone => _t('homeContentPlayAlone');
  String get homeContentPlayMulti => _t('homeContentPlayMulti');
  String get homeContentPlayMultiSubtitle => _t('homeContentPlayMultiSubtitle');
  String get homeContentReport => _t('homeContentReport');
  String get blockContentAction => _t('blockContentAction');
  String get blockAuthorAction => _t('blockAuthorAction');
  String get blockUserAction => _t('blockUserAction');
  String get blockConfirmTitle => _t('blockConfirmTitle');
  String get blockContentConfirmDesc => _t('blockContentConfirmDesc');
  String get blockUserConfirmDesc => _t('blockUserConfirmDesc');
  String get blockSuccessMessage => _t('blockSuccessMessage');
  String get blockFailed => _t('blockFailed');
  String get homeFeaturedTitle => _t('homeFeaturedTitle');
  String get homeTrendingTitle => _t('homeTrendingTitle');
  String get homeTrendingPlays => _t('homeTrendingPlays');
  String get homeRecentSearchesTitle => _t('homeRecentSearchesTitle');
  String get homeRecentSearchesClearAll => _t('homeRecentSearchesClearAll');
  String get homePopularKeywordsTab => _t('homePopularKeywordsTab');
  String get homeAuthorRankingsTab => _t('homeAuthorRankingsTab');
  String get homePopularKeywordsNoData => _t('homePopularKeywordsNoData');
  String get homeAuthorRankingsNoData => _t('homeAuthorRankingsNoData');
  String get homeAuthorWorksLabel => _t('homeAuthorWorksLabel');
  String get homeResumeSectionTitle => _t('homeResumeSectionTitle');
  String get homeEmptySlotLabel => _t('homeEmptySlotLabel');
  String get homeTurnsProgress => _t('homeTurnsProgress');
  String get homeSearchResultsError => _t('homeSearchResultsError');
  String get homeSearchResultsEmpty => _t('homeSearchResultsEmpty');
  String get homeDailyRewardTitle => _t('homeDailyRewardTitle');
  String get homeDailyRewardButton => _t('homeDailyRewardButton');
  String get homeDailyRewardSuccess => _t('homeDailyRewardSuccess');
  String get homeDailyRewardAlreadyClaimed =>
      _t('homeDailyRewardAlreadyClaimed');
  String get homeDailyRewardClaimed => _t('homeDailyRewardClaimed');
  String get homeMissionBanner => _t('homeMissionBanner');
  String get missionDailySection => _t('missionDailySection');
  String get missionAchievementSection => _t('missionAchievementSection');
  String get missionAttendance => _t('missionAttendance');
  String missionPlayTurns(int target) =>
      _f('missionPlayTurns', {'target': '$target'});
  String get missionAdWatch => _t('missionAdWatch');
  String get missionFirstContent => _t('missionFirstContent');
  String get missionViral90 => _t('missionViral90');
  String get missionPhoneVerify => _t('missionPhoneVerify');
  String get missionTutorialSection => _t('missionTutorialSection');
  String get missionFirstSinglePlay => _t('missionFirstSinglePlay');
  String get missionFirstMultiPlay => _t('missionFirstMultiPlay');
  String get missionFirstContentCreate => _t('missionFirstContentCreate');
  String get missionFirstImageGen => _t('missionFirstImageGen');
  String get missionFirstBgmGen => _t('missionFirstBgmGen');
  String get missionClaim => _t('missionClaim');
  String get missionDone => _t('missionDone');
  String get missionGo => _t('missionGo');
  String get homeFirstContentBanner => _t('homeFirstContentBanner');
  String get home90ScoreBanner => _t('home90ScoreBanner');
  String get homeMyWorksSectionTitle => _t('homeMyWorksSectionTitle');
  String get homeFeaturedNoData => _t('homeFeaturedNoData');
  String get homeFeaturedEvalScore => _t('homeFeaturedEvalScore');
  String get homeTrendingNoData => _t('homeTrendingNoData');
  String get homeRecentContentsTitle => _t('homeRecentContentsTitle');
  String get homeRecentNoData => _t('homeRecentNoData');
  String get homeRecentLoadFailed => _t('homeRecentLoadFailed');
  String get homeFeaturedLoadFailed => _t('homeFeaturedLoadFailed');
  String get homeTrendingLoadFailed => _t('homeTrendingLoadFailed');
  String get homeDetailsBadge => _t('homeDetailsBadge');
  String get homeUpdateAvailableTitle => _t('homeUpdateAvailableTitle');
  String get homeUpdateAvailableBody => _t('homeUpdateAvailableBody');
  String get homeUpdateRequiredBody => _t('homeUpdateRequiredBody');
  String get homeUpdateLaterButton => _t('homeUpdateLaterButton');
  String get homeUpdateNowButton => _t('homeUpdateNowButton');

  // ── Auth ──────────────────────────────────────────────────────────────────
  String get authTagline => _t('authTagline');
  String get authGoogleButton => _t('authGoogleButton');
  String get authAppleButton => _t('authAppleButton');
  String get authDividerText => _t('authDividerText');
  String get authEmailButton => _t('authEmailButton');
  String get authPhoneButton => _t('authPhoneButton');
  String get authAutoLoginLabel => _t('authAutoLoginLabel');
  String get authAnonymousButton => _t('authAnonymousButton');
  String get authTermsText => _t('authTermsText');
  String get authDuplicateAccountTitle => _t('authDuplicateAccountTitle');
  String authDuplicateAccountContent(String emailStr) =>
      _f('authDuplicateAccountContent', {'emailStr': emailStr});
  String get authDuplicateLinkButton => _t('authDuplicateLinkButton');
  String get authSocialLinked => _t('authSocialLinked');
  String get authOnboardingTitle => _t('authOnboardingTitle');
  String get authOnboardingSubtitle => _t('authOnboardingSubtitle');
  String get authOnboardingLater => _t('authOnboardingLater');
  String get authOnboardingPhoneTitle => _t('authOnboardingPhoneTitle');
  String get authOnboardingPhoneSubtitle => _t('authOnboardingPhoneSubtitle');
  String get authPhoneFormat => _t('authPhoneFormat');
  String get authOtpLabel => _t('authOtpLabel');
  String get authOtpSendButton => _t('authOtpSendButton');
  String get authOtpConfirmButton => _t('authOtpConfirmButton');
  String get authOnboardingAdultTitle => _t('authOnboardingAdultTitle');
  String get authOnboardingAdultSubtitle => _t('authOnboardingAdultSubtitle');
  String get authAdultVerifyTitle => _t('authAdultVerifyTitle');
  String get authAdultVerifyContent => _t('authAdultVerifyContent');
  String get authAdultVerifyNo => _t('authAdultVerifyNo');
  String get authAdultVerifyYes => _t('authAdultVerifyYes');
  String get authAdultVerifyFailed => _t('authAdultVerifyFailed');
  String get authNicknameTitle => _t('authNicknameTitle');
  String get authNicknameContent => _t('authNicknameContent');
  String get authNicknamePlaceholder => _t('authNicknamePlaceholder');
  String get authNicknameStartButton => _t('authNicknameStartButton');
  String get authBirthDateLabel => _t('authBirthDateLabel');
  String get authBirthDateHint => _t('authBirthDateHint');
  String get authBirthDateUnder14 => _t('authBirthDateUnder14');
  String get authBirthDateRequired => _t('authBirthDateRequired');
  String get authTermsCheckboxLabel => _t('authTermsCheckboxLabel');
  String get authTermsRequiredError => _t('authTermsRequiredError');
  String get authAdultVerifyMethodTitle => _t('authAdultVerifyMethodTitle');
  String get authAdultVerifyPassButton => _t('authAdultVerifyPassButton');
  String get authAdultVerifyCardButton => _t('authAdultVerifyCardButton');
  String get authAdultVerifyConfirmButton =>
      _t('authAdultVerifyConfirmButton');
  String get authAdultVerifyPendingSubtitle =>
      _t('authAdultVerifyPendingSubtitle');
  String get authEmailLoginTitle => _t('authEmailLoginTitle');
  String get authEmailSignupTitle => _t('authEmailSignupTitle');
  String get authEmailLabel => _t('authEmailLabel');
  String get authPasswordLabel => _t('authPasswordLabel');
  String get authSigninButton => _t('authSigninButton');
  String get authSignupButton => _t('authSignupButton');
  String get authSwitchToSignup => _t('authSwitchToSignup');
  String get authSwitchToSignin => _t('authSwitchToSignin');
  String get authEmailNotFound => _t('authEmailNotFound');
  String get authWrongPassword => _t('authWrongPassword');
  String get authEmailAlreadyInUse => _t('authEmailAlreadyInUse');
  String get authInvalidEmail => _t('authInvalidEmail');
  String get authWeakPassword => _t('authWeakPassword');
  String get authTooManyRequests => _t('authTooManyRequests');
  String get authGenericError => _t('authGenericError');
  String authEmailCodeSent(String email) =>
      _f('authEmailCodeSent', {'email': email});
  String get authEmailCodeInvalid => _t('authEmailCodeInvalid');
  String get authEmailCodeResend => _t('authEmailCodeResend');
  String get emailSpamCheckNotice => _t('emailSpamCheckNotice');
  String get authPhoneLoginTitle => _t('authPhoneLoginTitle');
  String get authPhoneFormatNote => _t('authPhoneFormatNote');
  String authPhoneOtpSent(String phone) =>
      _f('authPhoneOtpSent', {'phone': phone});
  String get authPhoneRetry => _t('authPhoneRetry');
  String get authRegistrationError => _t('authRegistrationError');
  String get authDefaultUsername => _t('authDefaultUsername');
  String get authLinkEmailTitle => _t('authLinkEmailTitle');
  String authLinkEmailSubtitle(String email) =>
      _f('authLinkEmailSubtitle', {'email': email});
  String get authLinkEmailSetButton => _t('authLinkEmailSetButton');
  String get authPasswordConfirmLabel => _t('authPasswordConfirmLabel');
  String get authPasswordMismatch => _t('authPasswordMismatch');

  // ── Profile ───────────────────────────────────────────────────────────────
  String get profileAppbarTitle => _t('profileAppbarTitle');
  String get profileMyPageTitle => _t('profileMyPageTitle');
  String get profileMyPageSubtitle => _t('profileMyPageSubtitle');
  String get profileLinkedAccountsTitle => _t('profileLinkedAccountsTitle');
  String get profileLinkedAccountsSubtitle =>
      _t('profileLinkedAccountsSubtitle');
  String get profileCreatorStudioTitle => _t('profileCreatorStudioTitle');
  String get profileCreatorStudioSubtitle => _t('profileCreatorStudioSubtitle');
  String get profileCreatorStatusTitle => _t('profileCreatorStatusTitle');
  String get profileCreatorPromotionCondition =>
      _t('profileCreatorPromotionCondition');
  String get profileNormalGrade => _t('profileNormalGrade');
  String get profileCreatorGrade => _t('profileCreatorGrade');
  String get profileProCreatorGrade => _t('profileProCreatorGrade');
  String get profileCreatorQualified => _t('profileCreatorQualified');
  String get profileUsageTitle => _t('profileUsageTitle');
  String playChapter(int p, int c) => _t('playChapter').replaceAll('{p}', '$p').replaceAll('{c}', '$c');
  String get playStartTitle => _t('playStartTitle');
  String get playAsCanon => _t('playAsCanon');
  String get playAsOriginal => _t('playAsOriginal');
  String get playNameHint => _t('playNameHint');
  String get playSearchHint => _t('playSearchHint');
  String get playStartChapter => _t('playStartChapter');
  String get playTogether => _t('playTogether');
  String get playStartButton => _t('playStartButton');
  String get playFreeActionHint => _t('playFreeActionHint');
  String get playSend => _t('playSend');
  String get playInviteCode => _t('playInviteCode');
  String get playCodeCopied => _t('playCodeCopied');
  String get playJoinTitle => _t('playJoinTitle');
  String get playJoinButton => _t('playJoinButton');
  String get playConflict => _t('playConflict');
  String get playNotReady => _t('playNotReady');
  String get playFailed => _t('playFailed');
  String get playRefresh => _t('playRefresh');
  String get canonCreateTitle => _t('canonCreateTitle');
  String get canonTitleHint => _t('canonTitleHint');
  String get canonSynopsisHint => _t('canonSynopsisHint');
  String get canonTextHint => _t('canonTextHint');
  String get canonAdult => _t('canonAdult');
  String get canonCreateButton => _t('canonCreateButton');
  String get canonBuilding => _t('canonBuilding');
  String canonReady(int chapters, int characters) =>
      _t('canonReady').replaceAll('{chapters}', '$chapters').replaceAll('{characters}', '$characters');
  String get canonFailed => _t('canonFailed');
  String get canonRebuild => _t('canonRebuild');
  String get canonCards => _t('canonCards');
  String get canonFaction => _t('canonFaction');
  String get canonDescription => _t('canonDescription');
  String get canonSave => _t('canonSave');
  String get canonSaved => _t('canonSaved');
  String get canonMyWorks => _t('canonMyWorks');
  String get adminSelfModelTitle => _t('adminSelfModelTitle');
  String get adminSelfModelNotConfigured => _t('adminSelfModelNotConfigured');
  String get adminSelfModelUnreachable => _t('adminSelfModelUnreachable');
  String get adminSelfModelModelMissing => _t('adminSelfModelModelMissing');
  String adminSelfModelReady(String model) => _t('adminSelfModelReady').replaceAll('{model}', model);
  String adminSelfModelExtras(String image, String voice) =>
      _t('adminSelfModelExtras').replaceAll('{image}', image).replaceAll('{voice}', voice);
  String get adminSelfModelStateReady => _t('adminSelfModelStateReady');
  String get adminSelfModelStateOff => _t('adminSelfModelStateOff');
  String get adminSelfModelStateNotSet => _t('adminSelfModelStateNotSet');
  String get profileUsageSubtitle => _t('profileUsageSubtitle');
  String get profileTransactionsTitle => _t('profileTransactionsTitle');
  String get profileTransactionsSubtitle => _t('profileTransactionsSubtitle');
  String get profileLanguageSettingsTitle => _t('profileLanguageSettingsTitle');
  String get profileLanguageSettingsSubtitle =>
      _t('profileLanguageSettingsSubtitle');
  String get profileSettingsSubtitle => _t('profileSettingsSubtitle');

  // ── Store ─────────────────────────────────────────────────────────────────
  String get storeAppbarTitle => _t('storeAppbarTitle');
  String get storeGemShopTab => _t('storeGemShopTab');
  String get storeUiSetTab => _t('storeUiSetTab');
  String get storeSfxSetTab => _t('storeSfxSetTab');
  String get storeBgmSetTab => _t('storeBgmSetTab');
  String get storeCharBgmTab => _t('storeCharBgmTab');
  String get storeVoiceConceptTab => _t('storeVoiceConceptTab');
  String get storePhoneRequiredTitle => _t('storePhoneRequiredTitle');
  String get storePhoneRequiredContent => _t('storePhoneRequiredContent');
  String get storePurchaseConfirmTitle => _t('storePurchaseConfirmTitle');
  String storePurchaseGemLabel(String amount) =>
      _f('storePurchaseGemLabel', {'amount': amount});
  String storePurchaseCoinLabel(String amount) =>
      _f('storePurchaseCoinLabel', {'amount': amount});
  String storePurchaseConfirmContent(String cashCost, String label) =>
      _f('storePurchaseConfirmContent', {'cashCost': cashCost, 'label': label});
  String get storePurchaseButton => _t('storePurchaseButton');
  String get storePurchaseSuccess => _t('storePurchaseSuccess');
  String get storePurchaseFailed => _t('storePurchaseFailed');
  String get storeAdSectionTitle => _t('storeAdSectionTitle');
  String get storeGemExchangeTitle => _t('storeGemExchangeTitle');
  String get storeGemPackagesTitle => _t('storeGemPackagesTitle');
  String get storeRefundPolicyNotice => _t('storeRefundPolicyNotice');
  String get storeTestModeNotice => _t('storeTestModeNotice');
  String get storeProSubscriptionTitle => _t('storeProSubscriptionTitle');
  String get storeProCashStoreTitle => _t('storeProCashStoreTitle');
  String get storeProCashStoreSubtitle => _t('storeProCashStoreSubtitle');
  String get storeAdWatchTitle => _t('storeAdWatchTitle');
  String storeAdWatchRemaining(String count) =>
      _f('storeAdWatchRemaining', {'count': count});
  String get storeAdWatchButton => _t('storeAdWatchButton');
  String get storeAdRewardGranted => _t('storeAdRewardGranted');
  String get storeExchangeGemsOwned => _t('storeExchangeGemsOwned');
  String get storeExchangeGemsHint => _t('storeExchangeGemsHint');
  String get storeExchangeGemsSuffix => _t('storeExchangeGemsSuffix');
  String get storeExchangeButton => _t('storeExchangeButton');
  String get storeExchangeInvalidAmount => _t('storeExchangeInvalidAmount');
  String get storeExchangeSuccess => _t('storeExchangeSuccess');
  String get storeExchangeFailed => _t('storeExchangeFailed');
  String get storeNoProducts => _t('storeNoProducts');
  String get storeNoShopItems => _t('storeNoShopItems');
  String get storeShopItemOwned => _t('storeShopItemOwned');
  String get storeProductBestLabel => _t('storeProductBestLabel');
  String get storeProSubscriptionButton => _t('storeProSubscriptionButton');
  String get storeProSubscribed => _t('storeProSubscribed');
  String get storeProSubscribedDetail => _t('storeProSubscribedDetail');
  String get storeProSubscriptionPrice => _t('storeProSubscriptionPrice');
  String storeShopItemPurchaseConfirm(String gemCost) =>
      _f('storeShopItemPurchaseConfirm', {'gemCost': gemCost});

  // ── Creator ───────────────────────────────────────────────────────────────
  String get creatorAppbarTitle => _t('creatorAppbarTitle');
  String get creatorNewContentButton => _t('creatorNewContentButton');
  String creatorSlotLimitWarning(String used, String max) =>
      _f('creatorSlotLimitWarning', {'used': used, 'max': max});
  String get creatorMyWorksTitle => _t('creatorMyWorksTitle');
  String get creatorNoWorksTitle => _t('creatorNoWorksTitle');
  String get creatorNoWorksSubtitle => _t('creatorNoWorksSubtitle');
  String get creatorFirstContentBonus => _t('creatorFirstContentBonus');
  String get creatorSlotFullTitle => _t('creatorSlotFullTitle');
  String get creatorSlotFullContent => _t('creatorSlotFullContent');
  String get creatorDuplicateTitle => _t('creatorDuplicateTitle');
  String creatorDuplicateSlotFull(String used, String max) =>
      _f('creatorDuplicateSlotFull', {'used': used, 'max': max});
  String creatorDuplicateSuccess(String title) =>
      _f('creatorDuplicateSuccess', {'title': title});
  String get creatorDuplicateFailed => _t('creatorDuplicateFailed');
  String get creatorStatusDraft => _t('creatorStatusDraft');
  String get creatorStatusSaved => _t('creatorStatusSaved');
  String get creatorStatusRegistered => _t('creatorStatusRegistered');
  String get creatorStatusPublished => _t('creatorStatusPublished');
  String get creatorStatusCheckNeeded => _t('creatorStatusCheckNeeded');
  String get creatorStatusEvalScore => _t('creatorStatusEvalScore');
  String get creatorStatusExtracting => _t('creatorStatusExtracting');
  String get creatorMenuUnpublish => _t('creatorMenuUnpublish');
  String get creatorMenuPublish => _t('creatorMenuPublish');
  String get creatorMenuCopyLink => _t('creatorMenuCopyLink');
  String get creatorMenuDuplicate => _t('creatorMenuDuplicate');
  String get creatorMenuDelete => _t('creatorMenuDelete');
  String get creatorDeleteConfirmTitle => _t('creatorDeleteConfirmTitle');
  String creatorDeleteConfirmContent(String title) =>
      _f('creatorDeleteConfirmContent', {'title': title});
  String get creatorDeleteWarning => _t('creatorDeleteWarning');
  String get creatorDeleteSuccess => _t('creatorDeleteSuccess');
  String get creatorDeleteFailed => _t('creatorDeleteFailed');
  String get creatorPublishConfirmTitle => _t('creatorPublishConfirmTitle');
  String creatorPublishConfirmContent(String title) =>
      _f('creatorPublishConfirmContent', {'title': title});
  String get creatorPublishButton => _t('creatorPublishButton');
  String get creatorPublishSuccess => _t('creatorPublishSuccess');
  String get creatorPublishFailed => _t('creatorPublishFailed');
  String get creatorUnpublishConfirmTitle => _t('creatorUnpublishConfirmTitle');
  String creatorUnpublishConfirmContent(String title) =>
      _f('creatorUnpublishConfirmContent', {'title': title});
  String get creatorUnpublishButton => _t('creatorUnpublishButton');
  String get creatorUnpublishSuccess => _t('creatorUnpublishSuccess');
  String get creatorUnpublishFailed => _t('creatorUnpublishFailed');
  String get creatorLinkCopied => _t('creatorLinkCopied');
  String get creatorWorksLoadFailed => _t('creatorWorksLoadFailed');

  // ── Gameplay ──────────────────────────────────────────────────────────────
  String get gameEndConfirmTitle => _t('gameEndConfirmTitle');
  String get gameEndConfirmContent => _t('gameEndConfirmContent');
  String get gameContinuePlaying => _t('gameContinuePlaying');
  String get gameEndButton => _t('gameEndButton');
  String get gameGenericError => _t('gameGenericError');
  String get gameMatchRateTitle => _t('gameMatchRateTitle');
  String get gameHintTitle => _t('gameHintTitle');
  String get gameHintInsufficientCoin => _t('gameHintInsufficientCoin');
  String get gameHintFailed => _t('gameHintFailed');
  String get gameChoiceConservative => _t('gameChoiceConservative');
  String get gameChoiceProgressive => _t('gameChoiceProgressive');
  String get gameChoiceMovement => _t('gameChoiceMovement');
  String get gameChoiceCost => _t('gameChoiceCost');
  String get gameHintCost => _t('gameHintCost');
  String get gameTtsCost => _t('gameTtsCost');
  String get gameCustomInputHint => _t('gameCustomInputHint');
  String get gameStylePickerTitle => _t('gameStylePickerTitle');
  String get gameStyleAnime => _t('gameStyleAnime');
  String get gameStyleWebtoon => _t('gameStyleWebtoon');
  String get gameStyleSemiRealistic => _t('gameStyleSemiRealistic');
  String get gameStyleRealistic => _t('gameStyleRealistic');
  String get gameStyleComics => _t('gameStyleComics');
  String get gameStyleDiorama => _t('gameStyleDiorama');
  String get gameStyleGameCg => _t('gameStyleGameCg');
  String get gameStylePixelArt => _t('gameStylePixelArt');
  String get gameImageGenFailed => _t('gameImageGenFailed');
  String get gameVideoGenFailed => _t('gameVideoGenFailed');
  String get gameVideoGenErrorContent => _t('gameVideoGenErrorContent');
  String get gameImageGenTitle => _t('gameImageGenTitle');
  String get gameVideoGenTitle => _t('gameVideoGenTitle');
  String gameMediaGenConfirmContent(String cost) =>
      _f('gameMediaGenConfirmContent', {'cost': cost});
  String get gameLoadingText => _t('gameLoadingText');
  String get gameInsufficientGem => _t('gameInsufficientGem');
  String get gameInsufficientCoin => _t('gameInsufficientCoin');
  String get gameStorePopupTitle => _t('gameStorePopupTitle');
  String get gameStorePopupCharge => _t('gameStorePopupCharge');
  String get gameRateLimitError => _t('gameRateLimitError');
  String get gameDailyLimitReached => _t('gameDailyLimitReached');
  String get gameFirstPolicyRejected => _t('gameFirstPolicyRejected');
  String get gamePermissionDenied => _t('gamePermissionDenied');
  String get gameNetworkError => _t('gameNetworkError');
  String get gameRatingDialogTitle => _t('gameRatingDialogTitle');
  String get gameRatingLater => _t('gameRatingLater');
  String get gameVideoMaxTime => _t('gameVideoMaxTime');
  String get gameMultiWaiting => _t('gameMultiWaiting');
  String gameMultiWaitingCount(String count, String total) =>
      _f('gameMultiWaitingCount', {'count': count, 'total': total});
  String get gameClearTitle => _t('gameClearTitle');
  String get gameClearContinue => _t('gameClearContinue');
  String get gameFreePlayBadge => _t('gameFreePlayBadge');
  String get gameFreePlayCost => _t('gameFreePlayCost');
  String get gameDebugTitle => _t('gameDebugTitle');
  String get gameDebugButton => _t('gameDebugButton');
  String get gameDebugTimePlaceSection => _t('gameDebugTimePlaceSection');
  String get gameDebugUnset => _t('gameDebugUnset');
  String get gameDebugEventsSection => _t('gameDebugEventsSection');
  String get gameDebugCharSection => _t('gameDebugCharSection');
  String get gameDebugAudioSection => _t('gameDebugAudioSection');
  String get gameConflictHostText => _t('gameConflictHostText');
  String get gameConflictMajorityText => _t('gameConflictMajorityText');
  String get gameConflictFirstText => _t('gameConflictFirstText');
  String get gameTtsNotSupported => _t('gameTtsNotSupported');
  String get gameMultiExpelVoteTitle => _t('gameMultiExpelVoteTitle');
  String gameMultiExpelVoteContent(String nickname) =>
      _f('gameMultiExpelVoteContent', {'nickname': nickname});
  String get gameMultiExpelVoteButton => _t('gameMultiExpelVoteButton');
  String get gameMultiSceneProcessing => _t('gameMultiSceneProcessing');
  String get gameMultiSceneLoading => _t('gameMultiSceneLoading');
  String get gameMultiSceneGenerating => _t('gameMultiSceneGenerating');
  String get gameMultiModeSolo => _t('gameMultiModeSolo');
  String get gameMultiModeIndividual => _t('gameMultiModeIndividual');
  String get gameMultiStatusSingle => _t('gameMultiStatusSingle');
  String gameMultiStatusMulti(String count) =>
      _f('gameMultiStatusMulti', {'count': count});
  String gameMultiPartySubmit(String count, String total) =>
      _f('gameMultiPartySubmit', {'count': count, 'total': total});
  String get gameMultiProcessingStart => _t('gameMultiProcessingStart');
  String get gameMultiActionSubmitted => _t('gameMultiActionSubmitted');
  String gameMultiWaitingFor(String members) =>
      _f('gameMultiWaitingFor', {'members': members});
  String get gameMultiCustomInputHint => _t('gameMultiCustomInputHint');
  String get gameMultiReturnToParty => _t('gameMultiReturnToParty');
  String get gameMultiSwitchToSolo => _t('gameMultiSwitchToSolo');
  String get gameMultiInactiveError => _t('gameMultiInactiveError');
  String get gameMultiPartyPaused => _t('gameMultiPartyPaused');
  String get gameMultiRoomEndedTitle => _t('gameMultiRoomEndedTitle');
  String get gameMultiRoomEndedMessage => _t('gameMultiRoomEndedMessage');
  String get gameMultiExitMenuTitle => _t('gameMultiExitMenuTitle');
  String get gameMultiChatTitle => _t('gameMultiChatTitle');
  String get gameMultiContactsTitle => _t('gameMultiContactsTitle');
  String get gameMultiContactsPlayers => _t('gameMultiContactsPlayers');
  String get gameMultiContactsNpcs => _t('gameMultiContactsNpcs');
  String get gameMultiContactsEmpty => _t('gameMultiContactsEmpty');
  String get gameMultiExitTemporary => _t('gameMultiExitTemporary');
  String get gameMultiExitTemporaryDesc => _t('gameMultiExitTemporaryDesc');
  String get gameMultiExitEnd => _t('gameMultiExitEnd');
  String get gameMultiExitEndDesc => _t('gameMultiExitEndDesc');
  String get gameMultiExitEndConfirmTitle =>
      _t('gameMultiExitEndConfirmTitle');
  String get gameMultiExitEndConfirmMessage =>
      _t('gameMultiExitEndConfirmMessage');
  String get gameMultiExitLeave => _t('gameMultiExitLeave');
  String get gameMultiExitLeaveDesc => _t('gameMultiExitLeaveDesc');
  String get gameMultiExitLeaveConfirmTitle =>
      _t('gameMultiExitLeaveConfirmTitle');
  String get gameMultiExitLeaveConfirmMessage =>
      _t('gameMultiExitLeaveConfirmMessage');

  // ── Media Library ─────────────────────────────────────────────────────────
  String get mediaAppbarTitle => _t('mediaAppbarTitle');
  String get mediaTabAll => _t('mediaTabAll');
  String get mediaTabImage => _t('mediaTabImage');
  String get mediaTabVideo => _t('mediaTabVideo');
  String get mediaTabCharacter => _t('mediaTabCharacter');
  String get mediaTabCover => _t('mediaTabCover');
  String get mediaLoadFailed => _t('mediaLoadFailed');
  String get mediaExpiryExpired => _t('mediaExpiryExpired');
  String get mediaExpiryHoursLeft => _t('mediaExpiryHoursLeft');
  String get mediaExpiryMinutesLeft => _t('mediaExpiryMinutesLeft');
  String get mediaSavedToGallery => _t('mediaSavedToGallery');
  String get mediaDownloadFailed => _t('mediaDownloadFailed');
  /// 영상 다운로드는 서버 워커가 표식을 구울 때까지 기다린다(수십 초). 그동안
  /// 아무 말도 없으면 멈춘 것처럼 보인다.
  String get mediaStampPreparing => _t('mediaStampPreparing');
  String get mediaDeleteConfirmTitle => _t('mediaDeleteConfirmTitle');
  String get mediaDeleteConfirmImage => _t('mediaDeleteConfirmImage');
  String get mediaDeleteConfirmVideo => _t('mediaDeleteConfirmVideo');
  String get mediaDeleteSuccess => _t('mediaDeleteSuccess');
  String get mediaDeleteFailed => _t('mediaDeleteFailed');
  String get mediaApplyCover => _t('mediaApplyCover');
  String get mediaApplyCharacter => _t('mediaApplyCharacter');
  String mediaApplyConfirm(String typeLabel) =>
      _f('mediaApplyConfirm', {'typeLabel': typeLabel});
  String get mediaApplyButton => _t('mediaApplyButton');
  String mediaApplySuccess(String typeLabel) =>
      _f('mediaApplySuccess', {'typeLabel': typeLabel});
  String get mediaApplyFailed => _t('mediaApplyFailed');
  String get mediaDetailOpenVideo => _t('mediaDetailOpenVideo');
  String get mediaDetailCopyUrl => _t('mediaDetailCopyUrl');
  String get mediaDetailDownload => _t('mediaDetailDownload');
  String get mediaUrlCopied => _t('mediaUrlCopied');
  String get mediaEmptyStateTitle => _t('mediaEmptyStateTitle');
  String get mediaEmptyStateSubtitle => _t('mediaEmptyStateSubtitle');

  // ── UGC Creation ──────────────────────────────────────────────────────────
  String get ugcAppbarTitleNew => _t('ugcAppbarTitleNew');
  String get ugcAppbarTitleEdit => _t('ugcAppbarTitleEdit');
  String get ugcSaveTooltip => _t('ugcSaveTooltip');
  String get ugcSaving => _t('ugcSaving');
  String get ugcSavePublishedTooltip => _t('ugcSavePublishedTooltip');
  String get ugcUnlockEditTooltip => _t('ugcUnlockEditTooltip');
  String get ugcDeleteTooltip => _t('ugcDeleteTooltip');
  String get ugcTitleLabel => _t('ugcTitleLabel');
  String get ugcTitleHint => _t('ugcTitleHint');
  String get ugcSynopsisLabel => _t('ugcSynopsisLabel');
  String get ugcSynopsisHint => _t('ugcSynopsisHint');
  String get ugcContextLabel => _t('ugcContextLabel');
  String ugcContextHint(int min) => _f('ugcContextHint', {'min': '$min'});
  String get ugcNsfwLabel => _t('ugcNsfwLabel');
  String get ugcNsfwDesc => _t('ugcNsfwDesc');
  String get ugcEraLabel => _t('ugcEraLabel');
  String get ugcEraHint => _t('ugcEraHint');
  String get ugcCoverImageExistingButton => _t('ugcCoverImageExistingButton');
  String get ugcCoverImageNewButton => _t('ugcCoverImageNewButton');
  String get ugcStructureExtractionSubtitle => _t('ugcStructureExtractionSubtitle');
  String get ugcEpisodeGenerationSubtitle => _t('ugcEpisodeGenerationSubtitle');
  String get ugcWhatIfSectionTitle => _t('ugcWhatIfSectionTitle');
  String get ugcWhatIfSectionHint => _t('ugcWhatIfSectionHint');
  String get ugcWhatIfButton => _t('ugcWhatIfButton');
  String get ugcSequelButton => _t('ugcSequelButton');
  String get ugcWhatIfDuplicateRecommend => _t('ugcWhatIfDuplicateRecommend');
  String get ugcWhatIfChangeHint => _t('ugcWhatIfChangeHint');
  String get ugcWhatIfEventsAction => _t('ugcWhatIfEventsAction');
  String get ugcWhatIfStoryAction => _t('ugcWhatIfStoryAction');
  String get ugcWhatIfEventsDone => _t('ugcWhatIfEventsDone');
  String get ugcWhatIfStoryDone => _t('ugcWhatIfStoryDone');
  String get ugcWhatIfError => _t('ugcWhatIfError');
  String get ugcSequelHint => _t('ugcSequelHint');
  String get ugcSequelAction => _t('ugcSequelAction');
  String get ugcSequelDone => _t('ugcSequelDone');
  String get ugcFreeExtractButton => _t('ugcFreeExtractButton');
  String get ugcExtractingButton => _t('ugcExtractingButton');
  String get ugcPaidExtractButton => _t('ugcPaidExtractButton');
  String get ugcEpisodeGenerateButton => _t('ugcEpisodeGenerateButton');
  String get ugcEpisodeNextButton => _t('ugcEpisodeNextButton');
  String get ugcEpisodeDirectionHint => _t('ugcEpisodeDirectionHint');
  String get ugcEpisodeGenerating => _t('ugcEpisodeGenerating');
  String get ugcEpisodeExtracting => _t('ugcEpisodeExtracting');
  String get ugcEpisodeListTitle => _t('ugcEpisodeListTitle');
  String get ugcEpisodeLabel => _t('ugcEpisodeLabel');
  String get ugcEpisodeConfirmGenerate => _t('ugcEpisodeConfirmGenerate');
  String get ugcEpisodeGemInsufficient => _t('ugcEpisodeGemInsufficient');
  String get ugcContextHasNoEvents => _t('ugcContextHasNoEvents');
  String get ugcContextAutoFreeExtract => _t('ugcContextAutoFreeExtract');
  String get ugcSynopsisMinError => _t('ugcSynopsisMinError');
  String get ugcExtractionFastDesc => _t('ugcExtractionFastDesc');
  String get ugcExtractionPrecisionDesc => _t('ugcExtractionPrecisionDesc');
  String get ugcParticipantsHeader => _t('ugcParticipantsHeader');
  String get ugcMaxPlayersLabel => _t('ugcMaxPlayersLabel');
  String get ugcPlayersSuffix => _t('ugcPlayersSuffix');
  String get ugcGameModeLabel => _t('ugcGameModeLabel');
  String get ugcGameModeRealtime => _t('ugcGameModeRealtime');
  String get ugcGameModeTurn => _t('ugcGameModeTurn');
  String get ugcTurnLimitLabel => _t('ugcTurnLimitLabel');
  String get ugcTimeoutChangeLabel => _t('ugcTimeoutChangeLabel');
  String get ugcTimeoutChangeNone => _t('ugcTimeoutChangeNone');
  String get ugcTimeoutChangeMinor => _t('ugcTimeoutChangeMinor');
  String get ugcTimeoutChangeModerate => _t('ugcTimeoutChangeModerate');
  String get ugcTimeoutChangeDrastic => _t('ugcTimeoutChangeDrastic');
  String get ugcGameRulesLabel => _t('ugcGameRulesLabel');
  String get ugcGameRulesHint => _t('ugcGameRulesHint');
  String get ugcLateJoinLabel => _t('ugcLateJoinLabel');
  String get ugcPartyLimitLabel => _t('ugcPartyLimitLabel');
  String get ugcPartySoloPlay => _t('ugcPartySoloPlay');
  String get ugcPartyMembersSuffix => _t('ugcPartyMembersSuffix');
  String get ugcPartyChangeLabel => _t('ugcPartyChangeLabel');
  String get ugcIndividualActivityLabel => _t('ugcIndividualActivityLabel');
  String get ugcIndividualActivityDesc => _t('ugcIndividualActivityDesc');
  String get ugcTempSoloLabel => _t('ugcTempSoloLabel');
  String get ugcTempSoloDesc => _t('ugcTempSoloDesc');
  String get ugcCharacterSelectionLabel => _t('ugcCharacterSelectionLabel');
  String get ugcCharacterSelectionPlayer => _t('ugcCharacterSelectionPlayer');
  String get ugcCharacterSelectionRandom => _t('ugcCharacterSelectionRandom');
  String get ugcCharacterPublicLabel => _t('ugcCharacterPublicLabel');
  String get ugcCharactersSection => _t('ugcCharactersSection');
  String get ugcCountSuffix => _t('ugcCountSuffix');
  String get ugcRelationshipsSection => _t('ugcRelationshipsSection');
  String get ugcEventsSection => _t('ugcEventsSection');
  String get ugcAudioSection => _t('ugcAudioSection');
  String get ugcEvalButton => _t('ugcEvalButton');
  String get ugcFloatingTop => _t('ugcFloatingTop');
  String get ugcFloatingCharacters => _t('ugcFloatingCharacters');
  String get ugcFloatingRelations => _t('ugcFloatingRelations');
  String get ugcFloatingEvents => _t('ugcFloatingEvents');
  String get ugcFloatingRegister => _t('ugcFloatingRegister');
  String get ugcValidationTitleEmpty => _t('ugcValidationTitleEmpty');
  String ugcValidationCharName(int i) =>
      _f('ugcValidationCharName', {'index': '${i + 1}'});
  String ugcValidationSynopsisShort(int min, int current) =>
      _f('ugcValidationSynopsisShort', {'min': '$min', 'current': '$current'});
  String ugcValidationContextShort(int min, int current) =>
      _f('ugcValidationContextShort', {'min': '$min', 'current': '$current'});
  String get ugcTimeLimitUnlimited => _t('ugcTimeLimitUnlimited');
  String get ugcTimeLimitMinSuffix => _t('ugcTimeLimitMinSuffix');
  String get ugcTimeLimitHourSuffix => _t('ugcTimeLimitHourSuffix');
  String get ugcTimeReevalNow => _t('ugcTimeReevalNow');
  String ugcTimeMinutesAfter(String min, String time) =>
      _f('ugcTimeMinutesAfter', {'min': min, 'time': time});
  String ugcTimeHoursAfter(String h, String m, String time) =>
      _f('ugcTimeHoursAfter', {'h': h, 'm': m, 'time': time});
  String get ugcUnownedItemsTitle => _t('ugcUnownedItemsTitle');
  String get ugcUnownedItemsDesc => _t('ugcUnownedItemsDesc');
  String get ugcUnownedItemsExclude => _t('ugcUnownedItemsExclude');
  String get ugcDraftFoundTitle => _t('ugcDraftFoundTitle');
  String get ugcDraftFoundDesc => _t('ugcDraftFoundDesc');
  String get ugcDraftFoundResume => _t('ugcDraftFoundResume');
  String get ugcDraftFoundNew => _t('ugcDraftFoundNew');
  String get ugcDeleteTitle => _t('ugcDeleteTitle');
  String get ugcDeleteContent => _t('ugcDeleteContent');
  String get ugcDeleteWarning => _t('ugcDeleteWarning');
  String get ugcDeleteSuccess => _t('ugcDeleteSuccess');
  String get ugcCoverPickerTitle => _t('ugcCoverPickerTitle');
  String get ugcCoverPickerEmpty => _t('ugcCoverPickerEmpty');
  String get ugcCoverGenTitle => _t('ugcCoverGenTitle');
  String get ugcCoverGenCharacters => _t('ugcCoverGenCharacters');
  String get ugcCoverGenMaxChars => _t('ugcCoverGenMaxChars');
  String get ugcCoverGenStyleLabel => _t('ugcCoverGenStyleLabel');
  String get ugcCoverGenGenerate => _t('ugcCoverGenGenerate');
  String get ugcCharImageGenStyleSelect => _t('ugcCharImageGenStyleSelect');
  String get ugcCharCloseupKeepStyleHint =>
      _t('ugcCharCloseupKeepStyleHint');
  String get ugcAdultGenNoRefundNotice => _t('ugcAdultGenNoRefundNotice');
  String get ugcCharImageGenLoading => _t('ugcCharImageGenLoading');
  String get ugcCharImageModTitle => _t('ugcCharImageModTitle');
  String get ugcCharImageModQuestion => _t('ugcCharImageModQuestion');
  String get ugcCharImageModButton => _t('ugcCharImageModButton');
  String get ugcMediaLibError => _t('ugcMediaLibError');
  String get ugcExtractExistingDisabled => _t('ugcExtractExistingDisabled');
  String get ugcExtractNoTitle => _t('ugcExtractNoTitle');
  String ugcExtractSynopsisShort(int min) =>
      _f('ugcExtractSynopsisShort', {'min': '$min'});
  String ugcExtractContextShort(int min) =>
      _f('ugcExtractContextShort', {'min': '$min'});
  String get ugcExtractOverlapTitle => _t('ugcExtractOverlapTitle');
  String get ugcExtractOverlapContent => _t('ugcExtractOverlapContent');
  String get ugcContextEditWarning => _t('ugcContextEditWarning');
  String get ugcExtractButton => _t('ugcExtractButton');
  String get ugcExtractResultSaved => _t('ugcExtractResultSaved');
  String get ugcExtractError => _t('ugcExtractError');
  String get ugcExtractErrorDialogTitle => _t('ugcExtractErrorDialogTitle');
  String get ugcExtractCancelConfirmTitle => _t('ugcExtractCancelConfirmTitle');
  String get ugcExtractCancelConfirmMessage => _t('ugcExtractCancelConfirmMessage');
  String get ugcExtractCancelWaitButton => _t('ugcExtractCancelWaitButton');
  String get ugcExtractBackgroundButton => _t('ugcExtractBackgroundButton');
  String get ugcExtractStopButton => _t('ugcExtractStopButton');
  String get ugcExtractNoRefundNotice => _t('ugcExtractNoRefundNotice');
  String get ugcExtractPaidTitle => _t('ugcExtractPaidTitle');
  String get ugcExtractPaidConfirmExisting =>
      _t('ugcExtractPaidConfirmExisting');
  String get ugcExtractPaidConfirmNew => _t('ugcExtractPaidConfirmNew');
  String get ugcExtractPaidButton => _t('ugcExtractPaidButton');
  String get ugcExtractProgressAnalyzingScenes =>
      _t('ugcExtractProgressAnalyzingScenes');
  String get ugcExtractProgressAnalyzingFlow =>
      _t('ugcExtractProgressAnalyzingFlow');
  String get ugcExtractProgressAnalyzingRelations =>
      _t('ugcExtractProgressAnalyzingRelations');
  String get ugcExtractProgressTitle => _t('ugcExtractProgressTitle');
  String get ugcExtractProgressCharUnit => _t('ugcExtractProgressCharUnit');
  String get ugcExtractProgressSceneUnit => _t('ugcExtractProgressSceneUnit');
  String get ugcExtractCompleteTitle => _t('ugcExtractCompleteTitle');
  String ugcExtractCompleteMessage(int events, int chars) =>
      _f('ugcExtractCompleteMessage', {'events': '$events', 'chars': '$chars'});
  String get ugcExtractWarningTitle => _t('ugcExtractWarningTitle');
  String get ugcExtractWarningDesc => _t('ugcExtractWarningDesc');
  String get ugcExtractPaidError => _t('ugcExtractPaidError');
  String get ugcGemInsufficient => _t('ugcGemInsufficient');
  String get ugcExtractPaidGemInsufficient => _t('ugcExtractPaidGemInsufficient');
  String get ugcEvalErrorScoreTooLow => _t('ugcEvalErrorScoreTooLow');
  String get ugcEvalErrorNetwork => _t('ugcEvalErrorNetwork');
  String get ugcAutoSaveError => _t('ugcAutoSaveError');
  String get ugcSaveError => _t('ugcSaveError');
  String get ugcCharIdError => _t('ugcCharIdError');
  String get ugcContentLoadError => _t('ugcContentLoadError');
  String get ugcImageGenError => _t('ugcImageGenError');
  String get ugcRegisterSuccess => _t('ugcRegisterSuccess');
  String get ugcRegisterError => _t('ugcRegisterError');
  String get ugcAutoSaveSuccess => _t('ugcAutoSaveSuccess');
  String get ugcLeaveConfirmTitle => _t('ugcLeaveConfirmTitle');
  String get ugcLeaveConfirmMessage => _t('ugcLeaveConfirmMessage');
  String get ugcLeaveConfirmMessageWithRestore => _t('ugcLeaveConfirmMessageWithRestore');
  String get ugcRestoreSnapshotButton => _t('ugcRestoreSnapshotButton');
  String get ugcLeaveWithoutSaveButton => _t('ugcLeaveWithoutSaveButton');
  String get ugcEpisodeDeleteTooltip => _t('ugcEpisodeDeleteTooltip');
  String get ugcEpisodeDeleteTitle => _t('ugcEpisodeDeleteTitle');
  String get ugcEpisodeDeleteConfirm => _t('ugcEpisodeDeleteConfirm');
  String get ugcEpisodeDeleteSuccess => _t('ugcEpisodeDeleteSuccess');
  String get ugcEpisodeDeleteError => _t('ugcEpisodeDeleteError');
  String get ugcEpisodeRegenerateTooltip => _t('ugcEpisodeRegenerateTooltip');
  String get ugcEpisodeRegenerateTitle => _t('ugcEpisodeRegenerateTitle');
  String get ugcEpisodeRegenerateConfirm =>
      _t('ugcEpisodeRegenerateConfirm');
  String get ugcEpisodeRegenerateHint => _t('ugcEpisodeRegenerateHint');
  String get ugcEpisodeRegenerateSuccess =>
      _t('ugcEpisodeRegenerateSuccess');
  String get ugcSavePublishedTitle => _t('ugcSavePublishedTitle');
  String get ugcSavePublishedDesc => _t('ugcSavePublishedDesc');
  String get ugcSavePublishedButton => _t('ugcSavePublishedButton');
  String get ugcSavePublishedSuccess => _t('ugcSavePublishedSuccess');
  String get ugcUnlockEditTitle => _t('ugcUnlockEditTitle');
  String get ugcUnlockEditDesc => _t('ugcUnlockEditDesc');
  String get ugcUnlockEditButton => _t('ugcUnlockEditButton');
  String get ugcCharNameHint => _t('ugcCharNameHint');
  String get ugcGenderLabel => _t('ugcGenderLabel');
  String get ugcGenderUnknown => _t('ugcGenderUnknown');
  String get ugcGenderMale => _t('ugcGenderMale');
  String get ugcGenderFemale => _t('ugcGenderFemale');
  String get ugcAgeGroupLabel => _t('ugcAgeGroupLabel');
  String get ugcAgeGroupUnknown => _t('ugcAgeGroupUnknown');
  String get ugcAgeGroupChild => _t('ugcAgeGroupChild');
  String get ugcAgeGroupTeen => _t('ugcAgeGroupTeen');
  String get ugcAgeGroupYoungAdult => _t('ugcAgeGroupYoungAdult');
  String get ugcAgeGroupAdult => _t('ugcAgeGroupAdult');
  String get ugcAgeGroupMiddle => _t('ugcAgeGroupMiddle');
  String get ugcAgeGroupOld => _t('ugcAgeGroupOld');
  String get ugcVoiceSettingsTitle => _t('ugcVoiceSettingsTitle');
  String get ugcVoiceToneLabel => _t('ugcVoiceToneLabel');
  String get ugcVoiceToneEnergetic => _t('ugcVoiceToneEnergetic');
  String get ugcVoiceToneCold => _t('ugcVoiceToneCold');
  String get ugcVoiceToneAffectionate => _t('ugcVoiceToneAffectionate');
  String get ugcVoiceToneSickly => _t('ugcVoiceToneSickly');
  String get ugcVoiceToneCalm => _t('ugcVoiceToneCalm');
  String get ugcVoiceToneRough => _t('ugcVoiceToneRough');
  String get ugcVoiceToneNoble => _t('ugcVoiceToneNoble');
  String get ugcVoiceToneMysterious => _t('ugcVoiceToneMysterious');
  String get ugcVoicePitchLabel => _t('ugcVoicePitchLabel');
  String get ugcVoiceSpeedLabel => _t('ugcVoiceSpeedLabel');
  String get ugcVoicePreviewButton => _t('ugcVoicePreviewButton');
  String get ugcVoicePreviewTitle => _t('ugcVoicePreviewTitle');
  String get ugcVoicePreviewError => _t('ugcVoicePreviewError');
  String get ugcVoicePitchUnsupported => _t('ugcVoicePitchUnsupported');
  String get ugcEmotionBgmTitle => _t('ugcEmotionBgmTitle');
  String get ugcEmotionJoy => _t('ugcEmotionJoy');
  String get ugcEmotionAnger => _t('ugcEmotionAnger');
  String get ugcEmotionSadness => _t('ugcEmotionSadness');
  String get ugcEmotionPleasure => _t('ugcEmotionPleasure');
  String get ugcRequiredAppearanceLabel => _t('ugcRequiredAppearanceLabel');
  String get ugcPlayableLabel => _t('ugcPlayableLabel');
  String get ugcCharImageGenButtonNew => _t('ugcCharImageGenButtonNew');
  String get ugcCharImageGenButtonRegen => _t('ugcCharImageGenButtonRegen');
  String get ugcBgmGenButtonNew => _t('ugcBgmGenButtonNew');
  String get ugcBgmGenButtonRegen => _t('ugcBgmGenButtonRegen');
  String get ugcCharBgmGenButtonNew => _t('ugcCharBgmGenButtonNew');
  String get ugcCharBgmGenButtonRegen => _t('ugcCharBgmGenButtonRegen');
  String get ugcCharCloseupGenTitle => _t('ugcCharCloseupGenTitle');
  String get ugcCharCloseupGenButtonNew => _t('ugcCharCloseupGenButtonNew');
  String get ugcCharCloseupGenButtonRegen => _t('ugcCharCloseupGenButtonRegen');
  String get ugcCharDeleteTooltip => _t('ugcCharDeleteTooltip');
  String get ugcCharMergeAction => _t('ugcCharMergeAction');
  String get ugcCharDeleteAction => _t('ugcCharDeleteAction');
  String get ugcCharMergeSelectTitle => _t('ugcCharMergeSelectTitle');
  String get ugcCharMergeConfirmTitle => _t('ugcCharMergeConfirmTitle');
  String ugcCharMergeConfirmBody(String a, String b) =>
      _f('ugcCharMergeConfirmBody', {'a': a, 'b': b});
  String get ugcCharMergeConfirmButton => _t('ugcCharMergeConfirmButton');
  String get ugcCharMergeSuccess => _t('ugcCharMergeSuccess');
  String get ugcCharMergeError400 => _t('ugcCharMergeError400');
  String get ugcCharMergeError403 => _t('ugcCharMergeError403');
  String get ugcCharMergeErrorNetwork => _t('ugcCharMergeErrorNetwork');
  String get ugcCharMergeCandidatesTitle =>
      _t('ugcCharMergeCandidatesTitle');
  String get ugcCharMergeCandidatesDesc => _t('ugcCharMergeCandidatesDesc');
  String get ugcCharMergeCandidatesSkip => _t('ugcCharMergeCandidatesSkip');
  String get ugcCharMergeCandidatesApply =>
      _t('ugcCharMergeCandidatesApply');
  String get ugcCharProtagonistMarker => _t('ugcCharProtagonistMarker');
  String get ugcBehavioralInfo => _t('ugcBehavioralInfo');
  String get ugcAddFieldButton => _t('ugcAddFieldButton');
  String get ugcRelationshipAffection => _t('ugcRelationshipAffection');
  String get ugcRelationshipHostility => _t('ugcRelationshipHostility');
  String get ugcRelationshipTrust => _t('ugcRelationshipTrust');
  String get ugcRelationshipFear => _t('ugcRelationshipFear');
  String get ugcEventNameLabel => _t('ugcEventNameLabel');
  String get ugcEventNameHint => _t('ugcEventNameHint');
  String get ugcEventStageRange => _t('ugcEventStageRange');
  String get ugcEventPriority => _t('ugcEventPriority');
  String get ugcEventTriggersTitle => _t('ugcEventTriggersTitle');
  String get ugcEventTriggersEventStages => _t('ugcEventTriggersEventStages');
  String get ugcEventTriggersEventResults => _t('ugcEventTriggersEventResults');
  String get ugcEventTriggersCharStates => _t('ugcEventTriggersCharStates');
  String get ugcEventTriggersCharRelations =>
      _t('ugcEventTriggersCharRelations');
  String get ugcEventTriggersCharLocations =>
      _t('ugcEventTriggersCharLocations');
  String get ugcEventTriggersTime => _t('ugcEventTriggersTime');
  String get ugcEventTriggersRequiredChars =>
      _t('ugcEventTriggersRequiredChars');
  String get ugcEventTriggersForbiddenChars =>
      _t('ugcEventTriggersForbiddenChars');
  String get ugcEventTriggersNoCondition => _t('ugcEventTriggersNoCondition');
  String get ugcTriggerCharDropdown => _t('ugcTriggerCharDropdown');
  String get ugcTriggerEventDropdown => _t('ugcTriggerEventDropdown');
  String get ugcTriggerTimeHint => _t('ugcTriggerTimeHint');
  String get ugcTriggerLocationHint => _t('ugcTriggerLocationHint');
  String get ugcTriggerResultHint => _t('ugcTriggerResultHint');
  String get ugcTriggerMinLabel => _t('ugcTriggerMinLabel');
  String get ugcTriggerMaxLabel => _t('ugcTriggerMaxLabel');
  String get ugcMainThemeBgm => _t('ugcMainThemeBgm');
  String get ugcBgmNone => _t('ugcBgmNone');
  String get ugcBgmShopNote => _t('ugcBgmShopNote');
  String ugcUnownedItemMsg(String name) =>
      _f('ugcUnownedItemMsg', {'name': name});
  String get ugcUnownedItemPriceLabel => _t('ugcUnownedItemPriceLabel');
  String get ugcUnownedItemPurchase => _t('ugcUnownedItemPurchase');
  String get ugcUnownedItemPurchaseSuccess =>
      _t('ugcUnownedItemPurchaseSuccess');
  String get ugcUnownedItemPurchaseError => _t('ugcUnownedItemPurchaseError');
  String get ugcMediaPickerTitle => _t('ugcMediaPickerTitle');
  String get ugcMediaPickerEmpty => _t('ugcMediaPickerEmpty');
  String get ugcIncludeAllMedia => _t('ugcIncludeAllMedia');
  String ugcContextOverLimitConfirm(String count, String limit) =>
      _f('ugcContextOverLimitConfirm', {'count': count, 'limit': limit});
  String get ugcCharNameEmpty => _t('ugcCharNameEmpty');
  String get ugcEvalScoreTotal => _t('ugcEvalScoreTotal');
  String get ugcEvalResultMasterpiece => _t('ugcEvalResultMasterpiece');
  String get ugcEvalResultPass => _t('ugcEvalResultPass');
  String get ugcEvalResultFail => _t('ugcEvalResultFail');
  String get ugcEvalScoreOriginality => _t('ugcEvalScoreOriginality');
  String get ugcEvalScoreImmersion => _t('ugcEvalScoreImmersion');
  String get ugcEvalScoreCharacter => _t('ugcEvalScoreCharacter');
  String get ugcEvalScoreInteractivity => _t('ugcEvalScoreInteractivity');
  String get ugcEvalScoreSuffix => _t('ugcEvalScoreSuffix');
  String get ugcEvalRegisterButton => _t('ugcEvalRegisterButton');
  String get ugcEvalReasonLabel => _t('ugcEvalReasonLabel');

  // Dynamic field labels (used by _kCharStaticFields / _kCharBehavioralFields / _kEventOptionalFields)
  String charFieldLabel(String key) => _t('cf_$key');
  String charFieldHint(String key) => _t('cfh_$key');
  String eventFieldLabel(String key) => _t('ef_$key');
  String eventFieldHint(String key) => _t('efh_$key');
  String eventStageLabel(int stage) => _t('stage_$stage');

  // ── Language Settings ─────────────────────────────────────────────────────
  String get langSettingsTitle => _t('langSettingsTitle');
  String get langSettingsUiLanguage => _t('langSettingsUiLanguage');
  String get langSettingsGameLanguage => _t('langSettingsGameLanguage');
  String get langSettingsGameLanguageSub => _t('langSettingsGameLanguageSub');
  String get langKo => _t('langKo');
  String get langEn => _t('langEn');
  String get langJa => _t('langJa');
  String get langZh => _t('langZh');
  String get langSettingsSaved => _t('langSettingsSaved');

  // ── Settings Screen ───────────────────────────────────────────────────────
  String get settingsTitle => _t('settingsTitle');
  String get settingsVolumeSection => _t('settingsVolumeSection');
  String get settingsSfxLabel => _t('settingsSfxLabel');
  String get settingsLanguageSection => _t('settingsLanguageSection');
  String get settingsGameplayLabel => _t('settingsGameplayLabel');
  String get settingsSaveFailed => _t('settingsSaveFailed');
  String get settingsNotificationSection => _t('settingsNotificationSection');
  String get settingsNotificationLabel => _t('settingsNotificationLabel');
  String get settingsNotificationDesc => _t('settingsNotificationDesc');
  String get settingsNotificationConsentTitle => _t('settingsNotificationConsentTitle');
  String get settingsNotificationConsentBody => _t('settingsNotificationConsentBody');
  String get settingsNotificationRevokeTitle => _t('settingsNotificationRevokeTitle');
  String get settingsNotificationRevokeBody => _t('settingsNotificationRevokeBody');
  String get authNotificationConsentLabel => _t('authNotificationConsentLabel');
  String get notificationPanelTitle => _t('notificationPanelTitle');
  String get notificationPanelEmpty => _t('notificationPanelEmpty');
  String get multiLobbyInviteShareTooltip => _t('multiLobbyInviteShareTooltip');
  String get multiLobbyInviteShareText => _t('multiLobbyInviteShareText');
  String get settingsThemeSection => _t('settingsThemeSection');
  String get settingsThemeLabel => _t('settingsThemeLabel');
  String get settingsThemeLight => _t('settingsThemeLight');
  String get settingsThemeDark => _t('settingsThemeDark');
  String get settingsThemeSystem => _t('settingsThemeSystem');

  // ── String data ───────────────────────────────────────────────────────────

  // ── Added: multilingual audit follow-up ──────────────────────────
  String get noticeListTitle => _t('noticeListTitle');
  String get noticeLoadError => _t('noticeLoadError');
  String get noticeEmpty => _t('noticeEmpty');
  String get noticeImportantBadge => _t('noticeImportantBadge');
  String get noticeTitle => _t('noticeTitle');
  String get noticeImportantNotice => _t('noticeImportantNotice');
  String get noticeNoMorePosts => _t('noticeNoMorePosts');
  String get privacyPolicyTitle => _t('privacyPolicyTitle');
  String get privacyFallbackText => _t('privacyFallbackText');
  String get volumeSettingsTitle => _t('volumeSettingsTitle');
  String get volumeBgmSubtitle => _t('volumeBgmSubtitle');
  String get volumeSfxLabel => _t('volumeSfxLabel');
  String get volumeSfxSubtitle => _t('volumeSfxSubtitle');
  String multiSubmittedCount(String submitted, String total) => _f('multiSubmittedCount', {'submitted': submitted, 'total': total});
  String get notifJustNow => _t('notifJustNow');
  String notifMinutesAgo(String minutes) => _f('notifMinutesAgo', {'minutes': minutes});
  String notifHoursAgo(String hours) => _f('notifHoursAgo', {'hours': hours});
  String notifDaysAgo(String days) => _f('notifDaysAgo', {'days': days});
  String get ratingSubmitSuccess => _t('ratingSubmitSuccess');
  String get ratingAlreadyRated => _t('ratingAlreadyRated');
  String get ratingSubmitError => _t('ratingSubmitError');
  String get ratingUnknownError => _t('ratingUnknownError');
  String get voteExpelTitle => _t('voteExpelTitle');
  String get voteJoinRequestTitle => _t('voteJoinRequestTitle');
  String voteExpelMessage(String uid) => _f('voteExpelMessage', {'uid': uid});
  String voteJoinMessage(String uid) => _f('voteJoinMessage', {'uid': uid});
  String voteCompletedLabel(String response) => _f('voteCompletedLabel', {'response': response});
  String get voteReject => _t('voteReject');
  String get voteAgree => _t('voteAgree');
  String get voteAbstain => _t('voteAbstain');
  String get votePending => _t('votePending');
  String get mediaAvailability24h => _t('mediaAvailability24h');
  String get mediaPartyShare => _t('mediaPartyShare');
  String get mediaDownloadButton => _t('mediaDownloadButton');
  String creatorStatusWithScore(String status, String score) => _f('creatorStatusWithScore', {'status': status, 'score': score});
  String charCountMinimum(String minimum) => _f('charCountMinimum', {'minimum': minimum});
  String get seeMore => _t('seeMore');
  String get adErrorDisabled => _t('adErrorDisabled');
  String get adErrorWebUnsupported => _t('adErrorWebUnsupported');
  String get adErrorNotReady => _t('adErrorNotReady');
  String get adErrorPlayback => _t('adErrorPlayback');
  String get adErrorDailyLimitExceeded => _t('adErrorDailyLimitExceeded');
  String get purchaseStreamError => _t('purchaseStreamError');
  String get purchaseStoreUnavailable => _t('purchaseStoreUnavailable');
  String purchaseProductNotFound(String productId) => _f('purchaseProductNotFound', {'productId': productId});
  String get purchaseStoreConnectFailed => _t('purchaseStoreConnectFailed');
  String get purchaseFailed => _t('purchaseFailed');
  String get purchaseProSubscriptionActivated => _t('purchaseProSubscriptionActivated');
  String purchaseGemCharged(String balance) => _f('purchaseGemCharged', {'balance': balance});
  String get purchaseVerificationFailed => _t('purchaseVerificationFailed');
  String storeGemCount(String count) => _f('storeGemCount', {'count': count});
  String storeCashCost(String cost) => _f('storeCashCost', {'cost': cost});
  String linkedPhoneRewardGranted(String balance) => _f('linkedPhoneRewardGranted', {'balance': balance});
  String get linkedPhoneVerifyErrorDuplicate => _t('linkedPhoneVerifyErrorDuplicate');
  String get linkedPhoneVerifyErrorGeneric => _t('linkedPhoneVerifyErrorGeneric');
  String authVerificationFailed(String message) => _f('authVerificationFailed', {'message': message});
  String get authVerificationRequestFailed => _t('authVerificationRequestFailed');
  String get authInvalidVerificationCode => _t('authInvalidVerificationCode');
  String get authCredentialAlreadyLinked => _t('authCredentialAlreadyLinked');
  String authErrorWithMessage(String message) => _f('authErrorWithMessage', {'message': message});
  String get authVerifyButton => _t('authVerifyButton');
  String get authSendCodeButton => _t('authSendCodeButton');
  String get authDefaultNickname => _t('authDefaultNickname');
  String get authSignupServerError => _t('authSignupServerError');
  String get authDefaultUserName => _t('authDefaultUserName');
  String authGoogleError(String message) => _f('authGoogleError', {'message': message});
  String authSignInFailed(String message) => _f('authSignInFailed', {'message': message});
  String authAppleError(String message) => _f('authAppleError', {'message': message});
  String authAppleSignInFailed(String message) => _f('authAppleSignInFailed', {'message': message});
  String get authTermsAgreementTemplate => _t('authTermsAgreementTemplate');
  String get authTermsLabel => _t('authTermsLabel');
  String get profileCategoryPrefTitle => _t('profileCategoryPrefTitle');
  String get profileCategoryAll => _t('profileCategoryAll');
  String get profileCategoryFemale => _t('profileCategoryFemale');
  String get profileCategoryMale => _t('profileCategoryMale');
  String get profilePlayModeTitle => _t('profilePlayModeTitle');
  String get profilePlayModeAll => _t('profilePlayModeAll');
  String get profilePlayModeSingle => _t('profilePlayModeSingle');
  String get profilePlayModeMulti => _t('profilePlayModeMulti');
  String get profileChangePasswordTitle => _t('profileChangePasswordTitle');
  String get profileChangePasswordFillAll => _t('profileChangePasswordFillAll');
  String get profileChangePasswordTooShort => _t('profileChangePasswordTooShort');
  String get profileChangePasswordConfirmMismatch => _t('profileChangePasswordConfirmMismatch');
  String get profileChangePasswordSuccess => _t('profileChangePasswordSuccess');
  String get profileChangePasswordUserNotFound => _t('profileChangePasswordUserNotFound');
  String get profileChangePasswordWrongCurrent => _t('profileChangePasswordWrongCurrent');
  String get profileChangePasswordTooWeak => _t('profileChangePasswordTooWeak');
  String profileChangePasswordFailed(String message) => _f('profileChangePasswordFailed', {'message': message});
  String get profileChangePasswordRetry => _t('profileChangePasswordRetry');
  String get profileChangePasswordCurrentLabel => _t('profileChangePasswordCurrentLabel');
  String get profileChangePasswordCurrentHint => _t('profileChangePasswordCurrentHint');
  String get profileChangePasswordNewLabel => _t('profileChangePasswordNewLabel');
  String get profileChangePasswordNewHint => _t('profileChangePasswordNewHint');
  String get profileChangePasswordConfirmLabel => _t('profileChangePasswordConfirmLabel');
  String get profileChangePasswordConfirmHint => _t('profileChangePasswordConfirmHint');
  String get profileChangePasswordSubmit => _t('profileChangePasswordSubmit');
  String get profileSavePreferenceFailed => _t('profileSavePreferenceFailed');
  String durationHoursLabel(String hours) => _f('durationHoursLabel', {'hours': hours});
  String durationMinutesLabel(String minutes) => _f('durationMinutesLabel', {'minutes': minutes});
  String get multiLobbyRoomAppbarTitle => _t('multiLobbyRoomAppbarTitle');
  String get multiLobbyRoomNameHintOptional => _t('multiLobbyRoomNameHintOptional');
  String get multiLobbyAvailableRooms => _t('multiLobbyAvailableRooms');
  String get multiLobbyNoWaitingRooms => _t('multiLobbyNoWaitingRooms');
  String multiLobbyPlayersCount(String players, String max) => _f('multiLobbyPlayersCount', {'players': players, 'max': max});
  String get multiLobbyJoinFailed => _t('multiLobbyJoinFailed');
  String get multiLobbyFull => _t('multiLobbyFull');
  String get multiLobbySetRoomName => _t('multiLobbySetRoomName');
  String get multiLobbyReadyComplete => _t('multiLobbyReadyComplete');
  String get multiLobbyReady => _t('multiLobbyReady');
  String get multiLobbyRoomNameTitle => _t('multiLobbyRoomNameTitle');
  String get multiLobbyRoomNameInputHint => _t('multiLobbyRoomNameInputHint');
  String get searchAppbarTitle => _t('searchAppbarTitle');
  String get searchHint => _t('searchHint');
  String get searchTrendingQueries => _t('searchTrendingQueries');
  String get searchTrendingAuthors => _t('searchTrendingAuthors');
  String get searchRecentSearches => _t('searchRecentSearches');
  String get searchClearAll => _t('searchClearAll');
  String get searchNoData => _t('searchNoData');
  String get searchError => _t('searchError');
  String get searchNoResults => _t('searchNoResults');

  // ── Added: multilingual audit follow-up batch 2 ──────────────────
  String get dashCashRateLoadError => _t('dashCashRateLoadError');
  String get dashCashRateTitle => _t('dashCashRateTitle');
  String dashCashRateDate(String date) => _f('dashCashRateDate', {'date': date});
  String get dashCashRateGemUnit => _t('dashCashRateGemUnit');
  String get dashCashUnit => _t('dashCashUnit');
  String get unitFam => _t('unitFam');
  String get unitChoFam => _t('unitChoFam');
  String get dashFamUsageHint => _t('dashFamUsageHint');
  String get dashCashRateRevenueRate => _t('dashCashRateRevenueRate');
  String get dashCashRateExpectedRoyalty => _t('dashCashRateExpectedRoyalty');
  String get dashCashRateFootnote => _t('dashCashRateFootnote');
  String gameplayDebugSheetError(String message) => _f('gameplayDebugSheetError', {'message': message});
  String get gameplayVolumeZero => _t('gameplayVolumeZero');
  String get multiGameplaySharedToParty => _t('multiGameplaySharedToParty');
  String get multiGameplayShareFailed => _t('multiGameplayShareFailed');
  String multiGameplayTurnCount(String count) => _f('multiGameplayTurnCount', {'count': count});
  String get multiGameplayRealtimeMode => _t('multiGameplayRealtimeMode');
  String get multiGameplayTurnBasedMode => _t('multiGameplayTurnBasedMode');
  String get multiGameplaySceneGenerationFailed => _t('multiGameplaySceneGenerationFailed');
  String get multiGameplayResubmitAction => _t('multiGameplayResubmitAction');
  String get multiGameplayExpelVote => _t('multiGameplayExpelVote');
  String get multiGameplayJoinRequest => _t('multiGameplayJoinRequest');
  String get multiGameplayApproved => _t('multiGameplayApproved');
  String get multiGameplayRejected => _t('multiGameplayRejected');
  String get partyChatTabLabel => _t('partyChatTabLabel');
  String get partyChatLoadOlderMessages => _t('partyChatLoadOlderMessages');
  String get partyChatNoOtherPlayers => _t('partyChatNoOtherPlayers');
  String partyChatPartyLabelWithNick(String nick) => _f('partyChatPartyLabelWithNick', {'nick': nick});
  String get partyChatPartyLabel => _t('partyChatPartyLabel');
  String get partyChatMyMedia => _t('partyChatMyMedia');
  String get partyChatNoGeneratedMedia => _t('partyChatNoGeneratedMedia');
  String get partyChatNoSharedMedia => _t('partyChatNoSharedMedia');
  String get partyChatMessageHint => _t('partyChatMessageHint');

  // ── Added: multilingual audit follow-up batch 3 ──────────────────
  String get eventPriorityUrgent => _t('eventPriorityUrgent');
  String get eventPriorityMain => _t('eventPriorityMain');
  String get eventPrioritySub => _t('eventPrioritySub');
  String get eventPriorityDaily => _t('eventPriorityDaily');
  String get eventStageNone => _t('eventStageNone');
  String get eventStageIntro => _t('eventStageIntro');
  String get eventStageDevelop => _t('eventStageDevelop');
  String get eventStageCrisis => _t('eventStageCrisis');
  String get eventStageClimax => _t('eventStageClimax');
  String get eventStageConclusion => _t('eventStageConclusion');
  String get eventStageEnd => _t('eventStageEnd');
  String get ugcStatStamina => _t('ugcStatStamina');
  String get ugcStatReason => _t('ugcStatReason');
  String get ugcStatWill => _t('ugcStatWill');
  String get ugcStatInjury => _t('ugcStatInjury');
  String get ugcStatStress => _t('ugcStatStress');
  String get ugcStatFatigue => _t('ugcStatFatigue');
  String get ugcTriggerRelationAffection => _t('ugcTriggerRelationAffection');
  String get ugcTriggerRelationHostility => _t('ugcTriggerRelationHostility');
  String get ugcTriggerRelationTrust => _t('ugcTriggerRelationTrust');
  String get ugcTriggerRelationFear => _t('ugcTriggerRelationFear');
  String get ugcCharUnnamed => _t('ugcCharUnnamed');
  String get ugcCharCloseupModTitle => _t('ugcCharCloseupModTitle');
  String get ugcCharCloseupModQuestion => _t('ugcCharCloseupModQuestion');
  String get ugcCharCloseupModButton => _t('ugcCharCloseupModButton');
  String ugcDeleteTitleConfirm(String name, String title) => _f('ugcDeleteTitleConfirm', {'name': name, 'title': title});
  String ugcCharDefaultName(String index) => _f('ugcCharDefaultName', {'index': index});
  String get ugcCharProtagonistLabel => _t('ugcCharProtagonistLabel');
  String get ugcEvalNsfwLabel => _t('ugcEvalNsfwLabel');
  String get ugcEvalNsfwNormal => _t('ugcEvalNsfwNormal');
  String get ugcEvalCopyrightLabel => _t('ugcEvalCopyrightLabel');
  String get ugcEvalCopyrightClear => _t('ugcEvalCopyrightClear');
  String get ugcEvalCopyrightFlagged => _t('ugcEvalCopyrightFlagged');
  String get ugcEvalNsfwBlockedWarning => _t('ugcEvalNsfwBlockedWarning');

  // ── Added: BGM composer follow-up ──────────────────────────────
  String get ugcFreeExtractLimit => _t('ugcFreeExtractLimit');
  String get ugcBgmAiGenerated => _t('ugcBgmAiGenerated');
  String ugcBgmPlanGenerationFailed(String message) => _f('ugcBgmPlanGenerationFailed', {'message': message});
  String get ugcBgmInsufficientGem => _t('ugcBgmInsufficientGem');
  String ugcBgmCompositionFailed(String message) => _f('ugcBgmCompositionFailed', {'message': message});
  String get ugcBgmMainThemeLabel => _t('ugcBgmMainThemeLabel');
  String get ugcBgmComposerTitle => _t('ugcBgmComposerTitle');
  String get ugcBgmPlanningInProgress => _t('ugcBgmPlanningInProgress');
  String ugcBgmComposingInProgress(String seconds) => _f('ugcBgmComposingInProgress', {'seconds': seconds});
  String get ugcBgmComposingDetail => _t('ugcBgmComposingDetail');
  String get ugcBgmGenerationComplete => _t('ugcBgmGenerationComplete');
  String get ugcBgmPlanSongTitle => _t('ugcBgmPlanSongTitle');
  String get ugcBgmPlanGenre => _t('ugcBgmPlanGenre');
  String get ugcBgmPlanStyle => _t('ugcBgmPlanStyle');
  String get ugcBgmPlanMood => _t('ugcBgmPlanMood');
  String get ugcBgmPlanSongStructure => _t('ugcBgmPlanSongStructure');
  String get ugcBgmStopButton => _t('ugcBgmStopButton');
  String get ugcBgmListenButton => _t('ugcBgmListenButton');
  String get ugcBgmReplanButton => _t('ugcBgmReplanButton');
  String get ugcBgmComposeButton => _t('ugcBgmComposeButton');
  String get ugcBgmPreviewTitle => _t('ugcBgmPreviewTitle');
  String get ugcBgmSaveRequiredError => _t('ugcBgmSaveRequiredError');
  String get ugcBgmCharacterIdNotFound => _t('ugcBgmCharacterIdNotFound');

  // ── Added: game debug panel follow-up ──────────────────────────
  String gameDebugTempCharSuffix(String hint) => _f('gameDebugTempCharSuffix', {'hint': hint});
  String gameDebugOutcomeLine(String outcome) => _f('gameDebugOutcomeLine', {'outcome': outcome});
  String gameDebugTimeArrowLine(String time) => _f('gameDebugTimeArrowLine', {'time': time});
  String gameDebugPlaceArrowLine(String place) => _f('gameDebugPlaceArrowLine', {'place': place});
  String gameDebugParenLine(String label, String content) => _f('gameDebugParenLine', {'label': label, 'content': content});
  String get gameDebugEmotionLabel => _t('gameDebugEmotionLabel');
  String get gameDebugEnergyLabel => _t('gameDebugEnergyLabel');
  String get gameDebugImpairmentLabel => _t('gameDebugImpairmentLabel');
  String gameDebugLocationArrowLine(String location) => _f('gameDebugLocationArrowLine', {'location': location});
  String gameDebugOutfitLine(String outfit) => _f('gameDebugOutfitLine', {'outfit': outfit});
  String gameDebugHairLine(String hair) => _f('gameDebugHairLine', {'hair': hair});
  String get gameDebugAppearanceLabel => _t('gameDebugAppearanceLabel');
  String gameDebugSecretLine(String secret) => _f('gameDebugSecretLine', {'secret': secret});
  String get gameDebugNoChangeCompact => _t('gameDebugNoChangeCompact');
  String gameDebugEventActivatedLine(String events) => _f('gameDebugEventActivatedLine', {'events': events});
  String get gameDebugNoChanges => _t('gameDebugNoChanges');
  String get gameDebugNoStageChanges => _t('gameDebugNoStageChanges');
  String gameDebugStageTransition(String event, String prev, String curr) => _f('gameDebugStageTransition', {'event': event, 'prev': prev, 'curr': curr});
  String get gameDebugReferencedSceneSection => _t('gameDebugReferencedSceneSection');
  String gameDebugSceneIdLine(String id) => _f('gameDebugSceneIdLine', {'id': id});
  String gameDebugScenePositionLine(String pct) => _f('gameDebugScenePositionLine', {'pct': pct});
  String get gameDebugPromptCharsSection => _t('gameDebugPromptCharsSection');
  String get gameDebugNoActiveEvents => _t('gameDebugNoActiveEvents');
  String gameDebugSimilarityLine(String value) => _f('gameDebugSimilarityLine', {'value': value});
  String get gameDebugNoStateChanges => _t('gameDebugNoStateChanges');
  String get gameDebugLocationLabel => _t('gameDebugLocationLabel');
  String get gameDebugRelationshipsSection => _t('gameDebugRelationshipsSection');
  String get gameDebugNoRelationshipChanges => _t('gameDebugNoRelationshipChanges');
  String get gameDebugBgmNone => _t('gameDebugBgmNone');
  String gameDebugBgmLine(String trackType, String url, String action) => _f('gameDebugBgmLine', {'trackType': trackType, 'url': url, 'action': action});
  String gameDebugSfxLine(String sfx) => _f('gameDebugSfxLine', {'sfx': sfx});
  String get gameDebugTtsNone => _t('gameDebugTtsNone');
  String gameDebugTtsDefault(String charId) => _f('gameDebugTtsDefault', {'charId': charId});
  String get gameDebugRawStateChangesSection => _t('gameDebugRawStateChangesSection');
  String get gameDebugStageChangesSection => _t('gameDebugStageChangesSection');
  String gameDebugTimeLine(String value) => _f('gameDebugTimeLine', {'value': value});
  String gameDebugPlaceLine(String value) => _f('gameDebugPlaceLine', {'value': value});

  // ── Added: match-rate description (frontend) ──────────────────
  String get gameMatchRateExcellent => _t('gameMatchRateExcellent');
  String get gameMatchRateGreat => _t('gameMatchRateGreat');
  String get gameMatchRateHalf => _t('gameMatchRateHalf');
  String get gameMatchRateDifferent => _t('gameMatchRateDifferent');
  static const Map<String, Map<String, String>> _l = {
    'ko': _ko,
    'en': _en,
    'ja': _ja,
    'zh': _zh,
  };

  // placeholder — filled in subsequent steps
  static const Map<String, String> _ko = {
    'model3d_title': '캐릭터 3D',
    'model3d_description': '휴대폰에서 모델을 렌더링해 이미지·비디오 AI 참조로 저장합니다.',
    'model3d_jobId': '작업 ID',
    'model3d_load': '상태 불러오기',
    'model3d_admin': '관리자: 3D 모델 생성',
    'model3d_seed': '시드',
    'model3d_create': '유료 모델 생성 요청',
    'model3d_paidNotice': '실제 콘텐츠·캐릭터 ID를 입력하세요. Studio 노드 ID와 다릅니다. 외부 생성 API 비용이 발생하며, 같은 입력은 재사용하지만 seed 변경은 새 유료 생성입니다.',
    'model3d_advance': '생성 상태 확인·계속',
    'model3d_foreground': '렌더링 중에는 앱을 열어 두세요. 백그라운드·잠금 전환 시 중단하며 같은 작업 ID로 재시도할 수 있습니다.',
    'model3d_render': '휴대폰에서 8장 렌더·저장',
    'model3d_review': '전신·상반신 8장이 원본 캐릭터와 일치하는지 확인하세요. 클라이언트 업로드는 형식만 검증되며 자동 승인되지 않습니다.',
    'model3d_apply': 'AI 생성용 참조로 적용',
    'model3d_applied': '참조 적용 완료',
    'model3d_stale': '원본 또는 소유자가 변경되어 이 작업을 적용할 수 없습니다.',
    'model3d_progress': '처리 중',
    'model3d_status_pending': '접수 대기',
    'model3d_status_submitting': '접수 중',
    'model3d_status_generating': '외부 API에서 모델 생성 중',
    'model3d_status_rendering': '모델 보관 중',
    'model3d_status_awaiting_client_render': '기기 렌더링 준비 완료',
    'model3d_status_ready': '검수 가능',
    'model3d_status_failed': '생성 실패',
    'model3d_status_render_failed': '렌더 실패',
    'model3d_status_stale': '원본 변경됨',
    'model3d_status_submission_unknown': '접수 불확실: 관리자 복구 필요',
    'model3d_status_deleting': '삭제 중',
    'model3d_status_deleted': '삭제됨',
    'model3d_view_front': '정면 후보',
    'model3d_view_left': '좌측 후보',
    'model3d_view_back': '후면 후보',
    'model3d_view_right': '우측 후보',
    'model3d_view_front_closeup': '정면 상반신',
    'model3d_view_left_closeup': '좌측 상반신',
    'model3d_view_back_closeup': '후면 상반신',
    'model3d_view_right_closeup': '우측 상반신',
    'model3d_error_MODEL3D_TAB_HIDDEN': '탭이 숨겨져 중단했습니다. 탭을 표시한 뒤 다시 렌더하세요.',
    'model3d_error_MODEL3D_API_NOT_CONFIGURED': '미디어 API 주소가 설정되지 않았습니다.',
    'model3d_error_MODEL3D_DISABLED': '서버에서 3D 기능이 아직 활성화되지 않았습니다.',
    'model3d_error_ACCESS_DENIED': '권한이 없습니다. 생성은 관리자, 검수·적용은 작가 또는 관리자만 가능합니다.',
    'model3d_error_MODEL3D_RENDER_PROFILE_MISMATCH': '렌더 규격이 다릅니다. 최신 화면과 서버 버전을 확인하세요.',
    'model3d_error_MODEL3D_CONTEXT_LOST': 'GPU 연결이 끊겼습니다. 다른 GPU 작업을 닫고 재시도하세요.',
    'model3d_error_MODEL3D_IN_PROGRESS': '같은 작업이 처리 중입니다. 잠시 후 상태를 다시 불러오세요.',
    'model3d_unsupported': '모바일 렌더링은 Android·iOS 앱에서 지원합니다.',
    'model3d_error_MODEL3D_WRONG_CHARACTER': '선택한 콘텐츠·캐릭터의 작업이 아닙니다.',
    'model3d_error_MODEL3D_INVALID_SEED': '시드는 0부터 2147483647 사이의 정수여야 합니다.',
    'model3d_error_MODEL3D_RENDER_FAILED': '렌더링에 실패했습니다. 앱을 열어 둔 채 재시도하세요.',
    'model3d_error_MODEL3D_RENDER_CANCELLED': '렌더링이 중단되었습니다. 같은 작업 ID로 재시도하세요.',
    'cancel': '취소', 'confirm': '확인', 'delete': '삭제', 'close': '닫기',
    'homeWorkIntroPlayButton': '플레이',
    'reportUserTitle': '사용자 신고',
    'reportUserConfirm': "'{name}'님을 신고하시겠습니까? 신고 대화 내용이 저장됩니다.",
    'supportCenterTitle': '고객센터',
    'supportCenterSubtitle': '문의, 신고, 약관 조회',
    'supportInquiry': '문의하기',
    'supportReport': '신고하기',
    'supportTerms': '약관 조회',
    'supportInquiryHint': '문의 내용을 입력하세요.',
    'supportReportHint': '신고 내용을 입력하세요.',
    'supportSubmit': '제출',
    'supportSubmitted': '접수되었습니다. 검토 후 조치됩니다.',
    'supportCategoryLabel': '유형 선택',
    'supportCategoryRequired': '유형을 선택해 주세요.',
    'inquiryCategoryPayment': '결제/환불',
    'inquiryCategoryBug': '버그/오류',
    'inquiryCategoryAccount': '계정',
    'inquiryCategoryContent': '콘텐츠',
    'inquiryCategoryOther': '기타',
    'termsTitle': '이용약관 및 개인정보 처리방침',
    'save': '저장', 'retry': '재시도', 'none': '없음', 'later': '나중에',
    'complete': '완료', 'allowed': '허용', 'denied': '불허',
    'possible': '가능', 'impossible': '불가',
    'public': '공개', 'private': '비공개',
    'moderationBlockedTitle': '검수에 의해 차단됨',
    'moderationBlockedDesc': '아래 사유로 인해 내용이 차단되었습니다. 내용을 수정한 후 다시 시도해 주세요.',
    'moderationCategoryProfanity': '욕설',
    'moderationCategoryPersonalInfo': '개인정보',
    'moderationCategoryCopyright': '저작권',
    'moderationCategorySexual': '성인물',
    'moderationCategoryViolence': '폭력성',
    'moderationCategoryPolitics': '정치',
    'moderationCategoryHate': '혐오 표현',
    'moderationCategorySelfHarm': '자해·자살',
    'moderationCategoryCrime': '범죄 조장',
    'mediaLibraryTooltip': '미디어 보관함',
    'homeAppbarTitle': '지금 플레이',
    'homeJoinSessionTooltip': '멀티 세션 참여',
    'homeSearchPlaceholder': '콘텐츠 검색...',
    'homeMultiSessionStartFailed': '멀티 세션 생성에 실패했습니다.',
    'homeMultiSessionJoinTitle': '멀티 세션 참여',
    'homeSessionIdHint': '세션 ID를 입력하세요',
    'homeJoinButton': '참여',
    'homeMultiSessionJoinFailed': '세션 참여에 실패했습니다.',
    'homeGameStartFailed': '게임 시작에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'homeInitialLoading': '홈 화면을 불러오는 중입니다...',
    'gameFirstSceneLoading': 'LIV-AY가 첫 장면을 준비하고 있습니다...',
    'gameResumeLoading': 'LIV-AY가 기억을 되찾고 있습니다...',
    'homeNameChoiceTitle': '이름 선택',
    'homeNameChoiceNickname': '닉네임',
    'homeNameChoiceCharacter': '캐릭터 이름',
    'homeNameChoiceCustom': '직접 입력',
    'homeNameChoiceCustomHint': '이름 입력',
    'homeNameChoiceCustomGemNotice': '1젬 소모',
    'homeNameChoiceGemInsufficient': '젬이 부족합니다. 기본 이름으로 시작합니다.',
    'homeGameSessionsLoadFailed': '진행 중인 게임 목록을 불러오지 못했습니다.',
    'homeGameSlotFullTitle': '게임 슬롯이 가득 찼습니다',
    'homeGameSlotFullContent': '삭제할 게임을 선택해 주세요.',
    'homeGameSlotLabel': '슬롯',
    'homeGameDeleteTitle': '게임 삭제',
    'homeGameDeleteConfirm': '"{title}" 게임을 삭제하시겠습니까?\n진행 내용이 모두 사라집니다.',
    'homeGameDeleteFailed': '삭제에 실패했습니다.',
    'homeContentPlayAlone': '혼자 플레이',
    'homeContentPlayMulti': '함께 플레이 (멀티)',
    'homeContentPlayMultiSubtitle': '최대 10인 실시간 동반 플레이',
    'homeContentReport': '신고하기',
    'blockContentAction': '이 콘텐츠 차단',
    'blockAuthorAction': '이 작성자 차단',
    'blockUserAction': '이 사용자 차단',
    'blockConfirmTitle': '차단하기',
    'blockContentConfirmDesc': '차단한 콘텐츠는 목록에서 숨겨집니다. 계속할까요?',
    'blockUserConfirmDesc': '차단한 사용자의 콘텐츠는 목록에서 숨겨지고 채팅 메시지가 가려집니다. 계속할까요?',
    'blockSuccessMessage': '차단했습니다.',
    'blockFailed': '차단에 실패했습니다.',
    'homeFeaturedTitle': '🏆 오늘의 기대작',
    'homeTrendingTitle': '🔥 최신 인기작',
    'homeTrendingPlays': '회',
    'homeRecentSearchesTitle': '최근 검색어',
    'homeRecentSearchesClearAll': '전체 삭제',
    'homePopularKeywordsTab': '인기 검색어 순위',
    'homeAuthorRankingsTab': '작가 순위',
    'homePopularKeywordsNoData': '인기 검색어 정보가 없습니다.',
    'homeAuthorRankingsNoData': '작가 순위 정보가 없습니다.',
    'homeAuthorWorksLabel': '작품',
    'homeResumeSectionTitle': '▶ 이어하기',
    'homeEmptySlotLabel': '빈 슬롯',
    'homeTurnsProgress': '턴 진행',
    'homeSearchResultsError': '검색 중 오류가 발생했습니다.',
    'homeSearchResultsEmpty': '검색 결과가 없습니다.',
    'homeDailyRewardTitle': '오늘의 출석 보상',
    'homeDailyRewardButton': '20 코인 받기',
    'homeDailyRewardSuccess': '20 코인을 받았습니다!',
    'homeDailyRewardAlreadyClaimed': '이미 오늘 출석 보상을 수령하셨습니다.',
    'homeDailyRewardClaimed': '체크 완료',
    'homeMissionBanner': '오늘의 미션',
    'missionDailySection': '일일 미션',
    'missionAchievementSection': '달성 미션',
    'missionAttendance': '출석 체크',
    'missionPlayTurns': '{target}턴 플레이하기',
    'missionAdWatch': '광고 시청',
    'missionFirstContent': '첫 콘텐츠 게시하기',
    'missionViral90': '흥행 기대작(90점 이상) 달성하기',
    'missionPhoneVerify': '전화번호 인증',
    'missionTutorialSection': '튜토리얼',
    'missionFirstSinglePlay': '첫 싱글 플레이',
    'missionFirstMultiPlay': '첫 멀티 플레이',
    'missionFirstContentCreate': '첫 작품 작성',
    'missionFirstImageGen': '첫 이미지 생성',
    'missionFirstBgmGen': '첫 음악 생성',
    'missionClaim': '받기',
    'missionDone': '완료',
    'missionGo': '이동',
    'homeFirstContentBanner': '첫 콘텐츠를 게시하고 100 코인을 받아보세요!',
    'home90ScoreBanner': '흥행 기대작(90점 이상)을 달성하고 200 코인을 받아보세요!',
    'homeMyWorksSectionTitle': '✏️ 나의 작품',
    'homeFeaturedNoData': '현재 등록된 기대작이 없습니다.',
    'homeFeaturedEvalScore': '★ AI 기대치:',
    'homeTrendingNoData': '현재 핫한 인기작이 없습니다.',
    'homeRecentContentsTitle': '새로 등록된 작품',
    'homeRecentNoData': '최근 등록된 작품이 없습니다.',
    'homeRecentLoadFailed': '최근 작품을 불러오지 못했습니다.',
    'homeFeaturedLoadFailed': '데이터를 불러오지 못했습니다.',
    'homeTrendingLoadFailed': '인기작을 불러오지 못했습니다.',
    'homeDetailsBadge': '자세히',
    'homeUpdateAvailableTitle': '업데이트 안내',
    'homeUpdateAvailableBody': '새로운 버전이 출시되었습니다. 업데이트하시겠어요?',
    'homeUpdateRequiredBody': '현재 버전은 더 이상 지원되지 않습니다. 계속 이용하려면 업데이트가 필요합니다.',
    'homeUpdateLaterButton': '나중에',
    'homeUpdateNowButton': '업데이트',
    'authTagline': 'AI와 함께 만들어가는 비주얼 노벨',
    'authGoogleButton': 'Google로 계속하기',
    'authAppleButton': 'Apple로 계속하기',
    'authDividerText': '또는',
    'authEmailButton': '이메일로 로그인',
    'authPhoneButton': '전화번호로 로그인',
    'authAutoLoginLabel': '자동 로그인',
    'authAnonymousButton': '토스 심사 (익명 로그인)',
    'authTermsText': '가입 시 서비스 이용약관 및 개인정보 처리방침에 동의하게 됩니다.',
    'authDuplicateAccountTitle': '이미 가입된 계정',
    'authDuplicateAccountContent':
        '이 소셜 계정{emailStr}은 이미 다른 방식으로 가입되어 있습니다.\n\n기존 방식으로 로그인하면 소셜 계정이 자동으로 연결됩니다.',
    'authDuplicateLinkButton': '이메일로 로그인',
    'authSocialLinked': '소셜 계정이 연결되었습니다.',
    'authOnboardingTitle': '인증 설정',
    'authOnboardingSubtitle': '마이페이지에서 언제든지 완료할 수 있습니다.',
    'authOnboardingLater': '나중에 하기',
    'authOnboardingPhoneTitle': '전화번호 인증',
    'authOnboardingPhoneSubtitle': '상점 결제에 필요합니다',
    'authPhoneFormat': '+821012345678 (E.164 형식)',
    'authOtpLabel': '6자리 인증 코드',
    'authOtpSendButton': '인증 코드 받기',
    'authOtpConfirmButton': '인증하기',
    'authOnboardingAdultTitle': '성인 인증',
    'authOnboardingAdultSubtitle': '성인 콘텐츠 접근에 필요합니다',
    'authAdultVerifyTitle': '성인 인증',
    'authAdultVerifyContent': '만 19세 이상이며 성인 콘텐츠 이용에 동의합니까?',
    'authAdultVerifyNo': '아니오',
    'authAdultVerifyYes': '동의',
    'authAdultVerifyFailed': '성인 인증에 실패했습니다. 다시 시도해 주세요.',
    'authNicknameTitle': '환영합니다! 🎉',
    'authNicknameContent': '사용할 닉네임을 입력해 주세요.',
    'authNicknamePlaceholder': '닉네임 (최대 12자)',
    'authNicknameStartButton': '시작하기',
    'authBirthDateLabel': '생년월일',
    'authBirthDateHint': '생년월일을 선택해 주세요',
    'authBirthDateUnder14': '만 14세 이상만 가입할 수 있습니다.',
    'authBirthDateRequired': '생년월일을 입력해 주세요.',
    'authTermsCheckboxLabel': '이용약관 및 개인정보 처리방침에 동의합니다.',
    'authTermsRequiredError': '이용약관에 동의해야 가입할 수 있습니다.',
    'authAdultVerifyMethodTitle': '성인 인증 방법 선택',
    'authAdultVerifyPassButton': '휴대폰 본인인증 (PASS)',
    'authAdultVerifyCardButton': '신용카드 인증',
    'authAdultVerifyConfirmButton': '인증 완료 확인',
    'authAdultVerifyPendingSubtitle': '본인인증을 완료한 후 아래 버튼을 눌러주세요.',
    'authEmailLoginTitle': '이메일 로그인',
    'authEmailSignupTitle': '이메일 회원가입',
    'authEmailLabel': '이메일',
    'authPasswordLabel': '비밀번호',
    'authSigninButton': '로그인',
    'authSignupButton': '가입하기',
    'authSwitchToSignup': '계정이 없어요 → 회원가입',
    'authSwitchToSignin': '이미 계정이 있어요 → 로그인',
    'authEmailNotFound': '등록된 계정이 없습니다.',
    'authWrongPassword': '이메일 또는 비밀번호가 올바르지 않습니다.',
    'authEmailAlreadyInUse': '이미 사용 중인 이메일입니다.',
    'authInvalidEmail': '올바른 이메일 형식이 아닙니다.',
    'authWeakPassword': '비밀번호는 6자 이상이어야 합니다.',
    'authTooManyRequests': '잠시 후 다시 시도해 주세요.',
    'authGenericError': '오류가 발생했습니다.',
    'authEmailCodeSent': '{email}로 인증 코드를 발송했습니다.',
    'authEmailCodeInvalid': '인증 코드가 올바르지 않습니다.',
    'authEmailCodeResend': '코드 재발송',
    'emailSpamCheckNotice': '인증 메일이 오지 않는다면 스팸 메일함도 확인해 주세요.',
    'authPhoneLoginTitle': '전화번호 로그인',
    'authPhoneFormatNote': '국가코드 포함 입력 예: +821012345678',
    'authPhoneOtpSent': '{phone}으로 인증 코드를 발송했습니다.',
    'authPhoneRetry': '번호 다시 입력',
    'authRegistrationError': '회원가입 중 서버 오류가 발생했습니다.',
    'authDefaultUsername': '뉴비',
    'authLinkEmailTitle': '이메일로도 로그인하기',
    'authLinkEmailSubtitle': '{email}에 비밀번호를 설정하면 이메일로도 로그인할 수 있습니다.',
    'authLinkEmailSetButton': '비밀번호 설정',
    'authPasswordConfirmLabel': '비밀번호 확인',
    'authPasswordMismatch': '비밀번호가 일치하지 않습니다.',
    'profileAppbarTitle': '마이페이지',
    'profileMyPageTitle': '프로필',
    'profileMyPageSubtitle': '프로필, 성인 인증, 회원 탈퇴',
    'profileLinkedAccountsTitle': '연동 계정 관리',
    'profileLinkedAccountsSubtitle': 'Google · Apple · 이메일 · 전화번호',
    'profileCreatorStudioTitle': 'PRO 크리에이터 스튜디오',
    'profileCreatorStudioSubtitle': '수익 현황, 정산 신청',
    'profileCreatorStatusTitle': '크리에이터 현황:',
    'profileCreatorPromotionCondition': '승급 조건',
    'profileNormalGrade': '일반 유저',
    'profileCreatorGrade': '크리에이터',
    'profileProCreatorGrade': 'PRO 크리에이터',
    'profileCreatorQualified': '크리에이터 자격 달성! 자동 승급됩니다.',
    'profileUsageTitle': '사용량',
    'playChapter': '원작 {p}/{c}회',
    'playStartTitle': '어떻게 시작할까요?',
    'playAsCanon': '원작 인물로',
    'playAsOriginal': '나만의 인물로',
    'playNameHint': '주인공 이름',
    'playSearchHint': '인물 검색',
    'playStartChapter': '시작 시점',
    'playTogether': '함께하기 인원',
    'playStartButton': '시작하기',
    'playFreeActionHint': '직접 행동하기 (10코인)',
    'playSend': '보내기',
    'playInviteCode': '초대 코드',
    'playCodeCopied': '초대 코드를 복사했어요',
    'playJoinTitle': '함께할 주인공을 정해 주세요',
    'playJoinButton': '참가하기',
    'playConflict': '다른 사람이 먼저 행동했어요. 다시 해 주세요',
    'playNotReady': '아직 원작 도서관을 짓는 중이에요',
    'playFailed': '장면을 만들지 못했어요',
    'playRefresh': '새로고침',
    'canonCreateTitle': '원문으로 만들기',
    'canonTitleHint': '제목',
    'canonSynopsisHint': '소개 (선택)',
    'canonTextHint': '원문을 붙여 넣어 주세요',
    'canonAdult': '성인 콘텐츠',
    'canonCreateButton': '도서관 짓기',
    'canonBuilding': '원작 도서관을 짓는 중이에요. 원문 길이에 따라 몇 분에서 수십 분 걸려요',
    'canonReady': '{chapters}회 · 인물 {characters}명',
    'canonFailed': '도서관을 짓지 못했어요',
    'canonRebuild': '다시 짓기',
    'canonCards': '인물 카드',
    'canonFaction': '소속',
    'canonDescription': '소개',
    'canonSave': '저장',
    'canonSaved': '저장했어요',
    'canonMyWorks': '내 원작',
    'adminSelfModelTitle': '자체 모델 사용 (어드민)',
    'adminSelfModelNotConfigured': '서버에 자체 모델이 설정돼 있지 않아요',
    'adminSelfModelUnreachable': '자체 모델 PC가 꺼져 있어요. 그동안은 평소 모델로 돌아요',
    'adminSelfModelModelMissing': 'PC는 켜져 있지만 모델이 아직 받아지지 않았어요',
    'adminSelfModelReady': '{model} 준비됨. 켜면 내 게임 AI가 이 모델로 돌아요',
    'adminSelfModelExtras': '이미지 {image} · 음성 {voice}',
    'adminSelfModelStateReady': '준비됨',
    'adminSelfModelStateOff': '꺼짐',
    'adminSelfModelStateNotSet': '미설정',
    'profileUsageSubtitle': 'AI 기능 일일 한도 현황',
    'profileTransactionsTitle': '거래 내역',
    'profileTransactionsSubtitle': '코인, 젬, 구매 내역',
    'profileLanguageSettingsTitle': '언어 설정',
    'profileLanguageSettingsSubtitle': 'UI 언어, AI 생성 텍스트 언어',
    'profileSettingsSubtitle': '언어, 알림, 음량',
    'storeAppbarTitle': '상점',
    'storeGemShopTab': '젬상',
    'storeUiSetTab': 'UI 세트',
    'storeSfxSetTab': '효과음 세트',
    'storeBgmSetTab': 'BGM 세트',
    'storeCharBgmTab': '캐릭터 BGM',
    'storeVoiceConceptTab': '음성 컨셉',
    'storePhoneRequiredTitle': '전화번호 인증 필요',
    'storePhoneRequiredContent':
        '결제를 위해 전화번호 인증이 필요합니다.\n프로필 > 연동 계정 관리에서 인증해 주세요.',
    'storePurchaseConfirmTitle': '팸 상품 구매',
    'storePurchaseGemLabel': '젬 {amount}개',
    'storePurchaseCoinLabel': '코인 {amount}개',
    'storePurchaseConfirmContent': '{cashCost}으로 {label}를 구매하시겠습니까?',
    'storePurchaseButton': '구매',
    'storePurchaseSuccess': '구매 완료!',
    'storePurchaseFailed': '구매에 실패했습니다.',
    'storeAdSectionTitle': '🎥 광고 보고 무료 코인',
    'storeGemExchangeTitle': '🔄 젬 → 코인 교환 (1젬 = 50코인)',
    'storeGemPackagesTitle': '💎 젬 패키지 구매',
    'storeRefundPolicyNotice': '구매 후 7일 이내, 미사용 시 환불 가능 (자세히 보기)',
    'storeTestModeNotice': '테스트 결제 모드입니다. 실제 결제되지 않으며 테스트 카드로만 진행됩니다.',
    'storeProSubscriptionTitle': '👑 PRO 구독',
    'storeProCashStoreTitle': '💰 PRO 크리에이터 전용 팸 상점',
    'storeProCashStoreSubtitle': '콘텐츠 수익으로 받은 팸으로 젬/코인을 구매할 수 있습니다.',
    'storeAdWatchTitle': '광고 시청 시 10코인',
    'storeAdWatchRemaining': '오늘 {count}회 남음 (최대 3회/일)',
    'storeAdWatchButton': '광고 보기',
    'storeAdRewardGranted': '🎉 10코인이 지급되었습니다!',
    'storeExchangeGemsOwned': '보유 젬',
    'storeExchangeGemsHint': '교환할 젬 수량',
    'storeExchangeGemsSuffix': '젬',
    'storeExchangeButton': '교환',
    'storeExchangeInvalidAmount': '올바른 젬 수량을 입력해 주세요.',
    'storeExchangeSuccess': '교환 완료!',
    'storeExchangeFailed': '교환에 실패했습니다.',
    'storeNoProducts': '현재 구매 가능한 상품이 없습니다.',
    'storeNoShopItems': '상품이 없습니다.',
    'storeShopItemOwned': '보유 중',
    'storeProductBestLabel': 'BEST',
    'storeProSubscriptionButton': 'PRO 구독하기',
    'storeProSubscribed': 'PRO 구독 중',
    'storeProSubscribedDetail': '광고 제거 등 모든 혜택 이용 중',
    'storeProSubscriptionPrice': '₩11,000/월 · 광고 제거 외 다수 혜택',
    'storeShopItemPurchaseConfirm': '💎 {gemCost} 젬으로 구매하시겠습니까?',
    'creatorAppbarTitle': '창작 스튜디오',
    'creatorNewContentButton': '새로 작성하기',
    'creatorSlotLimitWarning':
        '작성 가능 콘텐츠 {used}/{max}개 사용 중. 기존 콘텐츠를 삭제하면 새로 작성할 수 있습니다.',
    'creatorMyWorksTitle': '나의 작품',
    'creatorNoWorksTitle': '아직 작성한 작품이 없습니다.',
    'creatorNoWorksSubtitle': '새로 작성하기로 첫 번째 작품을 만들어 보세요!',
    'creatorFirstContentBonus': '첫 콘텐츠 게시 시 100코인,\n90점 달성 시 추가 200코인을 지급합니다.',
    'creatorSlotFullTitle': '작성 제한',
    'creatorSlotFullContent':
        '가능한 작성 슬롯이 가득 찼습니다.\n새로운 콘텐츠를 작성하려면 기존 콘텐츠를 삭제해주세요.',
    'creatorDuplicateTitle': '복제 불가',
    'creatorDuplicateSlotFull':
        '슬롯이 가득 찼습니다. ({used}/{max})\n기존 콘텐츠를 삭제한 후 복제할 수 있습니다.',
    'creatorDuplicateSuccess': '"{title}" 복제가 완료되었습니다.',
    'creatorDuplicateFailed': '복제에 실패했습니다.',
    'creatorStatusDraft': '임시저장',
    'creatorStatusSaved': '저장됨',
    'creatorStatusRegistered': '작품등록',
    'creatorStatusPublished': '공개중',
    'creatorStatusCheckNeeded': '확인필요',
    'creatorStatusEvalScore': '평가',
    'creatorStatusExtracting': '추출 중',
    'creatorMenuUnpublish': '비공개 전환',
    'creatorMenuPublish': '공개하기',
    'creatorMenuCopyLink': '링크 복사',
    'creatorMenuDuplicate': '복제하기',
    'creatorMenuDelete': '삭제하기',
    'creatorDeleteConfirmTitle': '작품 삭제',
    'creatorDeleteConfirmContent': '"{title}"을 삭제하시겠습니까?',
    'creatorDeleteWarning':
        '⚠️ 이 콘텐츠에서 생성한 표지 이미지 및 캐릭터 이미지는 재사용이 불가하며, 보존 기한 이후 자동 삭제됩니다.',
    'creatorDeleteSuccess': '삭제되었습니다.',
    'creatorDeleteFailed': '삭제에 실패했습니다.',
    'creatorPublishConfirmTitle': '공개하기',
    'creatorPublishConfirmContent': '"{title}"을 공개하시겠습니까?',
    'creatorPublishButton': '공개',
    'creatorPublishSuccess': '공개되었습니다.',
    'creatorPublishFailed': '공개에 실패했습니다.',
    'creatorUnpublishConfirmTitle': '비공개하기',
    'creatorUnpublishConfirmContent': '"{title}"을 비공개로 전환하시겠습니까?',
    'creatorUnpublishButton': '비공개',
    'creatorUnpublishSuccess': '비공개로 전환되었습니다.',
    'creatorUnpublishFailed': '비공개 전환에 실패했습니다.',
    'creatorLinkCopied': '복사되었습니다.',
    'creatorWorksLoadFailed': '작품 목록을 불러오지 못했습니다.',
    'gameEndConfirmTitle': '게임 종료',
    'gameEndConfirmContent': '지금 종료하면 원작 일치율을 확인할 수 있습니다.\n정말 종료하시겠습니까?',
    'gameContinuePlaying': '계속 플레이',
    'gameEndButton': '종료',
    'gameGenericError': '오류가 발생했습니다.',
    'gameMatchRateTitle': '원작 일치율',
    'gameHintTitle': '💡 힌트',
    'gameHintInsufficientCoin': '코인이 부족합니다.',
    'gameHintFailed': '힌트를 가져올 수 없습니다.',
    'gameChoiceConservative': '🟢 유지',
    'gameChoiceProgressive': '🔴 변화',
    'gameChoiceMovement': '➡️ 이동',
    'gameChoiceCost': '🪙3',
    'gameHintCost': '🪙2',
    'gameTtsCost': '🪙5',
    'gameCustomInputHint': '직접 입력 (🪙10)',
    'gameStylePickerTitle': '화풍 선택',
    'gameStyleAnime': '애니',
    'gameStyleWebtoon': '웹툰',
    'gameStyleSemiRealistic': '세미리얼',
    'gameStyleRealistic': '리얼',
    'gameStyleComics': '코믹스',
    'gameStyleDiorama': '회화',
    'gameStyleGameCg': '게임CG',
    'gameStylePixelArt': '픽셀아트',
    'gameImageGenTitle': '장면 이미지 생성',
    'gameVideoGenTitle': '장면 비디오 생성',
    'gameMediaGenConfirmContent': '{cost} 젬이 소모됩니다.\n생성 후 24시간 이내 다운로드 및 조회 가능합니다.\n계속하시겠습니까?',
    'gameImageGenFailed': '이미지 생성에 실패했습니다.',
    'gameVideoGenFailed': '생성 실패',
    'gameVideoGenErrorContent': '영상 생성에 실패했습니다.\n젬이 자동으로 환불되었습니다.',
    'gameLoadingText': 'AI가 이야기를 이어가고 있습니다...',
    'gameInsufficientGem': '젬이 부족합니다. 상점으로 이동할까요?',
    'gameInsufficientCoin': '코인이 부족합니다. 상점으로 이동할까요?',
    'gameStorePopupTitle': '알림',
    'gameStorePopupCharge': '충전하기',
    'gameRateLimitError': '요청 한도 초과입니다. 잠시 후 다시 시도해 주세요.',
    'gameDailyLimitReached': '오늘의 플레이 횟수를 모두 사용했습니다. 내일 다시 이어가 주세요.',
    'gameFirstPolicyRejected': '다른 플레이어가 먼저 선택했습니다.',
    'gamePermissionDenied': '권한이 없습니다.',
    'gameNetworkError': '네트워크 오류가 발생했습니다.',
    'gameRatingDialogTitle': '이 이야기, 마음에 드시나요?',
    'gameRatingLater': '나중에',
    'gameVideoMaxTime': '최대 5분...',
    'gameMultiWaiting': '다른 플레이어의 제출을 기다리는 중...',
    'gameMultiWaitingCount': '{count}/{total}명 제출 완료',
    'gameClearTitle': '게임 클리어!',
    'gameClearContinue': '자유 플레이로 계속',
    'gameFreePlayBadge': '자유 플레이',
    'gameFreePlayCost': '5코인',
    'gameDebugTitle': '🛠 디버그 정보',
    'gameDebugButton': '디버그',
    'gameDebugTimePlaceSection': '시간/장소',
    'gameDebugUnset': '미설정',
    'gameDebugEventsSection': '사건 현황',
    'gameDebugCharSection': '캐릭터 상태',
    'gameDebugAudioSection': '오디오',
    'gameConflictHostText': '호스트의 선택이 결과를 결정합니다.',
    'gameConflictMajorityText': '전원 제출 후 가장 많은 선택이 확정됩니다.',
    'gameConflictFirstText': '가장 먼저 제출한 플레이어의 선택이 확정됩니다.',
    'gameTtsNotSupported': '재생할 음성이 없습니다.',
    'gameMultiExpelVoteTitle': '추방 투표 발의',
    'gameMultiExpelVoteContent': '{nickname} 님을 파티에서 추방하시겠습니까?',
    'gameMultiExpelVoteButton': '추방 투표',
    'gameMultiSceneProcessing': '세계의 변화를 감지합니다...',
    'gameMultiSceneLoading': '첫 화면을 불러오는 중...',
    'gameMultiSceneGenerating': '씬 생성 중...',
    'gameMultiModeSolo': '솔로 모드',
    'gameMultiModeIndividual': '개별 행동 모드',
    'gameMultiStatusSingle': '싱글 플레이',
    'gameMultiStatusMulti': '멀티 플레이 ({count}명)',
    'gameMultiPartySubmit': '파티 제출 {count}/{total}',
    'gameMultiProcessingStart': '처리 시작 중...',
    'gameMultiActionSubmitted': 'LIV-AY가 다음 장면을 준비하고 있어요...',
    'gameMultiWaitingFor': '대기 중: {members}',
    'gameMultiCustomInputHint': '직접 입력 (🪙10)',
    'gameMultiReturnToParty': '파티로 복귀',
    'gameMultiSwitchToSolo': '솔로 전환',
    'gameMultiInactiveError': '게임이 활성 상태가 아닙니다. 새로고침이 필요합니다.',
    'gameMultiPartyPaused': '응답이 없어 파티가 일시 중지되었습니다. 행동을 제출하면 다시 시작됩니다.',
    'gameMultiRoomEndedTitle': '게임 종료',
    'gameMultiRoomEndedMessage': '이 방의 게임이 종료되었습니다. 홈으로 이동합니다.',
    'gameMultiExitMenuTitle': '나가기',
    'gameMultiChatTitle': '채팅',
    'gameMultiContactsTitle': '주소록',
    'gameMultiContactsPlayers': '플레이어',
    'gameMultiContactsNpcs': '등장인물',
    'gameMultiContactsEmpty': '아직 등록된 인물이 없습니다.',
    'gameMultiExitTemporary': '잠시 나가기',
    'gameMultiExitTemporaryDesc': '게임은 계속 유지됩니다. 나중에 다시 입장할 수 있습니다.',
    'gameMultiExitEnd': '게임 종료',
    'gameMultiExitEndDesc': '게임을 종료하고 이어하기 슬롯에서 삭제됩니다.',
    'gameMultiExitEndConfirmTitle': '게임을 종료할까요?',
    'gameMultiExitEndConfirmMessage': '게임을 종료하면 이어하기 슬롯에서 삭제됩니다.',
    'gameMultiExitLeave': '게임 나가기',
    'gameMultiExitLeaveDesc': '파티에서 나갑니다. 게임은 계속 진행됩니다.',
    'gameMultiExitLeaveConfirmTitle': '게임에서 나갈까요?',
    'gameMultiExitLeaveConfirmMessage': '파티에서 나가면 다시 참여할 수 없습니다.',
    'mediaAppbarTitle': '미디어 보관함',
    'mediaTabAll': '전체', 'mediaTabImage': '이미지',
    'mediaTabVideo': '비디오', 'mediaTabCharacter': '캐릭터',
    'mediaTabCover': '표지',
    'mediaLoadFailed': '미디어를 불러오지 못했습니다.',
    'mediaExpiryExpired': '만료됨',
    'mediaExpiryHoursLeft': 'h 남음',
    'mediaExpiryMinutesLeft': 'm 남음',
    'mediaSavedToGallery': '갤러리에 저장되었습니다.',
    'mediaDownloadFailed': '다운로드에 실패했습니다.',
    'mediaStampPreparing': 'AI 표식을 넣는 중입니다. 잠시 기다려 주세요.',
    'mediaDeleteConfirmTitle': '미디어 삭제',
    'mediaDeleteConfirmImage': '이 이미지를 삭제하시겠습니까?',
    'mediaDeleteConfirmVideo': '이 영상를 삭제하시겠습니까?',
    'mediaDeleteSuccess': '삭제되었습니다.',
    'mediaDeleteFailed': '삭제에 실패했습니다.',
    'mediaApplyCover': '표지',
    'mediaApplyCharacter': '캐릭터 이미지',
    'mediaApplyConfirm': '이 이미지를 현재 {typeLabel}로 적용하시겠습니까?',
    'mediaApplyButton': '적용',
    'mediaApplySuccess': '{typeLabel}로 적용되었습니다.',
    'mediaApplyFailed': '적용에 실패했습니다.',
    'mediaDetailOpenVideo': '영상 열기',
    'mediaDetailCopyUrl': 'URL 복사',
    'mediaDetailDownload': '저장',
    'mediaUrlCopied': 'URL이 복사되었습니다.',
    'mediaEmptyStateTitle': '생성된 미디어가 없습니다.',
    'mediaEmptyStateSubtitle': '게임 플레이 중 이미지/영상을 생성해 보세요.',
    'ugcAppbarTitleNew': '새로운 이야기 생성',
    'ugcAppbarTitleEdit': '작품 편집',
    'ugcSaveTooltip': '저장하기',
    'ugcSaving': '저장 중...',
    'ugcSavePublishedTooltip': '수정본 저장',
    'ugcUnlockEditTooltip': '작품 수정',
    'ugcDeleteTooltip': '작품 삭제',
    'ugcTitleLabel': '콘텐츠 제목',
    'ugcTitleHint': '예: 달빛 아래 검사',
    'ugcSynopsisLabel': '시노프시스 (한 줄 요약)',
    'ugcSynopsisHint': '흥미를 유발할 짧은 설명을 입력해 주세요.',
    'ugcContextLabel': '원본 스토리 (Context)',
    'ugcContextHint': '전체 이야기와 배경 설정을 자세히 적어주세요. AI 평가의 핵심 데이터입니다. (최소 {min}자)',
    'ugcNsfwLabel': '성인(NSFW) 콘텐츠',
    'ugcNsfwDesc': '선정적이거나 폭력적인 내용이 포함된 작품인 경우 켜주세요.',
    'ugcEraLabel': '시대 배경 (era)',
    'ugcEraHint': '예: 조선시대 중기, 근미래 디스토피아, 현대 한국 (미입력 시 "현대")',
    'ugcCoverImageExistingButton': '다시 생성 (💎1~3)',
    'ugcCoverImageNewButton': '커버 이미지 생성 (💎1~3)',
    'ugcStructureExtractionSubtitle': '원본 스토리에서 인물 및 사건 추출',
    'ugcEpisodeGenerationSubtitle': '새로운 에피소드를 작성하고 인물 및 사건 추출',
    'ugcWhatIfSectionTitle': '만약에.. (What if) / 속편',
    'ugcWhatIfSectionHint': '설정을 바꾸거나 이야기를 이어 씁니다. 기존 콘텐츠를 복제한 뒤 진행하는 것을 권장합니다.',
    'ugcWhatIfButton': '만약에..',
    'ugcSequelButton': '속편 작성',
    'ugcWhatIfDuplicateRecommend': '등록된 콘텐츠는 원본 보존을 위해 복제본에서 진행됩니다.',
    'ugcWhatIfChangeHint': '바꾸고 싶은 설정을 입력하세요 (예: 배경을 현대 도시로, 주인공을 형사로)',
    'ugcWhatIfEventsAction': '사건 재구성 💎1',
    'ugcWhatIfStoryAction': '스토리 다시 쓰기 💎2',
    'ugcWhatIfEventsDone': '변경 설정에 따라 사건이 재구성되었습니다.',
    'ugcWhatIfStoryDone': '스토리가 새 설정에 맞게 재작성되었습니다.',
    'ugcWhatIfError': '처리에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'ugcSequelHint': '이어지거나 바뀌는 설정을 입력하세요 (예: 10년 후, 주인공은 은퇴한 상태)',
    'ugcSequelAction': '속편 작성 💎2',
    'ugcSequelDone': '속편 초안이 작성되었습니다. 장면 구조는 구조 추출로 보강할 수 있습니다.',
    'error_CONTENT_LOCKED_DUPLICATE_FIRST': '등록된 작품은 편집할 수 없습니다. 복제본에서 진행해 주세요.',
    'error_WHATIF_DRAFT_REQUIRED': '먼저 사건 재구성을 진행해 주세요.',
    'error_WHATIF_AI_PARSE_FAILED': 'AI 응답 처리에 실패했습니다. 다시 시도해 주세요.',
    'ugcFreeExtractButton': '무료 추출',
    'ugcExtractingButton': '분석 중...',
    'ugcPaidExtractButton': '정밀 추출 (💎2)',
    'ugcEpisodeGenerateButton': '에피소드 생성 (💎1)',
    'ugcEpisodeNextButton': '다음 에피소드 생성 (💎1)',
    'ugcEpisodeDirectionHint': '다음 에피소드 방향을 입력하세요 (선택)',
    'ugcEpisodeGenerating': '에피소드 생성 중...',
    'ugcEpisodeExtracting': '사건 추출 중...',
    'ugcEpisodeListTitle': '에피소드 목록',
    'ugcEpisodeLabel': '에피소드',
    'ugcEpisodeConfirmGenerate': '1젬을 사용하여 에피소드를 생성합니다.',
    'ugcEpisodeGemInsufficient': '젬이 부족합니다. (1젬 필요)',
    'ugcContextHasNoEvents': '상세 추출 후 진행 필요합니다.',
    'ugcContextAutoFreeExtract': '무료 추출 후 진행합니다.',
    'ugcSynopsisMinError': '시놉시스를 10자 이상 입력해주세요.',
    'ugcExtractionFastDesc': '빠른 분석, 젬 불필요',
    'ugcExtractionPrecisionDesc': '씬 단위 정밀 분석, 긴 소설에 권장',
    'ugcParticipantsHeader': '참가자 설정',
    'ugcMaxPlayersLabel': '최대 참가자 수',
    'ugcPlayersSuffix': '명',
    'ugcGameModeLabel': '게임방식',
    'ugcGameModeRealtime': '실시간',
    'ugcGameModeTurn': '턴제',
    'ugcTurnLimitLabel': '턴 제한시간',
    'ugcTimeoutChangeLabel': '제한시간 초과시 변화',
    'ugcTimeoutChangeNone': '없음',
    'ugcTimeoutChangeMinor': '경미',
    'ugcTimeoutChangeModerate': '일반',
    'ugcTimeoutChangeDrastic': '급격',
    'ugcGameRulesLabel': '진행규칙',
    'ugcGameRulesHint': '멀티플레이 진행 방식, 금지 행동, 특별 규칙 등을 입력하세요.',
    'ugcLateJoinLabel': '게임 개시 후 입장',
    'ugcPartyLimitLabel': '파티제한',
    'ugcPartySoloPlay': '개인플레이',
    'ugcPartyMembersSuffix': '명',
    'ugcPartyChangeLabel': '게임중 파티변경',
    'ugcIndividualActivityLabel': '개별 활동 허용',
    'ugcIndividualActivityDesc': '파티별로 독립된 사건을 진행합니다.',
    'ugcTempSoloLabel': '일시 솔로 전환 허용',
    'ugcTempSoloDesc': '파티원이 일시적으로 솔로로 독립 행동 가능.',
    'ugcCharacterSelectionLabel': '캐릭터 선택',
    'ugcCharacterSelectionPlayer': '플레이어',
    'ugcCharacterSelectionRandom': '랜덤',
    'ugcCharacterPublicLabel': '닉네임 공개',
    'ugcCharactersSection': '캐릭터',
    'ugcCountSuffix': '개',
    'ugcRelationshipsSection': '인물관계',
    'ugcEventsSection': '사건',
    'ugcAudioSection': '🎵 오디오 설정',
    'ugcEvalButton': '작품 평가하기',
    'ugcFloatingTop': '맨위',
    'ugcFloatingCharacters': '인물',
    'ugcFloatingRelations': '관계',
    'ugcFloatingEvents': '사건',
    'ugcFloatingRegister': '등록',
    'ugcValidationTitleEmpty': '콘텐츠 제목을 입력해 주세요.',
    'ugcValidationCharName': '캐릭터 {index}의 이름을 입력해 주세요.',
    'ugcValidationSynopsisShort':
        '시노프시스는 최소 {min}자 이상 입력해 주세요. (현재 {current}자)',
    'ugcValidationContextShort':
        '세계란 설정은 최소 {min}자 이상 입력해 주세요. (현재 {current}자)',
    'ugcTimeLimitUnlimited': '제한 없음',
    'ugcTimeLimitMinSuffix': '분',
    'ugcTimeLimitHourSuffix': '시간',
    'ugcTimeReevalNow': '지금 재평가 가능',
    'ugcTimeMinutesAfter': '{min}분 후 ({time})',
    'ugcTimeHoursAfter': '{h}시간 {m}분 후 ({time})',
    'ugcUnownedItemsTitle': '미구입 상품 포함',
    'ugcUnownedItemsDesc':
        '선택한 오디오 항목 중 구매하지 않은 상품이 있습니다.\n사용 불가 항목을 제외하고 진행하시겠습니까?',
    'ugcUnownedItemsExclude': '제외하고 진행',
    'ugcDraftFoundTitle': '작성 중인 작품',
    'ugcDraftFoundDesc': '작성 중인 작품이 있습니다. 수정하시겠습니까?',
    'ugcDraftFoundResume': '계속 작성',
    'ugcDraftFoundNew': '새로 작성',
    'ugcDeleteTitle': '작품 삭제',
    'ugcDeleteContent': '이 작품을 삭제하시겠습니까?\n삭제된 작품은 복구할 수 없습니다.',
    'ugcDeleteWarning':
        '⚠️ 이 콘텐츠에서 생성한 표지 이미지 및 캐릭터 이미지는 재사용이 불가하며, 보존 기한 이후 자동 삭제됩니다.',
    'ugcDeleteSuccess': '작품이 삭제되었습니다.',
    'ugcCoverPickerTitle': '이미지 선택',
    'ugcCoverPickerEmpty': '생성된 이미지가 없습니다.',
    'ugcCoverGenTitle': '이미지 생성',
    'ugcCoverGenCharacters': '등장 캐릭터',
    'ugcCoverGenMaxChars': '(최대 4명)',
    'ugcCoverGenStyleLabel': '스타일',
    'ugcCoverGenGenerate': '생성',
    'ugcCharImageGenStyleSelect': '스타일을 선택하세요',
    'ugcCharCloseupKeepStyleHint': '원본 캐릭터와 스타일을 그대로 유지합니다.',
    'ugcAdultGenNoRefundNotice':
        '⚠️ 성인 콘텐츠 허용 시 이미지 안전 가이드라인이 우회됩니다. AI 모델 자체 검열로 생성이 거부되어도 젬은 환불되지 않습니다.',
    'ugcCharImageGenLoading': '이미지 생성 중...',
    'ugcCharImageModTitle': '캐릭터 이미지 수정',
    'ugcCharImageModQuestion': '캐릭터 이미지를 수정하시겠습니까?',
    'ugcCharImageModButton': '수정하기',
    'ugcMediaLibError': '미디어 보관함을 불러오지 못했습니다.',
    'ugcExtractExistingDisabled': '등록된 작품은 수정 불가합니다.',
    'ugcExtractNoTitle': '콘텐츠 제목을 먼저 입력해 주세요.',
    'ugcExtractSynopsisShort': '시노프시스는 최소 {min}자 이상 입력해 주세요.',
    'ugcExtractContextShort': '원본 스토리는 최소 {min}자 이상 입력해 주세요.',
    'ugcExtractOverlapTitle': '구조 정보 덮어쓰기',
    'ugcExtractOverlapContent': '현재 입력된 캐릭터, 인물관계, 사건을 AI 추출 결과로 교체합니다.\n기존 에피소드가 삭제됩니다.\n추출 결과는 자동 저장됩니다.',
    'ugcContextEditWarning': '원본 스토리를 직접 수정하면 이미 추출된 구조나 생성된 에피소드의 위치 정보가 어긋날 수 있습니다.',
    'ugcExtractButton': '추출하기',
    'ugcExtractResultSaved': '추출 결과가 저장되었습니다.',
    'ugcExtractError': '구조 추출에 실패했습니다.',
    'ugcExtractErrorDialogTitle': '추출 오류',
    'ugcExtractCancelConfirmTitle': '추출 진행 중',
    'ugcExtractCancelConfirmMessage': '상세 추출 진행 중입니다. 백그라운드에서 계속 진행하거나 추출을 취소할 수 있습니다.',
    'ugcExtractCancelWaitButton': '계속 대기',
    'ugcExtractBackgroundButton': '백그라운드에서 진행',
    'ugcExtractStopButton': '추출 중단',
    'ugcExtractNoRefundNotice': '실행 중인 AI 호출은 취소되지 않으며, 추출을 중단해도 젬은 환불되지 않습니다.',
    'ugcExtractPaidTitle': '정밀 추출',
    'ugcExtractPaidConfirmExisting':
        '현재 입력된 캐릭터, 인물관계, 사건을 AI 추출 결과로 교체합니다.\n기존 에피소드가 삭제됩니다.\n추출 결과는 자동 저장됩니다.\n정밀 추출 시 젬 2개가 소모됩니다.',
    'ugcExtractPaidConfirmNew': '씬 단위 정밀 분석을 실행합니다.\n추출 결과는 자동 저장됩니다.\n젬 2개가 소모됩니다. 계속하시겠습니까?',
    'ugcExtractPaidButton': '추출하기 (💎2)',
    'ugcExtractProgressAnalyzingScenes': '장면을 분석하는 중…',
    'ugcExtractProgressAnalyzingFlow': '이야기 흐름을 파악하는 중…',
    'ugcExtractProgressAnalyzingRelations': '사건 관계를 정리하는 중…',
    'ugcExtractProgressTitle': 'Context 정밀 분석 중',
    'ugcExtractProgressCharUnit': '자',
    'ugcExtractProgressSceneUnit': '씬',
    'ugcExtractCompleteTitle': '분석 완료',
    'ugcExtractCompleteMessage': '사건 {events}개, 캐릭터 {chars}명이 저장되었습니다.',
    'ugcExtractWarningTitle': '추출 완료',
    'ugcExtractWarningDesc': 'AI 추출 결과를 입력 폼에 반영했습니다.',
    'ugcExtractPaidError': '정밀 추출에 실패했습니다.',
    'ugcGemInsufficient': '젬이 부족합니다. (1젬 필요)',
    'ugcExtractPaidGemInsufficient': '젬이 부족합니다. (2젬 필요)',
    'ugcEvalErrorScoreTooLow': '60점 미만입니다. 재평가 가능 시간을 확인하세요.',
    'ugcEvalErrorNetwork': '네트워크 오류가 발생했습니다.',
    'ugcAutoSaveError': '자동 저장에 실패했습니다.',
    'ugcSaveError': '콘텐츠 저장에 실패했습니다.',
    'ugcCharIdError': '캐릭터 ID를 가져오지 못했습니다.',
    'ugcContentLoadError': '콘텐츠를 불러오지 못했습니다.',
    'ugcImageGenError': '이미지 생성에 실패했습니다.',
    'ugcRegisterSuccess': '비공개로 등록되었습니다.',
    'ugcRegisterError': '등록에 실패했습니다.',
    'ugcAutoSaveSuccess': '자동 저장되었습니다.',
    'ugcLeaveConfirmTitle': '나가기',
    'ugcLeaveConfirmMessage': '저장되지 않은 수정사항이 있습니다.\n저장 후 작품 작성 화면을 떠나시겠습니까?',
    'ugcLeaveConfirmMessageWithRestore': '저장되지 않은 수정사항이 있습니다.\n편집 전 상태로 되돌리거나, 현재 상태를 저장하고 나갈 수 있습니다.',
    'ugcRestoreSnapshotButton': '되돌리기',
    'ugcLeaveWithoutSaveButton': '저장&나가기',
    'ugcEpisodeDeleteTooltip': '에피소드 삭제',
    'ugcEpisodeDeleteTitle': '삭제',
    'ugcEpisodeDeleteConfirm': '에피소드를 삭제하면 해당 내용이 컨텍스트에서도 제거됩니다.\n삭제하시겠습니까?',
    'ugcEpisodeDeleteSuccess': '에피소드가 삭제되었습니다.',
    'ugcEpisodeDeleteError': '에피소드 삭제에 실패했습니다.',
    'ugcEpisodeRegenerateTooltip': '에피소드 다시 생성',
    'ugcEpisodeRegenerateTitle': '다시 생성',
    'ugcEpisodeRegenerateConfirm': '1젬을 사용하여 에피소드를 다시 생성합니다.',
    'ugcEpisodeRegenerateHint': '수정하고 싶은 방향을 입력하세요 (선택)',
    'ugcEpisodeRegenerateSuccess': '에피소드를 다시 생성했습니다.',
    'ugcSavePublishedTitle': '수정본 저장',
    'ugcSavePublishedDesc': '공개중인 작품을 수정하면 저장됨 상태로 변경되고 공개가 취소됩니다. 저장하시겠습니까?',
    'ugcSavePublishedButton': '저장',
    'ugcSavePublishedSuccess': '저장되었습니다. 공개가 취소되었습니다.',
    'ugcUnlockEditTitle': '작품 수정',
    'ugcUnlockEditDesc': '수정하기를 선택하면 등록이 해제됩니다. 진행하시겠습니까?',
    'ugcUnlockEditButton': '수정하기',
    'ugcCharNameHint': '캐릭터 이름',
    'ugcGenderLabel': '성별',
    'ugcGenderUnknown': '미지정',
    'ugcGenderMale': '남성',
    'ugcGenderFemale': '여성',
    'ugcAgeGroupLabel': '연령대',
    'ugcAgeGroupUnknown': '불명',
    'ugcAgeGroupChild': '아동',
    'ugcAgeGroupTeen': '청소년',
    'ugcAgeGroupYoungAdult': '청년',
    'ugcAgeGroupAdult': '성인',
    'ugcAgeGroupMiddle': '중년',
    'ugcAgeGroupOld': '고령',
    'ugcVoiceSettingsTitle': '음성 설정 (TTS)',
    'ugcVoiceToneLabel': '톤',
    'ugcVoiceToneEnergetic': '활발',
    'ugcVoiceToneCold': '냉정',
    'ugcVoiceToneAffectionate': '다정',
    'ugcVoiceToneSickly': '병약',
    'ugcVoiceToneCalm': '차분',
    'ugcVoiceToneRough': '거침',
    'ugcVoiceToneNoble': '고상',
    'ugcVoiceToneMysterious': '신비',
    'ugcVoicePitchLabel': '피치',
    'ugcVoiceSpeedLabel': '속도',
    'ugcVoicePreviewButton': '음성 미리듣기',
    'ugcVoicePreviewTitle': '음성 미리듣기',
    'ugcVoicePreviewError': '음성 미리듣기에 실패했습니다.',
    'ugcVoicePitchUnsupported': '이 기기에서는 음높이(피치) 조절 미리듣기가 지원되지 않아 기본 음높이로 재생됩니다.',
    'ugcEmotionBgmTitle': '감정별 BGM',
    'ugcEmotionJoy': '기쁨',
    'ugcEmotionAnger': '분노',
    'ugcEmotionSadness': '슬픔',
    'ugcEmotionPleasure': '즐거움',
    'ugcRequiredAppearanceLabel': '등장 필수',
    'ugcPlayableLabel': '플레이 가능',
    'ugcCharImageGenButtonNew': '캐릭터 이미지 생성 (💎1)',
    'ugcCharImageGenButtonRegen': '이미지 다시 생성 (💎1)',
    'ugcBgmGenButtonNew': '메인 테마 작곡 (💎2)',
    'ugcBgmGenButtonRegen': '다시 생성 (💎2)',
    'ugcCharBgmGenButtonNew': '캐릭터 테마 작곡 (💎2)',
    'ugcCharBgmGenButtonRegen': '다시 생성 (💎2)',
    'ugcCharCloseupGenTitle': '클로즈업 이미지 생성',
    'ugcCharCloseupGenButtonNew': '클로즈업 이미지 생성 (💎1)',
    'ugcCharCloseupGenButtonRegen': '클로즈업 다시 생성 (💎1)',
    'ugcCharDeleteTooltip': '캐릭터 삭제',
    'ugcCharMergeAction': '다른 캐릭터로 병합',
    'ugcCharDeleteAction': '삭제',
    'ugcCharMergeSelectTitle': '병합할 캐릭터 선택',
    'ugcCharMergeConfirmTitle': '캐릭터 병합',
    'ugcCharMergeConfirmBody':
        '{a}을(를) {b}에 병합합니다.\n\n'
        '- {a}의 호칭, 비어있는 정보, 관계가 {b}으로 이전됩니다.\n'
        '- 이벤트에서 {a} 참조가 {b}으로 변경됩니다.\n'
        '- {a} 캐릭터는 삭제됩니다.\n\n'
        '이 작업은 되돌릴 수 없습니다.',
    'ugcCharMergeConfirmButton': '병합',
    'ugcCharMergeSuccess': '병합 완료',
    'ugcCharMergeError400': '캐릭터 정보를 찾을 수 없습니다.',
    'ugcCharMergeError403': '내 작품만 수정할 수 있습니다.',
    'ugcCharMergeErrorNetwork': '오류가 발생했습니다. 다시 시도해주세요.',
    'ugcCharMergeCandidatesTitle': '캐릭터 병합 후보',
    'ugcCharMergeCandidatesDesc':
        '짧은 이름이 아래 실명의 일부로 판단되었습니다. 체크된 항목만 실명으로 병합됩니다.',
    'ugcCharMergeCandidatesSkip': '건너뛰기',
    'ugcCharMergeCandidatesApply': '병합 적용',
    'ugcCharProtagonistMarker': '(주인공)',
    'ugcBehavioralInfo': '행동정보',
    'ugcAddFieldButton': '항목 추가',
    'ugcRelationshipAffection': '호의',
    'ugcRelationshipHostility': '적대',
    'ugcRelationshipTrust': '신뢰',
    'ugcRelationshipFear': '두려움',
    'ugcEventNameLabel': '사건명',
    'ugcEventNameHint': '예: 첫 문담',
    'ugcEventStageRange': '발생 구간',
    'stage_0': '미발생',
    'stage_1': '도입',
    'stage_2': '전개',
    'stage_3': '위기',
    'stage_4': '절정',
    'stage_5': '결론',
    'stage_6': '종료',
    'ugcEventPriority': '중요도',
    'ugcEventTriggersTitle': '발생조건',
    'ugcEventTriggersEventStages': '사건 진행단계 조건',
    'ugcEventTriggersEventResults': '사건 진행결과 조건',
    'ugcEventTriggersCharStates': '캐릭터 상태 조건',
    'ugcEventTriggersCharRelations': '캐릭터 관계 조건',
    'ugcEventTriggersCharLocations': '캐릭터 위치 조건',
    'ugcEventTriggersTime': '시간 조건',
    'ugcEventTriggersRequiredChars': '등장 필요 캐릭터',
    'ugcEventTriggersForbiddenChars': '등장 불가 캐릭터',
    'ugcEventTriggersNoCondition': '조건 없음',
    'ugcTriggerCharDropdown': '캐릭터',
    'ugcTriggerEventDropdown': '사건 선택',
    'ugcTriggerTimeHint': '예: 밤, 아침, 여름',
    'ugcTriggerLocationHint': '위치 키워드',
    'ugcTriggerResultHint': '결과 내용 (200자)',
    'ugcTriggerMinLabel': '최소',
    'ugcTriggerMaxLabel': '최대',
    'ugcMainThemeBgm': '메인 테마 BGM',
    'ugcBgmNone': '없음',
    'ugcBgmShopNote': '상점에서 BGM 세트를 구매하면 선택할 수 있습니다.',
    'ugcUnownedItemMsg': '"{name}"은(는) 구매가 필요한 상품입니다.',
    'ugcUnownedItemPriceLabel': '가격: 💎',
    'ugcUnownedItemPurchase': '구매하기',
    'ugcUnownedItemPurchaseSuccess': '구매 완료!',
    'ugcUnownedItemPurchaseError': '구매에 실패했습니다.',
    'ugcMediaPickerTitle': '캐릭터 이미지 선택',
    'ugcIncludeAllMedia': '전체',
    'ugcContextOverLimitConfirm': '글자수가 한도를 초과하여({count}/{limit}) 내용이 삭제됩니다. 진행하시겠습니까?',
    'ugcMediaPickerEmpty': '저장된 캐릭터 이미지가 없습니다.',
    'ugcCharNameEmpty': '이름 없음',
    'ugcEvalScoreTotal': '/ 100',
    'ugcEvalResultMasterpiece': '🏆 기대작 선정 조건 달성!',
    'ugcEvalResultPass': '✅ 등록 가능',
    'ugcEvalResultFail': '❌ 등록 불가 (60점 미만)',
    'ugcEvalScoreOriginality': '독창성',
    'ugcEvalScoreImmersion': '몰입도',
    'ugcEvalScoreCharacter': '캐릭터 매력',
    'ugcEvalScoreInteractivity': '상호작용성',
    'ugcEvalScoreSuffix': '점',
    'ugcEvalRegisterButton': '작품 등록하기',
    'ugcEvalReasonLabel': '평가 코멘트',
    'cf_intro': '소개',
    'cf_race': '종족',
    'cf_personality': '성격', 'cf_speechStyle': '말투',
    'cf_appearance': '외형', 'cf_face': '얼굴',
    'cf_bodyType': '체형', 'cf_skinTone': '피부톤',
    'cf_atmosphere': '분위기', 'cf_job': '직업',
    'cf_secret': '비밀(서사)', 'cf_hidden': '비밀(AI)',
    'cf_forbidden': '절대금지', 'cf_talent': '재능',
    'cf_background': '배경', 'cf_goals': '목표',
    'cf_plans': '계획', 'cf_tasks': '할일',
    'cf_values': '가치관', 'cf_restrictions': '제약',
    'cf_desires': '욕망', 'cf_abilities': '능력',
    'cf_trauma': '트라우마',
    'cfh_intro': '캐릭터를 소개하는 100자 이내 요약',
    'cfh_race': '예: 인간, 엘프, 드래곤',
    'cfh_personality': '예: 냉소하고 분석적, 따뜻하고 열정적',
    'cfh_speechStyle': '예: 존댓말, 반말, 전문용어 자주 사용',
    'cfh_appearance': '예: 빨간 머리카락, 큰 키, 검은 눈동자',
    'cfh_face': '예: 날카로운 눈매, 부드러운 인상',
    'cfh_bodyType': '예: 날씬하고 키가 큰 편',
    'cfh_skinTone': '예: 밝은 살구색, 다크 브라운',
    'cfh_atmosphere': '예: 차갑고 귀족적인 인상',
    'cfh_job': '예: 형사, 의사, 학생',
    'cfh_secret': '스토리 속 숨겨진 비밀',
    'cfh_hidden': 'AI만 인지하는 숨겨진 사실',
    'cfh_forbidden': 'AI가 절대 시키지 않을 행동/발언',
    'cfh_talent': '특기, 재능, 특수한 능력',
    'cfh_background': '캐릭터의 과거와 출신',
    'cfh_goals': '현재 추구하는 목적',
    'cfh_plans': '추진 중인 계획',
    'cfh_tasks': '지금 할 일',
    'cfh_values': '중요하게 여기는 가치',
    'cfh_restrictions': '행동을 제한하는 요소',
    'cfh_desires': '깊은 욕구 또는 집착',
    'cfh_abilities': '스킬, 능력, 특수 기술',
    'cfh_trauma': '마음의 상처 또는 트라우마',
    'ef_description': '설명', 'ef_summary': '요약',
    'efh_description': '사건 내용',
    'efh_summary': '간결한 사건 요약 (100자 이내)',
    // Navigation Bar
    'navHome': '홈', 'navCreator': '창작', 'navStore': '상점', 'navProfile': '마이페이지',
    'navDeletionPending': '탈퇴 요청 처리 중',
    'navDeletionPendingDesc': '탈퇴 요청이 접수되었습니다.\n처리 완료까지 최대 7일이 소요됩니다.',
    'navLogout': '로그아웃',
    'navCancelDeletion': '탈퇴 취소',
    'navCancelDeletionError': '탈퇴 취소에 실패했습니다.',
    // Usage Screen
    'usageAppbarTitle': '사용량',
    'usageLoadError': '사용량을 불러올 수 없습니다.',
    'usageLabelGameTurns': '게임 진행',
    'usageLabelImageGen': '이미지 생성',
    'usageLabelEval': '흥행 평가',
    'usageLabelExtract': '구조 추출',
    'usageDailyLabel': '{date} 일일 사용량',
    'usageDailyReset': '* 매일 자정(UTC) 초기화됩니다.',
    'usageGradeUser': '유저',
    'usageGradeCreator': '크리에이터',
    'usageGradeProUser': '프로 유저',
    'usageGradeProCreator': '프로 크리에이터',
    // Transactions Screen
    'transAppbarTitle': '거래 내역',
    'transEmpty': '거래 내역이 없습니다.',
    'transDailyBonus': '출석 보너스',
    'transPlayMission': '플레이 미션 보상',
    'transTutorialMission': '튜토리얼 보상',
    'transAdWatch': '광고 시청',
    'transGameTurn': '게임 턴 소비',
    'transGemToCoin': '젬 → 코인 교환',
    'transPurchase': '젬 구매',
    'transCreatorRevenue': '크리에이터 수익',
    'transCashout': '현금화 신청',
    // My Page Screen
    'myPageAppbarTitle': '프로필',
    'myPageNicknameEmpty': '(닉네임 없음)',
    'myPageCoinsGems': '{coins}코인 · {gems}젬',
    'myPageNicknameTooltip': '닉네임 변경',
    'myPageAdultVerifTitle': '성인 인증',
    'myPageAdultVerifComplete': '인증 완료',
    'myPageAdultVerifIncomplete': '미완료 (성인 콘텐츠 접근 제한)',
    'myPageVerifyButton': '인증하기',
    'myPageNsfwTitle': 'NSFW 필터 해제',
    'myPageNsfwDesc': '성인 콘텐츠를 피드에 표시합니다',
    'myPageLogoutTitle': '로그아웃',
    'myPageWithdrawTitle': '탈퇴',
    'myPageWithdrawDesc': '탈퇴 요청 후 24시간 보류 기간이 있습니다.',
    'myPageWithdrawCancelTitle': '탈퇴 취소\n탈퇴 요청일: {date}',
    'myPageWithdrawCancelDesc': '24시간 이내 취소 가능',
    'myPageLogoutConfirm': '로그아웃 하시겠습니까?',
    'myPageNicknameDialogTitle': '닉네임 변경',
    'myPageNicknameHint': '새 닉네임 (2~20자)',
    'myPageChangeButton': '변경',
    'myPageNicknameChanged': '닉네임이 변경되었습니다.',
    'myPageNicknameChangeFailed': '닉네임 변경에 실패했습니다.',
    'myPageNsfwChangeFailed': 'NSFW 설정 변경에 실패했습니다.',
    'myPageAdultDialogTitle': '성인 인증',
    'myPageAdultDialogContent': '만 19세 이상이며 성인 콘텐츠 이용에 동의합니까?',
    'myPageAgreeButton': '동의',
    'myPageDisagreeButton': '아니오',
    // Linked Accounts Screen
    'linkedUnlinkTitle': '{label} 연결 해제',
    'linkedUnlinkContent': '{label} 연결을 해제하시겠습니까?',
    'linkedUnlinkButton': '해제',
    'linkedUnlinkSuccess': '{label} 연결이 해제되었습니다.',
    'linkedGoogleSuccess': 'Google 계정이 연결되었습니다.',
    'linkedGoogleError': 'Google 연결 실패: {err}',
    'linkedAppleSuccess': 'Apple 계정이 연결되었습니다.',
    'linkedAppleError': 'Apple 연결 실패: {err}',
    'linkedEmailSuccess': '이메일이 연결되었습니다.',
    'linkedPhoneSuccess': '전화번호가 연결되었습니다.',
    'linkedPhoneVerifCodeSent': '{phone}으로 인증 코드를 발송했습니다.',
    'linkedPhoneVerified': '전화번호 인증이 완료되었습니다.',
    'linkedInvalidCode': '인증 코드가 올바르지 않습니다.',
    'linkedEmailTitle': '이메일/비밀번호 연결',
    'linkedEmailField': '이메일',
    'linkedPasswordField': '비밀번호',
    'linkedLinkButton': '연결',
    'linkedPhoneTitle': '전화번호 연결',
    'linkedPhoneField': '전화번호',
    'linkedPhoneFormat': '예: +821012345678',
    'linkedCodeField': '인증 코드',
    'linkedVerifyButton': '인증',
    'linkedSendCodeButton': '코드 발송',
    'linkedReenterPhone': '전화번호 다시 입력',
    'linkedAlreadyLinked': '이미 연결된 계정입니다.',
    'linkedCredentialTaken': '이미 다른 계정에 사용 중인 인증 정보입니다.',
    'linkedAppbarTitle': '연동 계정 관리',
    'linkedInfoText': '연동된 계정으로 로그인할 수 있습니다.\n마지막 남은 연동 계정은 해제할 수 없습니다.',
    'linkedStatusLinked': '연동됨',
    'linkedStatusNotLinked': '연동되지 않음',
    'linkedLastProviderTooltip': '마지막 연동 계정은 해제할 수 없습니다',
    'linkedEmailProviderLabel': '이메일/비밀번호',
    'linkedPhoneProviderLabel': '전화번호',
    // Creator Dashboard
    'dashAppbarTitle': '크리에이터 스튜디오',
    'dashInitialLoading': '크리에이터 정보를 불러오는 중입니다...',
    'dashLoadError': '데이터를 불러올 수 없습니다.',
    'dashRevenueInfoTitle': '📝 수익 정산 안내',
    'dashRevenueRate': '내 콘텐츠에서 발생한 코인 소비량의 {rate}%가 팸으로 적립됩니다.',
    'dashRevenueRule1': '수익 적립 시점 기준 14일 후부터 정산 신청이 가능합니다.',
    'dashRevenueRule2': '정산 신청된 금액은 익월 10일에 일괄 지급됩니다.',

    'dashCurrentRankLabel': '현재 크리에이터 랝킹',
    'dashTopRank': 'Top {rank} 위',
    'dashAppliedRate': '적용 수익률: {rate}%',
    'dashNextRankSteps': '다음 등급까지 {steps}계단',
    'dashCashableLabel': '보유 팸',
    'dashCashableAmount': '{amount} 캐시',
    'dashPendingLabel': '정산 대기 내역',
    'dashPendingAmount': '+{amount} 캐시',

    'dashCashoutNeedsPro': '현금화 신청 (PRO 크리에이터 등급 필요)',
    'dashCashoutMinAmount': '최소 10,000캐시 이상 필요 (현재 {amount})',
    'dashCashoutButton': '수익 현금화 신청',
    'dashProBenefit': 'PRO 구독 시 현금화 신청 및 광고 제거 혜택',
    'dashCashoutDialogTitle': '수익 현금화 신청',
    'dashCashoutAmount': '현금화 신청 금액: {amount} 캐시',
    'dashCashoutAccountInfo': '입금 계좌: {account}',
    'dashCashoutImmediate': '신청 즉시 등록 계좌로 입금됩니다.',
    'dashBankCodeLabel': '은행 코드',
    'dashBankCodeHint': '예: 004 (국민), 020 (우리)',
    'dashAccountLabel': '계좌번호',
    'dashAccountHint': '숫자만 입력 (예: 12345678901234)',
    'dashAccountHolderLabel': '예금주',
    'dashAccountHolderHint': '예금주명을 입력해 주세요',
    'dashResidentLabel': '주민등록번호 뒷자리 (7자리)',
    'dashResidentHint': '원천징수 신고용',
    'dashPayoutAccountTitle': '지급 계좌 (통장)',
    'dashPayoutAccountNone': '등록된 계좌가 없습니다. 현금화하려면 통장을 등록해 주세요.',
    'dashPayoutAccountLoading': '계좌 정보를 불러오는 중입니다...',
    'dashPayoutAccountLoadError': '계좌 정보를 불러오지 못했습니다. 당겨서 새로고침해 주세요.',
    'dashPayoutAccountRegister': '통장 등록',
    'dashPayoutAccountChange': '변경',
    'dashPayoutAccountSaved': '지급 계좌가 등록되었습니다.',
    'dashPayoutAccountSaveFailed': '계좌 등록에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'dashPayoutAccountRequired': '먼저 통장을 등록해 주세요.',
    'dashSubmitButton': '신청하기',
    'dashValidationError': '입력값을 모두 올바르게 입력해 주세요.',
    'dashCashoutSuccess': '✅ 정산이 완료되어 등록 계좌로 즉시 입금됩니다.',
    'dashCashoutScheduled': '✅ 정산이 예약되었습니다. {date}에 등록 계좌로 입금됩니다.',
    'dashCashoutFailed': '신청에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'error_PAYOUT_ACCOUNT_NOT_REGISTERED': '지급 계좌가 등록되어 있지 않습니다. 통장을 먼저 등록해 주세요.',
    'error_PAYOUT_NOT_CONFIGURED': '지급 서비스가 아직 준비되지 않았습니다. 잠시 후 다시 시도해 주세요.',
    'error_TOSS_PAYOUT_FAILED': '입금 요청에 실패했습니다. 캐시는 환불되었으니 잠시 후 다시 시도해 주세요.',
    'error_TOSS_SELLER_REGISTRATION_FAILED': '지급 계좌 인증에 실패했습니다. 계좌 정보를 확인해 주세요.',
    // Multi Session Lobby
    'sessionMinPlayers': '최소 2명이 필요합니다.',
    'sessionStartFailed': '게임 시작에 실패했습니다.',
    'sessionIdCopied': '세션 ID가 복사되었습니다.',
    'sessionContentLabel': '콘텐츠',
    'sessionIdLabel': '세션 ID',
    'sessionCopyButton': '복사',
    'sessionConflictLabel': '충돌 해결',
    'sessionPlayersCount': '{current} / {max}명',
    'sessionParticipantsLabel': '참여자',
    'sessionStarting': '시작 중...',
    'sessionWaitingForHost': '호스트가 게임을 시작하면 자동으로 시작됩니다.',
    'sessionHostBadge': '호스트',
    'sessionMeBadge': '나',
    'sessionWaitingSlot': '대기 중...',
    // Report Screen
    'reportAppbarTitle': '신고',
    'reportTargetTypeContent': '콘텐츠',
    'reportTargetTypeComment': '댓글',
    'reportTargetTypeUser': '유저',
    'reportReasonSpam': '스팸',
    'reportReasonHate': '혐오 발언',
    'reportReasonAdult': '성인 콘텐츠',
    'reportReasonCopyright': '저작권 침해',
    'reportReasonOther': '기타',
    'reportDetailHint': '상세 내용을 입력해 주세요 (선택)',
    'reportSubmitButton': '신고 제출',
    'reportSuccess': '신고가 접수되었습니다.',
    'reportFailed': '신고에 실패했습니다.',
    'reportTypeLabel': '신고 유형',
    'reportReasonLabel': '신고 사유',
    'reportDetailLabel': '상세 내용',
    // Pro Subscription Screen
    'proAppbarTitle': 'PRO 구독',
    'proCurrentPlan': '현재 등급',
    'proUserPlan': '일반 유저',
    'proCreatorPlan': '크리에이터',
    'proProUserPlan': 'PRO 유저',
    'proProCreatorPlan': 'PRO 크리에이터',
    'proSubscribeButton': '구독하기',
    'proManageButton': '구독 관리',
    'proLoadError': '구독 정보를 불러올 수 없습니다.',
    'proFeaturesTitle': '혜택',
    'proBenefit1': '수익 현금화 (10,000코인 이상 시 신청 가능)',
    'proBenefit2': '광고 없는 경험 (구독 기간 동안)',
    'proBenefit3': '프리미엄 크리에이터 분석 대시보드',
    'proBenefit4': '프로필 PRO 뱃지',
    'proBenefit5': '게임 턴 10% 할인 (추후 적용 예정)',
    'proProPlanLabel': 'PRO 구독 중',
    'proFreePlanLabel': '현재 무료 플랜',
    'proEnjoyingLabel': '모든 PRO 혜택을 이용하고 있습니다',
    'proUpgradePrompt': '구독 후 프리미엄 혜택을 누리세요',
    'proMonthlyLabel': '월정액 구독',
    'proMonthlyPrice': '₩11,000 / 월',
    'proSubscribingLabel': '구독 중',
    'proStartButton': 'PRO 구독 시작하기',
    'proRestoreButton': '구매 복원',
    'proLegalText':
        '• 구독은 App Store / Google Play에서 관리됩니다.\n• 다음 결제일 24시간 전까지 취소하지 않으면 자동 갱신됩니다.\n• 환불은 각 스토어 정책을 따릅니다.',
    'reportReasonPrivacy': '개인정보 노출',
    'reportSelectReason': '신고 사유를 선택해 주세요.',
    'reportMinLength': '신고 내용을 10자 이상 입력해 주세요.',
    'reportDetailTitle': '상세 내용을 입력해 주세요. (10자 이상)',
    'reportDetailPlaceholder': '신고 내용을 자세히 설명해 주세요.',
    'reportFalseWarning': '허위 신고는 서비스 이용에 제한이 생길 수 있습니다.',
    'reportSubmitLabel': '신고 접수',
    'reportSuccessWithNote': '신고가 접수되었습니다. 검토 후 조치됩니다.',
    // Profile condition labels
    'conditionAttendanceDays': '출석 일수',
    'conditionEvalScore80': '흥행 기대치 80점+',
    'conditionUniqueUsers10': '고유 플레이어 10명+',
    'conditionPlayCount100': '플레이수 100회+',
    'conditionUniqueUsers30': '고유 플레이어 30명+',
    'conditionRating1535': '평가 15건 + 별점 3.5+',
    // Multi Lobby Screen
    'multiLobbyAppbarTitle': '멀티플레이 로비',
    'multiLobbyInviteCopied': '초대 코드가 복사되었습니다.',
    'multiLobbyJoinError': '세션 참여에 실패했습니다.',
    'multiLobbyContentLoadError': '콘텐츠 정보를 불러오지 못했습니다.',
    'multiLobbyAdultBlocked': '성인인증이 필요한 콘텐츠입니다. 성인인증 후 이용해 주세요.',
    'multiLobbyCreateError': '세션 생성에 실패했습니다.',
    'multiLobbyRoomCreateError': '방 생성에 실패했습니다.',
    'multiLobbyInviteTooltip': '초대 코드 복사',
    'multiLobbyInviteShareTooltip': '초대 링크 공유',
    'multiLobbyInviteShareText': '라이브에이에서 함께 플레이해요!',
    'multiLobbyNewRoom': '새 방 만들기',
    'multiLobbyJoinCodeHint': '초대 코드를 입력하세요',
    'multiLobbyEnterButton': '입장',
    'multiLobbyInviteCode': '초대 코드',
    'multiLobbyParticipants': '{current}/{max}명',
    'multiLobbyNewParty': '새 파티 만들기',
    'multiLobbyGameRules': '게임 규칙',
    'multiLobbyIndividualNotice': '이 게임은 파티별로 독립된 사건이 진행됩니다. 같은 사건도 파티마다 다른 결과로 전개될 수 있습니다.',
    'multiLobbyTempSoloNotice': '파티원은 게임 중 일시적으로 솔로로 전환해 독립 행동할 수 있습니다.',
    'multiLobbyStartGame': '게임 시작',
    'multiLobbyStartingGame': '게임 시작 중...',
    'multiLobbyNoParty': '아직 파티가 없습니다',
    'multiLobbyPartyN': '파티 {id}',
    'multiLobbyJoinParty': '파티 참여',
    'multiLobbyMyParty': '내 파티',
    'multiLobbyRoomSettings': '방 설정',
    'multiLobbyGameMode': '게임 모드',
    'multiLobbySyncMode': '턴제 (전원 제출)',
    'multiLobbyAsyncMode': '실시간 (즉시 진행)',
    'multiLobbyMaxPlayers': '최대 인원',
    'multiLobbyMaxPlayersFixed': '콘텐츠 설정',
    'multiLobbyPartySize': '파티 크기',
    'multiLobbyTurnTimeLimit': '턴 제한 시간',
    'multiLobbyNoTimeLimit': '제한 없음',
    'multiLobbyTimeoutChange': '타임아웃 변화',
    'multiLobbyTimeoutNone': '없음',
    'multiLobbyTimeoutMinor': '약함',
    'multiLobbyTimeoutModerate': '보통',
    'multiLobbyTimeoutDrastic': '강함',
    'multiLobbyCharacterSelection': '캐릭터 선택',
    'multiLobbyCharSelPlayer': '직접 선택',
    'multiLobbyCharSelRandom': '자동 배정',
    'multiLobbyRandomCharacter': '랜덤 캐릭터',
    'multiLobbyRandomCharLabel': '랜덤',
    'multiLobbyCharPublic': '닉네임 공개',
    'multiLobbyAllowLateJoin': '게임 중 입장 허용',
    'multiLobbyAllowPartyChange': '게임 중 파티 이동 허용',
    'multiLobbySelectCharacter': '캐릭터 선택',
    'multiLobbyCharacterSelectionPending': '모든 파티원이 캐릭터를 선택해야 게임을 시작할 수 있습니다.',
    'multiLobbyCharacterIdHint': '캐릭터 ID 입력',
    'multiLobbyJoinVotePending': '합류 신청 투표 진행 중',
    'multiLobbyLeaveParty': '나가기',
    'multiLobbyLeaveConfirmTitle': '파티 나가기',
    'multiLobbyLeaveConfirmContent': '파티에서 나가시겠습니까?',
    'multiLobbyLeaveConfirmSoloContent': '혼자 있는 파티를 나가면 파티가 삭제됩니다. 나가시겠습니까?',
    'multiLobbyPartyNameHint': '파티 이름 입력',
    'multiLobbyKickConfirmTitle': '멤버 강퇴',
    'multiLobbyKickConfirmContent': '{nickname} 님을 파티에서 강퇴하시겠습니까?',
    'multiLobbyKickConfirmButton': '강퇴',
    'langSettingsTitle': '언어 설정',
    'langSettingsUiLanguage': 'UI 언어',
    'langSettingsGameLanguage': 'AI 생성 텍스트 언어',
    'langSettingsGameLanguageSub': 'AI가 생성하는 스토리, 대사 언어',
    'langKo': '한국어', 'langEn': 'English', 'langJa': '日本語', 'langZh': '中文',
    'langSettingsSaved': '언어 설정이 저장되었습니다.',
    'settingsTitle': '설정',
    'settingsVolumeSection': '음량',
    'settingsSfxLabel': '효과음',
    'settingsLanguageSection': '언어',
    'settingsGameplayLabel': '게임플레이',
    'settingsSaveFailed': '저장에 실패했습니다.',
    'settingsNotificationSection': '알림',
    'settingsNotificationLabel': '푸시 알림',
    'settingsNotificationDesc': '멀티플레이 장면 업데이트 등의 알림을 받습니다.',
    'settingsNotificationConsentTitle': '알림 설정',
    'settingsNotificationConsentBody': '푸시 알림 수신에 동의하시겠습니까?\n멀티플레이 장면 업데이트 등의 알림을 받게 됩니다.',
    'settingsNotificationRevokeTitle': '알림 해제',
    'settingsNotificationRevokeBody': '푸시 알림 수신을 해제하시겠습니까?\n더 이상 알림을 받지 않게 됩니다.',
    'authNotificationConsentLabel': '(선택) 푸시 알림 수신에 동의합니다.',
    'notificationPanelTitle': '알림',
    'notificationPanelEmpty': '알림이 없습니다.',
    'settingsThemeSection': '테마',
    'settingsThemeLabel': '화면 모드',
    'settingsThemeLight': '라이트',
    'settingsThemeDark': '다크',
    'settingsThemeSystem': '시스템',
    // Structured API error codes
    'error_ACCESS_DENIED': '접근 권한이 없습니다.',
    'error_ACCOUNT_SUSPENDED': '계정이 영구 정지되었습니다.',
    'error_ACCOUNT_SUSPENDED_MULTIPLAYER': '계정이 영구 정지되어 멀티플레이를 이용할 수 없습니다.',
    'error_ADULT_VERIFICATION_REQUIRED': '성인 인증이 필요합니다.',
    'error_ADULT_VERIFICATION_UNAVAILABLE': '성인 인증 서비스를 준비 중입니다. 잠시 후 다시 시도해 주세요.',
    'error_ADULT_VERIFICATION_UNDERAGE': '만 19세 미만은 이용할 수 없습니다.',
    'error_VERIFICATION_ALREADY_USED': '이미 사용된 인증입니다. 다시 인증해 주세요.',
    'error_AGE_RESTRICTION': '만 14세 미만은 가입할 수 없습니다.',
    'error_ALREADY_JOINED_SESSION': '이미 참여 중인 세션입니다.',
    'error_AUTH_METHOD_MISMATCH': '인증 방식이 일치하지 않습니다.',
    'error_CANNOT_JOIN_SINGLE_SESSION': '싱글 세션에는 참여할 수 없습니다.',
    'error_CANNOT_REPORT_SELF': '자기 자신을 신고할 수 없습니다.',
    'error_CASHOUT_BELOW_MINIMUM': '최소 환금액: {min_cash}캐시',
    'error_CASHOUT_INSUFFICIENT_CASH': '환금 가능 캐시가 부족합니다. 잔여: {balance}캐시',
    'error_CASH_DEDUCTION_FAILED': '팸 차감 실패: {reason}',
    'error_CASH_RATE_NOT_AVAILABLE': '팸 시세 정보가 아직 없습니다. 내일 다시 확인해 주세요.',
    'error_CHARACTER_NOT_FOUND': '캐릭터를 찾을 수 없습니다.',
    'error_CONTENT_ID_MISSING': 'content_id가 없습니다.',
    'error_CONTENT_NOT_FOUND': '콘텐츠를 찾을 수 없습니다.',
    'error_CONTENT_SUITABILITY_CHECK_FAILED': '콘텐츠 적합성 검사 미통과: 비성인작으로 등록된 작품에 성인 전용 내용이 포함되어 있습니다.',
    'error_COPYRIGHT_HOLD_ACTIVE': '저작권 침해 우려로 공개가 보류되었습니다. 운영팀 검토 후 해제됩니다.',
    'error_CREATOR_GRADE_REQUIRED': '크리에이터 이상 등급만 공개 게시할 수 있습니다.',
    'error_DAILY_USAGE_LIMIT_EXCEEDED': '일일 사용량 한도({limit}회)를 초과했습니다. 내일 다시 시도해 주세요.',
    'error_EVAL_SCORE_INSUFFICIENT': '평가 점수 부족 (현재 {score}점, 최소 {min_score}점 필요)',
    'error_EXTRACTION_ALREADY_IN_PROGRESS': '이미 상세 추출이 진행 중입니다.',
    'error_FIRST_SCENE_NOT_READY': '첫 장면이 아직 준비되지 않았습니다.',
    'error_FULL_BODY_IMAGE_REQUIRED': '전신 이미지가 있어야 클로즈업 이미지를 생성할 수 있습니다.',
    'error_GAME_NOT_STARTED_HOST_MUST_READY': '게임이 아직 시작되지 않았습니다. 호스트가 게임을 시작해야 합니다.',
    'error_GEM_REFILL_NOT_YET_AVAILABLE': '아직 젬 충전 시간이 되지 않았습니다.',
    'error_HOST_ONLY_CAN_START': '호스트만 게임을 시작할 수 있습니다.',
    'error_CONTENT_MODERATION_BLOCKED': '부적절한 내용이 감지되어 차단되었습니다.',
    'error_MODERATION_UNAVAILABLE': '콘텐츠 검수 서비스를 일시적으로 이용할 수 없습니다. 잠시 후 다시 시도해 주세요.',
    'error_INSUFFICIENT_CASH': '팸이 부족합니다. 보유: {balance}팸, 필요: {required}팸',
    'error_INSUFFICIENT_COINS': '코인이 부족합니다.',
    'error_INSUFFICIENT_GEMS': '젬이 부족합니다. ({required}젬 필요)',
    'error_INVALID_EMAIL_FORMAT': '유효하지 않은 이메일 형식입니다.',
    'error_ITEM_ALREADY_OWNED': '이미 보유 중인 아이템입니다.',
    'error_ITEM_NOT_FOR_SALE': '현재 판매하지 않는 아이템입니다.',
    'error_ITEM_NOT_FOUND': '아이템을 찾을 수 없습니다.',
    'error_LANGUAGE_SETTING_REQUIRED': '변경할 언어 설정이 없습니다.',
    'error_MEDIA_CHARACTER_ID_MISSING': 'character_id가 없는 미디어입니다.',
    'error_MEDIA_NOT_FOUND': '미디어를 찾을 수 없습니다.',
    'error_MIN_PLAYERS_REQUIRED': '게임 시작에 최소 {min_players}명이 필요합니다.',
    'error_NAME_REQUIRED': '이름을 입력해주세요.',
    'error_NAME_SELECTION_SINGLE_ONLY': '싱글플레이 세션에서만 이름을 선택할 수 있습니다.',
    'error_NICKNAME_ALREADY_TAKEN': '이미 사용 중인 닉네임입니다.',
    'error_NICKNAME_CHANGE_COOLDOWN': '닉네임은 30일에 1회만 변경 가능합니다. ({days_left}일 후 변경 가능)',
    'error_NICKNAME_LENGTH_INVALID': '닉네임은 {min_length}~{max_length}자 이내여야 합니다.',
    'error_NICKNAME_SAME_AS_CURRENT': '현재 닉네임과 동일합니다.',
    'error_NOT_MULTI_SESSION': '멀티 세션이 아닙니다.',
    'error_PHONE_NUMBER_ALREADY_USED': '이미 사용 중인 전화번호입니다.',
    'error_PHONE_NUMBER_MISSING': '전화번호 정보가 없습니다.',
    'error_PLAYABLE_CHARACTERS_INSUFFICIENT': '플레이어블 캐릭터 수({playable_count})가 참가자 수({max_players})보다 적습니다.',
    'error_PROTAGONIST_NOT_DESIGNATED': '주인공이 지정되지 않았습니다.',
    'error_PRO_CREATOR_ONLY': 'PRO 크리에이터만 이용 가능합니다.',
    'error_PRO_SUBSCRIBER_ONLY_GEMS': '프로 구독자만 젬을 받을 수 있습니다.',
    'error_RATING_NOT_ENABLED': '별점 기능이 활성화되지 않은 콘텐츠입니다.',
    'error_REPORT_RESTRICTED_MULTIPLAYER': '신고 누적으로 멀티플레이 이용이 제한되었습니다. 해제: {until}',
    'error_REPORT_ROOM_PARTICIPANTS_ONLY': '해당 방의 참가자만 신고할 수 있습니다.',
    'error_REPORT_TARGET_NOT_IN_ROOM': '신고 대상이 방에 없습니다.',
    'error_SERVER_DAILY_BUDGET_EXCEEDED': '서버 일일 예산({budget_krw}원)이 초과되었습니다. 내일 다시 시도해 주세요.',
    'error_SESSION_ALREADY_STARTED': '이미 시작된 세션입니다.',
    'error_SESSION_FULL': '세션 정원({max_players}명)이 가득 찼습니다.',
    'error_SUBSCRIPTION_EXPIRED': '구독이 만료되었습니다.',
    'error_SUPPORT_CATEGORY_REQUIRED': '유형을 선택해 주세요.',
    'error_SUPPORT_CONTENT_TOO_SHORT': '문의 내용을 {min_length}자 이상 입력해 주세요.',
    'error_TOO_MANY_REQUESTS': '요청이 너무 많습니다. 잠시 후 다시 시도하세요.',
    'error_TTS_SYNTHESIS_FAILED': 'TTS 합성에 실패했습니다.',
    'error_UNKNOWN_TARGET': '알 수 없는 대상입니다: {target}',
    'error_UNSUPPORTED_AUTH_METHOD': '지원하지 않는 인증 방식입니다.',
    'error_UNSUPPORTED_MEDIA_TYPE': '적용할 수 없는 미디어 타입입니다: {media_type}',
    'error_USER_NOT_FOUND': '사용자를 찾을 수 없습니다.',
    'error_VERIFICATION_ATTEMPTS_EXCEEDED': '시도 횟수를 초과했습니다. 코드를 재발송해 주세요.',
    'error_VERIFICATION_CODE_EXPIRED': '인증 코드가 만료되었습니다. 재발송해 주세요.',
    'error_VERIFICATION_CODE_INVALID': '인증 코드가 올바르지 않습니다.',
    'error_VERIFICATION_NOT_COMPLETE': '인증이 완료되지 않았습니다.',
    'error_VERIFICATION_REQUEST_NOT_FOUND': '인증 요청을 찾을 수 없습니다.',
    'error_VERIFICATION_REQUEST_NOT_YOURS': '본인의 인증 요청이 아닙니다.',
    // Multiplayer party/room error codes
    'error_ALREADY_IN_A_PARTY': '이미 파티에 속해 있습니다.',
    'error_ALREADY_IN_THIS_PARTY': '이미 이 파티에 속해 있습니다.',
    'error_CANNOT_TOGGLE_SOLO_STATUS': '현재 상태에서는 솔로 전환이 불가능합니다.',
    'error_CHARACTER_ALREADY_SELECTED': '다른 파티원이 이미 선택한 캐릭터입니다.',
    'error_CHARACTER_SELECTION_AUTOMATIC': '이 방은 캐릭터가 자동으로 배정됩니다.',
    'error_CONTENT_DATA_NOT_FOUND': '콘텐츠 데이터를 찾을 수 없습니다.',
    'error_CONTENT_HIDDEN': '숨김 처리된 콘텐츠입니다.',
    'error_GAME_ALREADY_STARTED': '이미 게임이 시작되었습니다.',
    'error_GAME_NOT_ACTIVE': '게임이 활성화 상태가 아닙니다.',
    'error_HOST_ONLY_CAN_END_GAME': '호스트만 게임을 종료할 수 있습니다.',
    'error_HOST_ONLY_CAN_REMOVE_MEMBERS': '호스트만 멤버를 제외할 수 있습니다.',
    'error_HOST_ONLY_CAN_RENAME_ROOM': '호스트만 방 이름을 변경할 수 있습니다.',
    'error_INSUFFICIENT_COIN_BALANCE': '코인이 부족합니다.',
    'error_KICK_LOBBY_ONLY': '로비에서만 강퇴할 수 있습니다.',
    'error_NOT_ALL_PLAYERS_READY': '아직 준비되지 않은 플레이어가 있습니다.',
    'error_NOT_ELIGIBLE_TO_VOTE': '투표 대상이 아닙니다.',
    'error_NOT_IN_THIS_PARTY': '이 파티에 속해 있지 않습니다.',
    'error_NOT_IN_THIS_ROOM': '이 방에 속해 있지 않습니다.',
    'error_PARTY_CHANGE_NOT_ALLOWED_DURING_GAME': '게임 진행 중에는 파티 변경이 불가능합니다.',
    'error_PARTY_CHANGE_NOT_ALLOWED_IN_ROOM': '이 방에서는 파티 변경이 허용되지 않습니다.',
    'error_PARTY_FULL': '파티 정원이 가득 찼습니다.',
    'error_PARTY_LEADER_ONLY_CAN_PROPOSE_VOTE': '파티 리더만 추방 투표를 발의할 수 있습니다.',
    'error_PARTY_LEADER_ONLY_CAN_RENAME': '파티 리더만 파티 이름을 변경할 수 있습니다.',
    'error_PARTY_NOT_FOUND': '파티를 찾을 수 없습니다.',
    'error_ROOM_FULL': '방 정원이 가득 찼습니다.',
    'error_ROOM_NOT_ACCEPTING_PLAYERS': '현재 참가자를 받지 않는 방입니다.',
    'error_ROOM_NOT_FOUND': '방을 찾을 수 없습니다.',
    'error_SOLO_ACTION_NOT_ALLOWED': '이 콘텐츠에서는 솔로 전환이 허용되지 않습니다.',
    'error_TARGET_NOT_IN_PARTY': '대상이 파티에 없습니다.',
    'error_VOTE_ALREADY_IN_PROGRESS': '해당 대상에 대한 투표가 이미 진행 중입니다.',
    'error_VOTE_ALREADY_RESOLVED': '이미 종료된 투표입니다.',
    'error_VOTE_NOT_FOUND': '투표를 찾을 수 없습니다.',
    // Additional error codes (full backend sweep)
    'error_AD_WATCH_LIMIT_REACHED': '오늘의 광고 시청 횟수({limit}회)를 모두 사용했습니다.',
    'error_ALREADY_RATED_CONTENT': '이미 별점을 등록한 콘텐츠입니다.',
    'error_ALREADY_WITHDRAWN': '이미 탈퇴한 계정입니다.',
    'error_CANNOT_MERGE_CHARACTER_WITH_ITSELF': '같은 캐릭터끼리는 병합할 수 없습니다.',
    'error_CHARACTER_ID_REQUIRED': '캐릭터를 선택해 주세요.',
    'error_CHOICE_NOT_FOUND': '선택지를 찾을 수 없습니다.',
    'error_CONTENT_SLOT_LIMIT_REACHED': '콘텐츠 등록 가능 개수({limit}개)를 초과했습니다. 기존 작품을 삭제해 주세요.',
    'error_CONTEXT_TOO_LONG': '본문이 너무 깁니다. (최대 {max_length}자)',
    'error_DAILY_COIN_ALREADY_CLAIMED': '오늘 이미 출석 코인을 받았습니다.',
    'error_DUPLICATE_ORDER': '이미 처리된 주문입니다.',
    'error_EPISODE_NOT_FOUND': '에피소드를 찾을 수 없습니다.',
    'error_FIRST_CONTENT_REWARD_ALREADY_CLAIMED': '이미 첫 콘텐츠 보상을 받았습니다.',
    'error_GENERATION_FAILED': '생성에 실패했습니다. 잠시 후 다시 시도해 주세요.',
    'error_INSUFFICIENT_CASH_BALANCE': '팸이 부족합니다.',
    'error_INSUFFICIENT_GEM_BALANCE': '젬이 부족합니다.',
    'error_INVALID_CHANNEL': '유효하지 않은 채널입니다.',
    'error_INVALID_LANGUAGE_CODE': '지원하지 않는 언어 코드입니다: {language}',
    'error_INVALID_NAME_CHOICE': '유효하지 않은 이름 선택입니다: {name_choice}',
    'error_INVALID_RECEIPT': '유효하지 않은 영수증입니다.',
    'error_INVALID_STATUS': '유효하지 않은 상태입니다.',
    'error_NOT_ELIGIBLE_FIRST_ACCOUNT_REWARD': '기기/전화번호 첫 계정만 받을 수 있는 보상입니다.',
    'error_NOT_SINGLE_SESSION': '싱글플레이 세션이 아닙니다.',
    'error_NOT_YOUR_SESSION': '본인의 세션이 아닙니다.',
    'error_NO_WITHDRAW_REQUEST': '탈퇴 요청 내역이 없습니다.',
    'error_PHONE_VERIFY_REWARD_ALREADY_CLAIMED': '이미 전화번호 인증 보상을 받았습니다.',
    'error_PROVIDER_NOT_CONFIGURED': '현재 이용할 수 없는 기능입니다. 잠시 후 다시 시도해 주세요.',
    'error_SCENE_DATA_EMPTY': '장면 데이터가 비어 있습니다.',
    'error_SESSION_NOT_FOUND': '세션을 찾을 수 없습니다.',
    'error_SESSION_SLOTS_FULL': '세션 정원({limit}개)이 가득 찼습니다.',
    'error_TARGET_NOT_IN_ROOM': '대상이 방에 없습니다.',
    'error_TOO_MANY_CHARACTERS': '캐릭터 수가 너무 많습니다. (최대 {max_characters}명)',
    'error_TOO_MANY_EVENTS': '사건 수가 너무 많습니다. (최대 {max_events}개)',
    'error_UNKNOWN_PRODUCT': '알 수 없는 상품입니다: {product_id}',
    'error_UNKNOWN_STORE': '알 수 없는 스토어입니다: {store}',
    'error_VIRAL_REWARD_ALREADY_GRANTED': '이미 흥행 보상을 받은 콘텐츠입니다.',
    'error_WITHDRAWN_USER': '이미 탈퇴한 사용자입니다.',
    'error_WITHDRAW_ALREADY_REQUESTED': '이미 탈퇴가 요청되었습니다.',
    'error_WITHDRAW_HOLD_EXPIRED': '탈퇴 보류 기간이 만료되었습니다.',
    'error_WITHDRAW_HOLD_NOT_EXPIRED': '탈퇴 보류 기간이 아직 끝나지 않았습니다.',
    // ── Added: multilingual audit follow-up ──
    'noticeListTitle': '공지사항 목록',
    'noticeLoadError': '공지사항을 불러오는 중 오류가 발생했습니다.',
    'noticeEmpty': '공지사항이 없습니다.',
    'noticeImportantBadge': '중요',
    'noticeTitle': '공지사항',
    'noticeImportantNotice': '중요 공지',
    'noticeNoMorePosts': '게시물이 없습니다',
    'privacyPolicyTitle': '개인정보처리방침',
    'privacyFallbackText': 'Liv-ay 서비스는 이용자의 개인정보를 소중하게 관리합니다. 자세한 방침은 공식 웹사이트(https://cho-fam.web.app/liv-ay/privacy.html)에서 확인하실 수 있습니다.',
    'volumeSettingsTitle': '음량 설정',
    'volumeBgmSubtitle': '배경 음악 볼륨',
    'volumeSfxLabel': '효과음',
    'volumeSfxSubtitle': 'SFX 볼륨',
    'multiSubmittedCount': '{submitted}/{total}명 제출',
    'notifJustNow': '방금',
    'notifMinutesAgo': '{minutes}분',
    'notifHoursAgo': '{hours}시간',
    'notifDaysAgo': '{days}일',
    'ratingSubmitSuccess': '평가가 등록되었습니다. 감사합니다!',
    'ratingAlreadyRated': '이미 평가하신 콘텐츠입니다.',
    'ratingSubmitError': '평가 등록 중 오류가 발생했습니다.',
    'ratingUnknownError': '알 수 없는 오류가 발생했습니다.',
    'voteExpelTitle': '방출 투표',
    'voteJoinRequestTitle': '파티 합류 신청',
    'voteExpelMessage': '{uid}... 님을 파티에서 방출하시겠습니까?',
    'voteJoinMessage': '{uid}... 님의 파티 합류를 승인하시겠습니까?',
    'voteCompletedLabel': '투표 완료: {response}',
    'voteReject': '반대',
    'voteAgree': '찬성',
    'voteAbstain': '기권',
    'votePending': '미결',
    'mediaAvailability24h': '생성 후 24시간 이내 다운로드 및 조회 가능',
    'mediaPartyShare': '파티 공유',
    'mediaDownloadButton': '다운로드',
    'creatorStatusWithScore': '{status} • 평가 {score}점',
    'charCountMinimum': '{minimum}자 이상',
    'seeMore': '더보기',
    'error_NETWORK_UNAVAILABLE': '서버와 연결할 수 없습니다.',
    'error_CONNECTION_TIMEOUT': '연결 시간이 초과되었습니다.',
    'error_GENERIC_SERVER_ERROR': '서버 오류',
    'error_INSUFFICIENT_GEM': '젬이 부족합니다.',
    'error_DAILY_EXTRACT_LIMIT_EXCEEDED': '오늘 추출 횟수를 초과했습니다.',
    'error_EXTRACT_PERMISSION_DENIED': '권한이 없습니다.',
    'error_EXTRACT_FAILED': '추출에 실패했습니다.',
    'adErrorDisabled': '광고 없는 이용권이 적용 중입니다.',
    'adErrorWebUnsupported': 'web에서는 광고 시청이 지원되지 않습니다. 모바일 앱에서 이용해주세요.',
    'adErrorNotReady': '광고가 아직 준비되지 않았습니다. 잠시 후 다시 시도해주세요.',
    'adErrorPlayback': '광고 재생 중 오류가 발생했습니다.',
    'adErrorDailyLimitExceeded': '오늘 광고 시청 한도(3회)를 초과했습니다.',
    'purchaseStreamError': '결제 스트림 오류가 발생했습니다.',
    'purchaseStoreUnavailable': '스토어 결제를 사용할 수 없는 환경입니다.',
    'purchaseProductNotFound': '상품을 찾을 수 없습니다: {productId}',
    'purchaseStoreConnectFailed': '스토어에 연결할 수 없습니다.',
    'purchaseFailed': '결제에 실패했습니다. 다시 시도해 주세요.',
    'purchaseProSubscriptionActivated': '프로 구독이 활성화되었습니다!',
    'purchaseGemCharged': '💎 젬이 충전되었습니다! (잔액: {balance} 젬)',
    'purchaseVerificationFailed': '결제 검증에 실패했습니다. 영수증을 보관해 주세요.',
    'storeGemCount': '젬 {count}개',
    'storeCashCost': '{cost} 캐시',
    'linkedPhoneRewardGranted': '5젬이 지급되었습니다! 잔액: {balance}',
    'linkedPhoneVerifyErrorDuplicate': '인증할 수 없는 번호입니다. 다른 번호를 사용해 주세요.',
    'linkedPhoneVerifyErrorGeneric': '전화번호 인증을 다시 시도해 주세요.',
    'authVerificationFailed': '인증 실패: {message}',
    'authVerificationRequestFailed': '인증 요청에 실패했습니다.',
    'authInvalidVerificationCode': '인증 코드가 올바르지 않습니다.',
    'authCredentialAlreadyLinked': '이미 다른 계정에 연동된 번호입니다.',
    'authErrorWithMessage': '오류: {message}',
    'authVerifyButton': '인증하기',
    'authSendCodeButton': '인증 코드 받기',
    'authDefaultNickname': '뉴비',
    'authSignupServerError': '회원가입 중 서버 오류가 발생했습니다.',
    'authDefaultUserName': '유저',
    'authGoogleError': 'Google 오류: {message}',
    'authSignInFailed': '로그인 실패: {message}',
    'authAppleError': 'Apple 로그인 오류: {message}',
    'authAppleSignInFailed': 'Apple 로그인 실패: {message}',
    'authTermsAgreementTemplate': 'Liv-ay {terms} 및 {privacy}에 동의합니다. (필수)',
    'authTermsLabel': '이용약관',
    'profileCategoryPrefTitle': '선호 카테고리',
    'profileCategoryAll': '무관',
    'profileCategoryFemale': '여성향',
    'profileCategoryMale': '남성향',
    'profilePlayModeTitle': '플레이 방식',
    'profilePlayModeAll': '모두',
    'profilePlayModeSingle': '싱글',
    'profilePlayModeMulti': '멀티',
    'profileChangePasswordTitle': '비밀번호 변경',
    'profileChangePasswordFillAll': '모든 필드를 입력해 주세요.',
    'profileChangePasswordTooShort': '새 비밀번호는 6자 이상이어야 합니다.',
    'profileChangePasswordConfirmMismatch': '새 비밀번호와 비밀번호 확인이 일치하지 않습니다.',
    'profileChangePasswordSuccess': '비밀번호가 성공적으로 변경되었습니다.',
    'profileChangePasswordUserNotFound': '사용자 정보를 찾을 수 없습니다.',
    'profileChangePasswordWrongCurrent': '현재 비밀번호가 올바르지 않습니다.',
    'profileChangePasswordTooWeak': '새 비밀번호가 너무 취약합니다.',
    'profileChangePasswordFailed': '비밀번호 변경 실패: {message}',
    'profileChangePasswordRetry': '오류가 발생했습니다. 다시 시도해 주세요.',
    'profileChangePasswordCurrentLabel': '현재 비밀번호',
    'profileChangePasswordCurrentHint': '현재 비밀번호를 입력해 주세요.',
    'profileChangePasswordNewLabel': '새 비밀번호',
    'profileChangePasswordNewHint': '새 비밀번호를 입력해 주세요.',
    'profileChangePasswordConfirmLabel': '새 비밀번호 확인',
    'profileChangePasswordConfirmHint': '새 비밀번호를 다시 입력해 주세요.',
    'profileChangePasswordSubmit': '변경',
    'profileSavePreferenceFailed': '설정 저장에 실패했습니다.',
    'durationHoursLabel': '{hours}시간',
    'durationMinutesLabel': '{minutes}분',
    'multiLobbyRoomAppbarTitle': '멀티플레이 방',
    'multiLobbyRoomNameHintOptional': '방 제목 (선택)',
    'multiLobbyAvailableRooms': '입장 가능한 방',
    'multiLobbyNoWaitingRooms': '대기 중인 방이 없습니다.',
    'multiLobbyPlayersCount': '{players} / {max} 명',
    'multiLobbyJoinFailed': '입장 실패',
    'multiLobbyFull': '만원',
    'multiLobbySetRoomName': '방 제목 설정',
    'multiLobbyReadyComplete': '준비 완료',
    'multiLobbyReady': '준비',
    'multiLobbyRoomNameTitle': '방 제목',
    'multiLobbyRoomNameInputHint': '방 제목 입력',
    'searchAppbarTitle': '검색',
    'searchHint': '제목, 키워드로 검색...',
    'searchTrendingQueries': '인기 검색어',
    'searchTrendingAuthors': '인기 작가',
    'searchRecentSearches': '최근 검색',
    'searchClearAll': '전체 삭제',
    'searchNoData': '데이터 없음',
    'searchError': '검색 중 오류가 발생했습니다.',
    'searchNoResults': '검색 결과가 없습니다.',
    // ── Added: multilingual audit follow-up batch 2 ──
    'dashCashRateLoadError': '팸 시세를 불러올 수 없습니다.',
    'dashCashRateTitle': '팸 시세',
    'dashCashRateDate': '기준일: {date}',
    'dashCashRateGemUnit': '젬',
    'dashCashUnit': '팸',
    'unitFam': '팸',
    'unitChoFam': '초팸',
    'dashFamUsageHint': '팸은 상점에서 보석·코인으로 교환할 수 있습니다.',
    'dashCashRateRevenueRate': '수익률',
    'dashCashRateExpectedRoyalty': '예상 로열티',
    'dashCashRateFootnote': '* 젬 1개 소비 시 크리에이터에게 귀속되는 예상 금액입니다.\\n* 매일 자정 업데이트됩니다.',
    'gameplayDebugSheetError': '디버그 시트 오류: {message}',
    'gameplayVolumeZero': '볼륨이 0입니다',
    'multiGameplaySharedToParty': '파티에 공유되었습니다.',
    'multiGameplayShareFailed': '파티 공유에 실패했습니다.',
    'multiGameplayTurnCount': '턴 {count}',
    'multiGameplayRealtimeMode': '실시간 모드',
    'multiGameplayTurnBasedMode': '턴제 모드',
    'multiGameplaySceneGenerationFailed': '씬 생성에 실패했습니다.',
    'multiGameplayResubmitAction': '행동을 다시 제출해 주세요.',
    'multiGameplayExpelVote': '추방 투표',
    'multiGameplayJoinRequest': '합류 신청',
    'multiGameplayApproved': '승인됨',
    'multiGameplayRejected': '거부됨',
    'partyChatTabLabel': '파티 채팅',
    'partyChatLoadOlderMessages': '더 이전 메시지 불러오기',
    'partyChatNoOtherPlayers': '같은 룸의 다른 플레이어가 없습니다.',
    'partyChatPartyLabelWithNick': '({nick} 파티)',
    'partyChatPartyLabel': '(파티)',
    'partyChatMyMedia': '내 미디어',
    'partyChatNoGeneratedMedia': '생성한 미디어가 없습니다.',
    'partyChatNoSharedMedia': '공유된 미디어가 없습니다.',
    'partyChatMessageHint': '메시지 입력...',
    // ── Added: multilingual audit follow-up batch 3 ──
    'eventPriorityUrgent': '긴급',
    'eventPriorityMain': '메인',
    'eventPrioritySub': '서브',
    'eventPriorityDaily': '일상',
    'eventStageNone': '미발생',
    'eventStageIntro': '도입',
    'eventStageDevelop': '전개',
    'eventStageCrisis': '위기',
    'eventStageClimax': '절정',
    'eventStageConclusion': '결론',
    'eventStageEnd': '종료',
    'ugcStatStamina': '체력',
    'ugcStatReason': '이성',
    'ugcStatWill': '의지',
    'ugcStatInjury': '부상',
    'ugcStatStress': '스트레스',
    'ugcStatFatigue': '피로',
    'ugcTriggerRelationAffection': '호의',
    'ugcTriggerRelationHostility': '악의',
    'ugcTriggerRelationTrust': '신뢰',
    'ugcTriggerRelationFear': '두려움',
    'ugcCharUnnamed': '(이름 없음)',
    'ugcCharCloseupModTitle': '클로즈업 이미지 변경',
    'ugcCharCloseupModQuestion': '보관함에서 이 캐릭터의 클로즈업 이미지를 불러오시겠습니까?',
    'ugcCharCloseupModButton': '변경하기',
    'ugcDeleteTitleConfirm': '{name}의 호칭 \'{title}\'을 삭제하시겠습니까?',
    'ugcCharDefaultName': '캐릭터 {index}',
    'ugcCharProtagonistLabel': '주인공',
    'ugcEvalNsfwLabel': 'NSFW 여부',
    'ugcEvalNsfwNormal': '일반',
    'ugcEvalCopyrightLabel': '저작권 위반 검토',
    'ugcEvalCopyrightClear': '이상 없음',
    'ugcEvalCopyrightFlagged': '위반 의심',
    'ugcEvalNsfwBlockedWarning': 'NSFW 콘텐츠로 판별되었으나 NSFW 설정이 꺼져 있어 등록할 수 없습니다.\\n콘텐츠의 NSFW 설정을 확인해 주세요.',
    // ── Added: BGM composer follow-up ──
    'ugcFreeExtractLimit': '5000자 이하 무료 추출',
    'ugcBgmAiGenerated': 'AI 생성 BGM',
    'ugcBgmPlanGenerationFailed': '음악 기획안 생성에 실패했습니다: {message}',
    'ugcBgmInsufficientGem': '젬이 부족합니다. (필요 비용: 2젬)',
    'ugcBgmCompositionFailed': 'BGM 작곡에 실패했습니다: {message}',
    'ugcBgmMainThemeLabel': '메인 테마 BGM',
    'ugcBgmComposerTitle': 'AI BGM 작곡가',
    'ugcBgmPlanningInProgress': 'AI가 작품 컨텍스트를 분석하여\\nBGM 기획안을 작성하고 있습니다...',
    'ugcBgmComposingInProgress': 'AI가 음악을 작곡하고 있습니다...\\n(최대 3분 소요, 경과시간: {seconds}초)',
    'ugcBgmComposingDetail': '멜로디 구성, 비트 메이킹, 악기 믹싱을 실시간 진행 중입니다.',
    'ugcBgmGenerationComplete': 'AI BGM 생성 완료!',
    'ugcBgmPlanSongTitle': '곡 제목',
    'ugcBgmPlanGenre': '장르',
    'ugcBgmPlanStyle': '스타일',
    'ugcBgmPlanMood': '분위기',
    'ugcBgmPlanSongStructure': '곡 구조',
    'ugcBgmStopButton': '정지',
    'ugcBgmListenButton': '생성된 음악 듣기',
    'ugcBgmReplanButton': '다시 기획',
    'ugcBgmComposeButton': 'BGM 작곡하기 (젬 2개)',
    'ugcBgmPreviewTitle': 'BGM 미리듣기',
    'ugcBgmSaveRequiredError': '작품 저장에 실패했습니다. 먼저 저장해주세요.',
    'ugcBgmCharacterIdNotFound': '캐릭터 ID를 찾을 수 없습니다. 다시 시도해주세요.',
    // ── Added: game debug panel follow-up ──
    'gameDebugTempCharSuffix': '{hint} (임시)',
    'gameDebugOutcomeLine': '결과: {outcome}',
    'gameDebugTimeArrowLine': '시간→ {time}',
    'gameDebugPlaceArrowLine': '장소→ {place}',
    'gameDebugParenLine': '{label}({content})',
    'gameDebugEmotionLabel': '감정',
    'gameDebugEnergyLabel': '에너지',
    'gameDebugImpairmentLabel': '장애',
    'gameDebugLocationArrowLine': '위치→{location}',
    'gameDebugOutfitLine': '복장:{outfit}',
    'gameDebugHairLine': '헤어:{hair}',
    'gameDebugAppearanceLabel': '외형',
    'gameDebugSecretLine': '비밀:{secret}',
    'gameDebugNoChangeCompact': '변화없음',
    'gameDebugEventActivatedLine': '사건활성화: {events}',
    'gameDebugNoChanges': '변화 없음',
    'gameDebugNoStageChanges': '단계 변경 없음',
    'gameDebugStageTransition': '{event}: {prev}단계 → {curr}단계',
    'gameDebugReferencedSceneSection': '참조 씬',
    'gameDebugSceneIdLine': '씬 ID: {id}',
    'gameDebugScenePositionLine': '위치: {pct}%',
    'gameDebugPromptCharsSection': '프롬프트 캐릭터',
    'gameDebugNoActiveEvents': '활성화된 사건 없음',
    'gameDebugSimilarityLine': '유사도:{value}',
    'gameDebugNoStateChanges': '상태 변화 없음',
    'gameDebugLocationLabel': '위치',
    'gameDebugRelationshipsSection': '캐릭터 관계',
    'gameDebugNoRelationshipChanges': '관계 변화 없음',
    'gameDebugBgmNone': '🎵 BGM: 없음',
    'gameDebugBgmLine': '🎵 BGM: [{trackType}] {url} ({action})',
    'gameDebugSfxLine': '🔊 SFX: {sfx}',
    'gameDebugTtsNone': '🗣 TTS: 없음',
    'gameDebugTtsDefault': '🗣 TTS: {charId} (기본)',
    'gameDebugRawStateChangesSection': '상태 변화 (raw)',
    'gameDebugStageChangesSection': '스테이지 변화',
    'gameDebugTimeLine': '시간: {value}',
    'gameDebugPlaceLine': '장소: {value}',
    // ── Added: match-rate description (frontend) ──
    'gameMatchRateExcellent': '원작을 거의 완벽하게 재현했습니다! 놀라운 이야기 감각이에요.',
    'gameMatchRateGreat': '원작과 꽤 비슷하게 흘러갔네요! 이야기 감각이 뛰어나요.',
    'gameMatchRateHalf': '원작과 절반 정도 일치했어요. 당신만의 이야기가 만들어졌군요.',
    'gameMatchRateDifferent': '원작과 많이 달라졌어요. 완전히 새로운 이야기를 만들었네요!',
  };
  static const Map<String, String> _en = {
    'model3d_title': 'Character 3D',
    'model3d_description': 'Render the model on your phone and save references for image and video AI.',
    'model3d_jobId': 'Job ID',
    'model3d_load': 'Load status',
    'model3d_admin': 'Admin: generate a 3D model',
    'model3d_seed': 'Seed',
    'model3d_create': 'Request paid model generation',
    'model3d_paidNotice': 'Use platform content and character IDs, not Studio node IDs. External API charges apply. Identical inputs reuse the job; changing the seed creates a new paid generation.',
    'model3d_advance': 'Check generation and continue',
    'model3d_foreground': 'Keep the app visible. Backgrounding or locking stops rendering; retry the same job ID.',
    'model3d_render': 'Render and save 8 views locally',
    'model3d_review': 'Check all 8 views against the source character. Client uploads are format-validated, not automatically approved.',
    'model3d_apply': 'Apply as AI generation references',
    'model3d_applied': 'References applied',
    'model3d_stale': 'The source or owner changed. This job cannot be applied.',
    'model3d_progress': 'Processing',
    'model3d_status_pending': 'Pending',
    'model3d_status_submitting': 'Submitting',
    'model3d_status_generating': 'Generating the model externally',
    'model3d_status_rendering': 'Preparing model',
    'model3d_status_awaiting_client_render': 'Ready for device rendering',
    'model3d_status_ready': 'Ready for review',
    'model3d_status_failed': 'Generation failed',
    'model3d_status_render_failed': 'Rendering failed',
    'model3d_status_stale': 'Source changed',
    'model3d_status_submission_unknown': 'Submission uncertain: admin recovery required',
    'model3d_status_deleting': 'Deleting',
    'model3d_status_deleted': 'Deleted',
    'model3d_view_front': 'Front candidate',
    'model3d_view_left': 'Left candidate',
    'model3d_view_back': 'Back candidate',
    'model3d_view_right': 'Right candidate',
    'model3d_view_front_closeup': 'Front close-up',
    'model3d_view_left_closeup': 'Left close-up',
    'model3d_view_back_closeup': 'Back close-up',
    'model3d_view_right_closeup': 'Right close-up',
    'model3d_error_MODEL3D_TAB_HIDDEN': 'Rendering stopped because the tab was hidden. Show it and retry.',
    'model3d_error_MODEL3D_API_NOT_CONFIGURED': 'The media API URL is not configured.',
    'model3d_error_MODEL3D_DISABLED': '3D generation is not enabled on the server yet.',
    'model3d_error_ACCESS_DENIED': 'Access denied. Generation requires an admin; review and apply require the author or an admin.',
    'model3d_error_MODEL3D_RENDER_PROFILE_MISMATCH': 'Render profiles differ. Check the frontend and server versions.',
    'model3d_error_MODEL3D_CONTEXT_LOST': 'The GPU context was lost. Close other GPU workloads and retry.',
    'model3d_error_MODEL3D_IN_PROGRESS': 'This job is already processing. Reload its status shortly.',
    'model3d_unsupported': 'Mobile rendering is supported on Android and iOS.',
    'model3d_error_MODEL3D_WRONG_CHARACTER': 'This job belongs to different content or character.',
    'model3d_error_MODEL3D_INVALID_SEED': 'The seed must be an integer from 0 to 2147483647.',
    'model3d_error_MODEL3D_RENDER_FAILED': 'Rendering failed. Keep the app open and retry.',
    'model3d_error_MODEL3D_RENDER_CANCELLED': 'Rendering stopped. Retry the same job ID.',
    // Common
    'cancel': 'Cancel', 'confirm': 'OK', 'delete': 'Delete', 'close': 'Close',
    'homeWorkIntroPlayButton': 'Play',
    'reportUserTitle': 'Report user',
    'reportUserConfirm': "Report '{name}'? The reported conversation will be saved.",
    'supportCenterTitle': 'Support',
    'supportCenterSubtitle': 'Inquiry, report, terms',
    'supportInquiry': 'Contact us',
    'supportReport': 'Report',
    'supportTerms': 'View terms',
    'supportInquiryHint': 'Enter your inquiry.',
    'supportReportHint': 'Enter report details.',
    'supportSubmit': 'Submit',
    'supportSubmitted': 'Submitted. We will review and take action.',
    'supportCategoryLabel': 'Select a category',
    'supportCategoryRequired': 'Please select a category.',
    'inquiryCategoryPayment': 'Payment/Refund',
    'inquiryCategoryBug': 'Bug/Error',
    'inquiryCategoryAccount': 'Account',
    'inquiryCategoryContent': 'Content',
    'inquiryCategoryOther': 'Other',
    'termsTitle': 'Terms of Service & Privacy Policy',
    'save': 'Save', 'retry': 'Retry', 'none': 'None', 'later': 'Later',
    'complete': 'Done', 'allowed': 'Allowed', 'denied': 'Denied',
    'possible': 'Allowed', 'impossible': 'Not Allowed',
    'public': 'Public', 'private': 'Private',
    'moderationBlockedTitle': 'Blocked by review',
    'moderationBlockedDesc':
        'This content was blocked for the reasons below. Please edit it and try again.',
    'moderationCategoryProfanity': 'Profanity',
    'moderationCategoryPersonalInfo': 'Personal information',
    'moderationCategoryCopyright': 'Copyright',
    'moderationCategorySexual': 'Adult content',
    'moderationCategoryViolence': 'Violence',
    'moderationCategoryPolitics': 'Politics',
    'moderationCategoryHate': 'Hate speech',
    'moderationCategorySelfHarm': 'Self-harm/suicide',
    'moderationCategoryCrime': 'Promotion of crime',
    // AppBar
    'mediaLibraryTooltip': 'Media Library',
    // Home
    'homeAppbarTitle': 'Play Now',
    'homeJoinSessionTooltip': 'Join Multi Session',
    'homeSearchPlaceholder': 'Search content...',
    'homeMultiSessionStartFailed': 'Failed to create multi session.',
    'homeMultiSessionJoinTitle': 'Join Multi Session',
    'homeSessionIdHint': 'Enter Session ID',
    'homeJoinButton': 'Join',
    'homeMultiSessionJoinFailed': 'Failed to join session.',
    'homeGameStartFailed': 'Failed to start game. Please try again.',
    'homeInitialLoading': 'Loading your home...',
    'gameFirstSceneLoading': 'LIV-AY is preparing the first scene...',
    'gameResumeLoading': 'LIV-AY is recalling memories...',
    'homeNameChoiceTitle': 'Choose Your Name',
    'homeNameChoiceNickname': 'Nickname',
    'homeNameChoiceCharacter': "Character's Name",
    'homeNameChoiceCustom': 'Custom',
    'homeNameChoiceCustomHint': 'Enter a name',
    'homeNameChoiceCustomGemNotice': 'Costs 1 gem',
    'homeNameChoiceGemInsufficient': 'Not enough gems. Starting with the default name.',
    'homeGameSessionsLoadFailed': 'Failed to load game list.',
    'homeGameSlotFullTitle': 'Game Slots Full',
    'homeGameSlotFullContent': 'Please select a game to delete.',
    'homeGameSlotLabel': 'Slot',
    'homeGameDeleteTitle': 'Delete Game',
    'homeGameDeleteConfirm': 'Delete "{title}"?\nAll progress will be lost.',
    'homeGameDeleteFailed': 'Failed to delete.',
    'homeContentPlayAlone': 'Play Solo',
    'homeContentPlayMulti': 'Play Together (Multi)',
    'homeContentPlayMultiSubtitle': 'Up to 10 players in real-time',
    'homeContentReport': 'Report',
    'blockContentAction': 'Block this content',
    'blockAuthorAction': 'Block this author',
    'blockUserAction': 'Block this user',
    'blockConfirmTitle': 'Block',
    'blockContentConfirmDesc': 'Blocked content will be hidden from your lists. Continue?',
    'blockUserConfirmDesc': "A blocked user's content will be hidden from your lists and their chat messages will be hidden. Continue?",
    'blockSuccessMessage': 'Blocked.',
    'blockFailed': 'Failed to block.',
    'homeFeaturedTitle': '🏆 Today\'s Featured',
    'homeTrendingTitle': '🔥 Trending Now',
    'homeTrendingPlays': ' plays',
    'homeRecentSearchesTitle': 'Recent Searches',
    'homeRecentSearchesClearAll': 'Clear All',
    'homePopularKeywordsTab': 'Popular Keywords',
    'homeAuthorRankingsTab': 'Author Rankings',
    'homePopularKeywordsNoData': 'No popular keyword data.',
    'homeAuthorRankingsNoData': 'No author ranking data.',
    'homeAuthorWorksLabel': 'works',
    'homeResumeSectionTitle': '▶ Continue',
    'homeEmptySlotLabel': 'Empty Slot',
    'homeTurnsProgress': 'Turns',
    'homeSearchResultsError': 'An error occurred while searching.',
    'homeSearchResultsEmpty': 'No results found.',
    'homeDailyRewardTitle': 'Daily Login Reward',
    'homeDailyRewardButton': 'Claim 20 Coins',
    'homeDailyRewardSuccess': 'You received 20 coins!',
    'homeDailyRewardAlreadyClaimed': 'Already claimed today\'s reward.',
    'homeDailyRewardClaimed': 'Checked in',
    'homeMissionBanner': 'Today\'s Missions',
    'missionDailySection': 'Daily Missions',
    'missionAchievementSection': 'Achievements',
    'missionAttendance': 'Daily Check-in',
    'missionPlayTurns': 'Play {target} turns',
    'missionAdWatch': 'Watch Ads',
    'missionFirstContent': 'Publish your first content',
    'missionViral90': 'Achieve a viral hit (90+ score)',
    'missionPhoneVerify': 'Phone Verification',
    'missionTutorialSection': 'Tutorial',
    'missionFirstSinglePlay': 'Play your first solo game',
    'missionFirstMultiPlay': 'Play your first multiplayer game',
    'missionFirstContentCreate': 'Create your first work',
    'missionFirstImageGen': 'Generate your first image',
    'missionFirstBgmGen': 'Generate your first music',
    'missionClaim': 'Claim',
    'missionDone': 'Done',
    'missionGo': 'Go',
    'homeFirstContentBanner': 'Publish your first content and earn 100 coins!',
    'home90ScoreBanner': 'Achieve a viral content (90+ score) and earn 200 coins!',
    'homeMyWorksSectionTitle': '✏️ My Works',
    'homeFeaturedNoData': 'No featured content yet.',
    'homeFeaturedEvalScore': '★ AI Score:',
    'homeTrendingNoData': 'No trending content right now.',
    'homeRecentContentsTitle': 'Newly Added',
    'homeRecentNoData': 'No recent content yet.',
    'homeRecentLoadFailed': 'Failed to load recent content.',
    'homeFeaturedLoadFailed': 'Failed to load data.',
    'homeTrendingLoadFailed': 'Failed to load trending content.',
    'homeDetailsBadge': 'Details',
    'homeUpdateAvailableTitle': 'Update Available',
    'homeUpdateAvailableBody': 'A new version is available. Would you like to update?',
    'homeUpdateRequiredBody': 'This version is no longer supported. Please update to continue.',
    'homeUpdateLaterButton': 'Later',
    'homeUpdateNowButton': 'Update',
    // Auth
    'authTagline': 'Visual Novel Created with AI',
    'authGoogleButton': 'Continue with Google',
    'authAppleButton': 'Continue with Apple',
    'authDividerText': 'or',
    'authEmailButton': 'Sign in with Email',
    'authPhoneButton': 'Sign in with Phone',
    'authAutoLoginLabel': 'Auto login',
    'authAnonymousButton': '🛠 Local Test (Anonymous)',
    'authTermsText':
        'By signing up, you agree to the Terms of Service and Privacy Policy.',
    'authDuplicateAccountTitle': 'Account Already Exists',
    'authDuplicateAccountContent':
        'This social account{emailStr} is already registered differently.\n\nSign in with the original method to link your social account.',
    'authDuplicateLinkButton': 'Sign in with Email',
    'authSocialLinked': 'Social account linked.',
    'authOnboardingTitle': 'Account Setup',
    'authOnboardingSubtitle': 'You can complete this anytime in My Page.',
    'authOnboardingLater': 'Later',
    'authOnboardingPhoneTitle': 'Phone Verification',
    'authOnboardingPhoneSubtitle': 'Required for store payments',
    'authPhoneFormat': '+821012345678 (E.164 format)',
    'authOtpLabel': '6-digit verification code',
    'authOtpSendButton': 'Send Code',
    'authOtpConfirmButton': 'Verify',
    'authOnboardingAdultTitle': 'Age Verification',
    'authOnboardingAdultSubtitle': 'Required for adult content',
    'authAdultVerifyTitle': 'Age Verification',
    'authAdultVerifyContent':
        'Are you 19 or older and agree to access adult content?',
    'authAdultVerifyNo': 'No',
    'authAdultVerifyYes': 'Agree',
    'authAdultVerifyFailed': 'Age verification failed. Please try again.',
    'authNicknameTitle': 'Welcome! 🎉',
    'authNicknameContent': 'Please enter your nickname.',
    'authNicknamePlaceholder': 'Nickname (max 12 chars)',
    'authNicknameStartButton': 'Get Started',
    'authBirthDateLabel': 'Date of Birth',
    'authBirthDateHint': 'Select your date of birth',
    'authBirthDateUnder14': 'You must be at least 14 years old to sign up.',
    'authBirthDateRequired': 'Please enter your date of birth.',
    'authTermsCheckboxLabel':
        'I agree to the Terms of Service and Privacy Policy.',
    'authTermsRequiredError': 'You must agree to the terms to sign up.',
    'authAdultVerifyMethodTitle': 'Choose Age Verification Method',
    'authAdultVerifyPassButton': 'Phone Verification (PASS)',
    'authAdultVerifyCardButton': 'Credit Card Verification',
    'authAdultVerifyConfirmButton': 'Confirm Verification',
    'authAdultVerifyPendingSubtitle':
        'After completing verification, tap the button below.',
    'authEmailLoginTitle': 'Email Sign In',
    'authEmailSignupTitle': 'Email Sign Up',
    'authEmailLabel': 'Email',
    'authPasswordLabel': 'Password',
    'authSigninButton': 'Sign In',
    'authSignupButton': 'Sign Up',
    'authSwitchToSignup': 'No account? → Sign Up',
    'authSwitchToSignin': 'Already have an account? → Sign In',
    'authEmailNotFound': 'No account found.',
    'authWrongPassword': 'Incorrect email or password.',
    'authEmailAlreadyInUse': 'Email already in use.',
    'authInvalidEmail': 'Invalid email format.',
    'authWeakPassword': 'Password must be at least 6 characters.',
    'authTooManyRequests': 'Too many attempts. Please try again later.',
    'authGenericError': 'An error occurred.',
    'authEmailCodeSent': 'Verification code sent to {email}.',
    'authEmailCodeInvalid': 'Invalid verification code.',
    'authEmailCodeResend': 'Resend Code',
    'emailSpamCheckNotice': 'If you do not receive the verification email, please check your spam folder.',
    'authPhoneLoginTitle': 'Phone Sign In',
    'authPhoneFormatNote': 'Include country code, e.g. +821012345678',
    'authPhoneOtpSent': 'Code sent to {phone}.',
    'authPhoneRetry': 'Re-enter number',
    'authRegistrationError': 'Server error during registration.',
    'authDefaultUsername': 'Newbie',
    'authLinkEmailTitle': 'Also sign in with email',
    'authLinkEmailSubtitle': 'Set a password to also sign in with {email}.',
    'authLinkEmailSetButton': 'Set Password',
    'authPasswordConfirmLabel': 'Confirm Password',
    'authPasswordMismatch': 'Passwords do not match.',
    // Profile
    'profileAppbarTitle': 'My Page',
    'profileMyPageTitle': 'Profile',
    'profileMyPageSubtitle': 'Profile, age verification, account deletion',
    'profileLinkedAccountsTitle': 'Linked Accounts',
    'profileLinkedAccountsSubtitle': 'Google · Apple · Email · Phone',
    'profileCreatorStudioTitle': 'PRO Creator Studio',
    'profileCreatorStudioSubtitle': 'Revenue, settlement request',
    'profileCreatorStatusTitle': 'Creator Status:',
    'profileCreatorPromotionCondition': 'Promotion Conditions',
    'profileNormalGrade': 'Regular User',
    'profileCreatorGrade': 'Creator',
    'profileProCreatorGrade': 'PRO Creator',
    'profileCreatorQualified': 'Creator status achieved! Auto-promoted.',
    'profileUsageTitle': 'Usage',
    'playChapter': 'Chapter {p}/{c}',
    'playStartTitle': 'How do you want to start?',
    'playAsCanon': 'As a canon character',
    'playAsOriginal': 'As my own character',
    'playNameHint': 'Protagonist name',
    'playSearchHint': 'Search characters',
    'playStartChapter': 'Start chapter',
    'playTogether': 'Players',
    'playStartButton': 'Start',
    'playFreeActionHint': 'Your own action (10 coins)',
    'playSend': 'Send',
    'playInviteCode': 'Invite code',
    'playCodeCopied': 'Invite code copied',
    'playJoinTitle': 'Choose your protagonist',
    'playJoinButton': 'Join',
    'playConflict': 'Someone acted first. Please try again',
    'playNotReady': 'The story library is still being built',
    'playFailed': 'Could not create the scene',
    'playRefresh': 'Refresh',
    'canonCreateTitle': 'Create from source text',
    'canonTitleHint': 'Title',
    'canonSynopsisHint': 'Synopsis (optional)',
    'canonTextHint': 'Paste the source text',
    'canonAdult': 'Adult content',
    'canonCreateButton': 'Build library',
    'canonBuilding': 'Building the library. This takes minutes to tens of minutes depending on length',
    'canonReady': '{chapters} chapters · {characters} characters',
    'canonFailed': 'Building the library failed',
    'canonRebuild': 'Rebuild',
    'canonCards': 'Character cards',
    'canonFaction': 'Faction',
    'canonDescription': 'Description',
    'canonSave': 'Save',
    'canonSaved': 'Saved',
    'canonMyWorks': 'My works',
    'adminSelfModelTitle': 'Use self-hosted model (admin)',
    'adminSelfModelNotConfigured': 'No self-hosted model is configured on the server',
    'adminSelfModelUnreachable': 'The self-hosted model PC is off. The default model is used meanwhile',
    'adminSelfModelModelMissing': 'The PC is on but the model has not been downloaded yet',
    'adminSelfModelReady': '{model} is ready. When on, your game AI runs on this model',
    'adminSelfModelExtras': 'Image {image} · Voice {voice}',
    'adminSelfModelStateReady': 'ready',
    'adminSelfModelStateOff': 'off',
    'adminSelfModelStateNotSet': 'not set',
    'profileUsageSubtitle': 'Daily AI feature limit status',
    'profileTransactionsTitle': 'Transactions',
    'profileTransactionsSubtitle': 'Coins, gems, purchase history',
    'profileLanguageSettingsTitle': 'Language Settings',
    'profileLanguageSettingsSubtitle': 'UI language, AI text language',
    'profileSettingsSubtitle': 'Language, notifications, volume',
    // Store
    'storeAppbarTitle': 'Store',
    'storeGemShopTab': 'Gem Shop',
    'storeUiSetTab': 'UI Set',
    'storeSfxSetTab': 'SFX Set',
    'storeBgmSetTab': 'BGM Set',
    'storeCharBgmTab': 'Character BGM',
    'storeVoiceConceptTab': 'Voice Concept',
    'storePhoneRequiredTitle': 'Phone Verification Required',
    'storePhoneRequiredContent':
        'Phone verification is required for payments.\nGo to Profile > Linked Accounts to verify.',
    'storePurchaseConfirmTitle': 'Purchase',
    'storePurchaseGemLabel': '{amount} Gems',
    'storePurchaseCoinLabel': '{amount} Coins',
    'storePurchaseConfirmContent': 'Purchase {label} for {cashCost} cash?',
    'storePurchaseButton': 'Buy',
    'storePurchaseSuccess': 'Purchase complete!',
    'storePurchaseFailed': 'Purchase failed.',
    'storeAdSectionTitle': '🎥 Free Coins from Ads',
    'storeGemExchangeTitle': '🔄 Gems → Coins (1 Gem = 50 Coins)',
    'storeGemPackagesTitle': '💎 Gem Packages',
    'storeRefundPolicyNotice': 'Refundable within 7 days if unused (View Details)',
    'storeTestModeNotice': 'Test payment mode. No real charges. Use test cards only.',
    'storeProSubscriptionTitle': '👑 PRO Subscription',
    'storeProCashStoreTitle': '💰 PRO Creator FAM Store',
    'storeProCashStoreSubtitle': 'Use content revenue cash to buy gems/coins.',
    'storeAdWatchTitle': '10 Coins per Ad',
    'storeAdWatchRemaining': '{count} left today (max 3/day)',
    'storeAdWatchButton': 'Watch Ad',
    'storeAdRewardGranted': '🎉 10 coins granted!',
    'storeExchangeGemsOwned': 'Gems Owned',
    'storeExchangeGemsHint': 'Gems to exchange',
    'storeExchangeGemsSuffix': 'Gems',
    'storeExchangeButton': 'Exchange',
    'storeExchangeInvalidAmount': 'Please enter a valid gem amount.',
    'storeExchangeSuccess': 'Exchange complete!',
    'storeExchangeFailed': 'Exchange failed.',
    'storeNoProducts': 'No products available.',
    'storeNoShopItems': 'No items available.',
    'storeShopItemOwned': 'Owned',
    'storeProductBestLabel': 'BEST',
    'storeProSubscriptionButton': 'Subscribe to PRO',
    'storeProSubscribed': 'PRO Active',
    'storeProSubscribedDetail': 'Enjoying all benefits including ad removal',
    'storeProSubscriptionPrice': '₩11,000/mo · Ad-free & more',
    'storeShopItemPurchaseConfirm': '💎 Purchase for {gemCost} gems?',
    // Creator
    'creatorAppbarTitle': 'Creation Studio',
    'creatorNewContentButton': 'Create New',
    'creatorSlotLimitWarning':
        '{used}/{max} content slots used. Delete existing content to create more.',
    'creatorMyWorksTitle': 'My Works',
    'creatorNoWorksTitle': 'No works yet.',
    'creatorNoWorksSubtitle': 'Create your first work!',
    'creatorFirstContentBonus':
        'Earn 100 coins on first publish,\n+200 coins on reaching score 90.',
    'creatorSlotFullTitle': 'Slot Limit Reached',
    'creatorSlotFullContent':
        'All slots are full.\nDelete existing content to create new.',
    'creatorDuplicateTitle': 'Cannot Duplicate',
    'creatorDuplicateSlotFull':
        'Slots full ({used}/{max}).\nDelete content first.',
    'creatorDuplicateSuccess': '"{title}" duplicated.',
    'creatorDuplicateFailed': 'Duplication failed.',
    'creatorStatusDraft': 'Draft',
    'creatorStatusSaved': 'Saved',
    'creatorStatusRegistered': 'Registered',
    'creatorStatusPublished': 'Published',
    'creatorStatusCheckNeeded': 'Review Needed',
    'creatorStatusEvalScore': 'Score',
    'creatorStatusExtracting': 'Extracting',
    'creatorMenuUnpublish': 'Unpublish',
    'creatorMenuPublish': 'Publish',
    'creatorMenuCopyLink': 'Copy Link',
    'creatorMenuDuplicate': 'Duplicate',
    'creatorMenuDelete': 'Delete',
    'creatorDeleteConfirmTitle': 'Delete Work',
    'creatorDeleteConfirmContent': 'Delete "{title}"?',
    'creatorDeleteWarning':
        '⚠️ Cover and character images from this content cannot be reused and will be auto-deleted after retention period.',
    'creatorDeleteSuccess': 'Deleted.',
    'creatorDeleteFailed': 'Failed to delete.',
    'creatorPublishConfirmTitle': 'Publish',
    'creatorPublishConfirmContent': 'Publish "{title}"?',
    'creatorPublishButton': 'Publish',
    'creatorPublishSuccess': 'Published.',
    'creatorPublishFailed': 'Failed to publish.',
    'creatorUnpublishConfirmTitle': 'Unpublish',
    'creatorUnpublishConfirmContent': 'Unpublish "{title}"?',
    'creatorUnpublishButton': 'Unpublish',
    'creatorUnpublishSuccess': 'Set to private.',
    'creatorUnpublishFailed': 'Failed to unpublish.',
    'creatorLinkCopied': 'Copied.',
    'creatorWorksLoadFailed': 'Failed to load works.',
    // Gameplay
    'gameEndConfirmTitle': 'End Game',
    'gameEndConfirmContent':
        'Ending now lets you see the canon match rate.\nAre you sure?',
    'gameContinuePlaying': 'Keep Playing',
    'gameEndButton': 'End',
    'gameGenericError': 'An error occurred.',
    'gameMatchRateTitle': 'Canon Match Rate',
    'gameHintTitle': '💡 Hint',
    'gameHintInsufficientCoin': 'Not enough coins.',
    'gameHintFailed': 'Could not get hint.',
    'gameChoiceConservative': '🟢 Keep',
    'gameChoiceProgressive': '🔴 Change',
    'gameChoiceMovement': '➡️ Move',
    'gameChoiceCost': '🪙3',
    'gameHintCost': '🪙2',
    'gameTtsCost': '🪙5',
    'gameCustomInputHint': 'Custom input (🪙10)',
    'gameStylePickerTitle': 'Select Style',
    'gameStyleAnime': 'Anime',
    'gameStyleWebtoon': 'Webtoon',
    'gameStyleSemiRealistic': 'Semi-Realistic',
    'gameStyleRealistic': 'Realistic',
    'gameStyleComics': 'Comics',
    'gameStyleDiorama': 'Painting',
    'gameStyleGameCg': 'Game CG',
    'gameStylePixelArt': 'Pixel Art',
    'gameImageGenTitle': 'Scene Image Generation',
    'gameVideoGenTitle': 'Scene Video Generation',
    'gameMediaGenConfirmContent': 'This will use {cost} gems.\nDownload and viewing available for 24 hours after generation.\nContinue?',
    'gameImageGenFailed': 'Image generation failed.',
    'gameVideoGenFailed': 'Generation Failed',
    'gameVideoGenErrorContent':
        'Video generation failed.\nGems have been automatically refunded.',
    'gameLoadingText': 'AI is continuing the story...',
    'gameInsufficientGem': 'Not enough gems. Go to the store?',
    'gameInsufficientCoin': 'Not enough coins. Go to the store?',
    'gameStorePopupTitle': 'Notice',
    'gameStorePopupCharge': 'Charge',
    'gameRateLimitError': 'Request limit exceeded. Please try again later.',
    'gameDailyLimitReached': "You've used all of today's plays. Continue tomorrow.",
    'gameFirstPolicyRejected': 'Another player submitted first.',
    'gamePermissionDenied': 'Permission denied.',
    'gameNetworkError': 'A network error occurred.',
    'gameRatingDialogTitle': 'Enjoying this story?',
    'gameRatingLater': 'Later',
    'gameVideoMaxTime': 'Up to 5 min...',
    'gameMultiWaiting': 'Waiting for other players...',
    'gameMultiWaitingCount': '{count}/{total} submitted',
    'gameClearTitle': 'Game Clear!',
    'gameClearContinue': 'Continue in Free Play',
    'gameFreePlayBadge': 'Free Play',
    'gameFreePlayCost': '5 coins',
    'gameDebugTitle': '🛠 Debug Info',
    'gameDebugButton': 'Debug',
    'gameDebugTimePlaceSection': 'Time / Location',
    'gameDebugUnset': 'Unset',
    'gameDebugEventsSection': 'Event Status',
    'gameDebugCharSection': 'Character Status',
    'gameDebugAudioSection': 'Audio',
    'gameConflictHostText': 'Host\'s choice determines the result.',
    'gameConflictMajorityText':
        'Most-voted choice is confirmed after all submit.',
    'gameConflictFirstText': 'First submitted choice is confirmed.',
    'gameTtsNotSupported': 'No voice available for this line.',
    'gameMultiExpelVoteTitle': 'Propose Expulsion Vote',
    'gameMultiExpelVoteContent': 'Expel {nickname} from the party?',
    'gameMultiExpelVoteButton': 'Vote to Expel',
    'gameMultiSceneProcessing': 'Detecting world changes...',
    'gameMultiSceneLoading': 'Loading first scene...',
    'gameMultiSceneGenerating': 'Generating scene...',
    'gameMultiModeSolo': 'Solo Mode',
    'gameMultiModeIndividual': 'Individual Action Mode',
    'gameMultiStatusSingle': 'Solo Play',
    'gameMultiStatusMulti': 'Multiplayer ({count} players)',
    'gameMultiPartySubmit': 'Party Submit {count}/{total}',
    'gameMultiProcessingStart': 'Processing...',
    'gameMultiActionSubmitted': 'LIV-AY is preparing the next scene...',
    'gameMultiWaitingFor': 'Waiting: {members}',
    'gameMultiCustomInputHint': 'Custom input (🪙10)',
    'gameMultiReturnToParty': 'Return to Party',
    'gameMultiSwitchToSolo': 'Switch to Solo',
    'gameMultiInactiveError': 'The game is not active. Please refresh.',
    'gameMultiPartyPaused': 'The party has been paused due to repeated no responses. Submitting an action will resume it.',
    'gameMultiRoomEndedTitle': 'Game Ended',
    'gameMultiRoomEndedMessage': 'This room\'s game has ended. Returning to home.',
    'gameMultiExitMenuTitle': 'Exit',
    'gameMultiChatTitle': 'Chat',
    'gameMultiContactsTitle': 'Contacts',
    'gameMultiContactsPlayers': 'Players',
    'gameMultiContactsNpcs': 'Characters',
    'gameMultiContactsEmpty': 'No one has appeared yet.',
    'gameMultiExitTemporary': 'Leave for now',
    'gameMultiExitTemporaryDesc': 'The game stays active. You can rejoin later.',
    'gameMultiExitEnd': 'End game',
    'gameMultiExitEndDesc': 'End the game and remove it from your save slots.',
    'gameMultiExitEndConfirmTitle': 'End the game?',
    'gameMultiExitEndConfirmMessage': 'The game will be ended and removed from your save slots.',
    'gameMultiExitLeave': 'Leave game',
    'gameMultiExitLeaveDesc': 'Leave the party. The game will continue.',
    'gameMultiExitLeaveConfirmTitle': 'Leave the game?',
    'gameMultiExitLeaveConfirmMessage': 'You cannot rejoin after leaving the party.',
    // Media Library
    'mediaAppbarTitle': 'Media Library',
    'mediaTabAll': 'All', 'mediaTabImage': 'Images',
    'mediaTabVideo': 'Videos', 'mediaTabCharacter': 'Characters',
    'mediaTabCover': 'Covers',
    'mediaLoadFailed': 'Failed to load media.',
    'mediaExpiryExpired': 'Expired',
    'mediaExpiryHoursLeft': 'h left',
    'mediaExpiryMinutesLeft': 'm left',
    'mediaSavedToGallery': 'Saved to gallery.',
    'mediaDownloadFailed': 'Download failed.',
    'mediaStampPreparing': 'Adding the AI mark. This takes a moment.',
    'mediaDeleteConfirmTitle': 'Delete Media',
    'mediaDeleteConfirmImage': 'Delete this image?',
    'mediaDeleteConfirmVideo': 'Delete this video?',
    'mediaDeleteSuccess': 'Deleted.',
    'mediaDeleteFailed': 'Failed to delete.',
    'mediaApplyCover': 'Cover',
    'mediaApplyCharacter': 'Character Image',
    'mediaApplyConfirm': 'Apply this image as {typeLabel}?',
    'mediaApplyButton': 'Apply',
    'mediaApplySuccess': 'Applied as {typeLabel}.',
    'mediaApplyFailed': 'Failed to apply.',
    'mediaDetailOpenVideo': 'Open Video',
    'mediaDetailCopyUrl': 'Copy URL',
    'mediaDetailDownload': 'Save',
    'mediaUrlCopied': 'URL copied.',
    'mediaEmptyStateTitle': 'No generated media.',
    'mediaEmptyStateSubtitle': 'Generate images/videos during gameplay.',
    // UGC
    'ugcAppbarTitleNew': 'Create New Story',
    'ugcAppbarTitleEdit': 'Edit Work',
    'ugcSaveTooltip': 'Save Draft',
    'ugcSaving': 'Saving...',
    'ugcSavePublishedTooltip': 'Save Changes',
    'ugcUnlockEditTooltip': 'Edit Work',
    'ugcDeleteTooltip': 'Delete Work',
    'ugcTitleLabel': 'Content Title',
    'ugcTitleHint': 'e.g. Knight Under the Moonlight',
    'ugcSynopsisLabel': 'Synopsis',
    'ugcSynopsisHint': 'Enter a short description to spark interest.',
    'ugcContextLabel': 'World Setting (Context)',
    'ugcContextHint':
        'Describe the world and background in detail. Min {min} characters.',
    'ugcNsfwLabel': 'Adult (NSFW) Content',
    'ugcNsfwDesc': 'Turn this on if the work contains sexual or violent content.',
    'ugcEraLabel': 'Era / Time Period',
    'ugcEraHint': 'e.g. Joseon mid-period, near-future dystopia, modern Korea',
    'ugcCoverImageExistingButton': 'Regenerate (💎1-3)',
    'ugcCoverImageNewButton': 'Generate Cover (💎1-3)',
    'ugcStructureExtractionSubtitle': 'Extract characters and events from the original story',
    'ugcEpisodeGenerationSubtitle': 'Write a new episode and extract characters and events',
    'ugcWhatIfSectionTitle': 'What if / Sequel',
    'ugcWhatIfSectionHint': 'Change the setting or continue the story. We recommend duplicating the content first.',
    'ugcWhatIfButton': 'What if',
    'ugcSequelButton': 'Write sequel',
    'ugcWhatIfDuplicateRecommend': 'Registered content is worked on a copy to keep the original intact.',
    'ugcWhatIfChangeHint': 'Describe the setting change (e.g. modern city, protagonist becomes a detective)',
    'ugcWhatIfEventsAction': 'Rebuild events 💎1',
    'ugcWhatIfStoryAction': 'Rewrite story 💎2',
    'ugcWhatIfEventsDone': 'Events were rebuilt according to your changes.',
    'ugcWhatIfStoryDone': 'The story was rewritten to match the new setting.',
    'ugcWhatIfError': 'Failed. Please try again later.',
    'ugcSequelHint': 'Describe what continues or changes (e.g. 10 years later, protagonist retired)',
    'ugcSequelAction': 'Write sequel 💎2',
    'ugcSequelDone': 'A sequel draft was created. You can flesh out scenes via structure extraction.',
    'error_CONTENT_LOCKED_DUPLICATE_FIRST': 'Registered works cannot be edited. Please work on a duplicate.',
    'error_WHATIF_DRAFT_REQUIRED': 'Please rebuild events first.',
    'error_WHATIF_AI_PARSE_FAILED': 'Failed to process the AI response. Please try again.',
    'ugcFreeExtractButton': 'Free Extract',
    'ugcExtractingButton': 'Analyzing...',
    'ugcPaidExtractButton': 'Precision Extract (💎2)',
    'ugcEpisodeGenerateButton': 'Generate Episode (💎1)',
    'ugcEpisodeNextButton': 'Next Episode (💎1)',
    'ugcEpisodeDirectionHint': 'Enter direction for next episode (optional)',
    'ugcEpisodeGenerating': 'Generating episode...',
    'ugcEpisodeExtracting': 'Extracting event...',
    'ugcEpisodeListTitle': 'Episodes',
    'ugcEpisodeLabel': 'Episode',
    'ugcEpisodeConfirmGenerate': 'Generate an episode using 1 gem.',
    'ugcEpisodeGemInsufficient': 'Not enough gems. (1 gem required)',
    'ugcContextHasNoEvents': 'Precision extraction required before proceeding.',
    'ugcContextAutoFreeExtract': 'Running free extraction before proceeding.',
    'ugcSynopsisMinError': 'Please enter at least 10 characters for synopsis.',
    'ugcExtractionFastDesc': 'Quick analysis, no gem required',
    'ugcExtractionPrecisionDesc':
        'Scene-level analysis, recommended for long novels',
    'ugcParticipantsHeader': 'Player Settings',
    'ugcMaxPlayersLabel': 'Max players',
    'ugcPlayersSuffix': ' players',
    'ugcGameModeLabel': 'Game Mode',
    'ugcGameModeRealtime': 'Real-time',
    'ugcGameModeTurn': 'Turn-based',
    'ugcTurnLimitLabel': 'Turn Time Limit',
    'ugcTimeoutChangeLabel': 'On Timeout',
    'ugcTimeoutChangeNone': 'None',
    'ugcTimeoutChangeMinor': 'Minor',
    'ugcTimeoutChangeModerate': 'Moderate',
    'ugcTimeoutChangeDrastic': 'Drastic',
    'ugcGameRulesLabel': 'Game Rules',
    'ugcGameRulesHint':
        'Enter multiplayer rules, prohibited actions, special rules, etc.',
    'ugcLateJoinLabel': 'Late Join',
    'ugcPartyLimitLabel': 'Party Size',
    'ugcPartySoloPlay': 'Solo Play',
    'ugcPartyMembersSuffix': ' members',
    'ugcPartyChangeLabel': 'Party Change During Game',
    'ugcIndividualActivityLabel': 'Individual Activity',
    'ugcIndividualActivityDesc': 'Each party handles independent events.',
    'ugcTempSoloLabel': 'Temp Solo Allowed',
    'ugcTempSoloDesc': 'Party members can temporarily act solo.',
    'ugcCharacterSelectionLabel': 'Character Selection',
    'ugcCharacterSelectionPlayer': 'Player Choice',
    'ugcCharacterSelectionRandom': 'Random',
    'ugcCharacterPublicLabel': 'Nickname Visible',
    'ugcCharactersSection': 'Characters',
    'ugcCountSuffix': '',
    'ugcRelationshipsSection': 'Relationships',
    'ugcEventsSection': 'Events',
    'ugcAudioSection': '🎵 Audio Settings',
    'ugcEvalButton': 'Evaluate Work',
    'ugcFloatingTop': 'Top',
    'ugcFloatingCharacters': 'Characters',
    'ugcFloatingRelations': 'Relations',
    'ugcFloatingEvents': 'Events',
    'ugcFloatingRegister': 'Register',
    'ugcValidationTitleEmpty': 'Please enter a content title.',
    'ugcValidationCharName': 'Please enter a name for Character {index}.',
    'ugcValidationSynopsisShort':
        'Synopsis must be at least {min} characters. (Current: {current})',
    'ugcValidationContextShort':
        'World setting must be at least {min} characters. (Current: {current})',
    'ugcTimeLimitUnlimited': 'No Limit',
    'ugcTimeLimitMinSuffix': ' min',
    'ugcTimeLimitHourSuffix': ' hr',
    'ugcTimeReevalNow': 'Re-evaluation available now',
    'ugcTimeMinutesAfter': '{min} min later ({time})',
    'ugcTimeHoursAfter': '{h}h {m}m later ({time})',
    'ugcUnownedItemsTitle': 'Unowned Items Included',
    'ugcUnownedItemsDesc':
        'Some audio items are not purchased.\nProceed excluding unavailable items?',
    'ugcUnownedItemsExclude': 'Exclude & Continue',
    'ugcDraftFoundTitle': 'Draft in Progress',
    'ugcDraftFoundDesc': 'You have a work in progress. Would you like to continue editing it?',
    'ugcDraftFoundResume': 'Continue Editing',
    'ugcDraftFoundNew': 'Start New',
    'ugcDeleteTitle': 'Delete Work',
    'ugcDeleteContent': 'Delete this work?\nThis cannot be undone.',
    'ugcDeleteWarning':
        '⚠️ Cover and character images cannot be reused and will be auto-deleted after the retention period.',
    'ugcDeleteSuccess': 'Work deleted.',
    'ugcCoverPickerTitle': 'Select Cover Image',
    'ugcCoverPickerEmpty': 'No cover images generated.',
    'ugcCoverGenTitle': 'Generate Cover Image',
    'ugcCoverGenCharacters': 'Featured Characters',
    'ugcCoverGenMaxChars': '(max 4)',
    'ugcCoverGenStyleLabel': 'Style',
    'ugcCoverGenGenerate': 'Generate',
    'ugcCharImageGenStyleSelect': 'Select a style',
    'ugcCharCloseupKeepStyleHint': 'Keeps the original character and art style.',
    'ugcAdultGenNoRefundNotice':
        '⚠️ Allowing adult content bypasses the image safety guideline. If the AI model\'s own censorship rejects the generation, gems will not be refunded.',
    'ugcCharImageGenLoading': 'Generating image...',
    'ugcCharImageModTitle': 'Modify Character Image',
    'ugcCharImageModQuestion': 'Modify the character image?',
    'ugcCharImageModButton': 'Modify',
    'ugcMediaLibError': 'Failed to load media library.',
    'ugcExtractExistingDisabled': 'Registered works cannot be modified.',
    'ugcExtractNoTitle': 'Please enter a content title first.',
    'ugcExtractSynopsisShort': 'Synopsis must be at least {min} characters.',
    'ugcExtractContextShort':
        'World setting must be at least {min} characters.',
    'ugcExtractOverlapTitle': 'Overwrite Structure',
    'ugcExtractOverlapContent':
        'Replace current characters, relationships, and events with AI extraction results.\nExisting episodes will be deleted.\nResults will be saved automatically.',
    'ugcContextEditWarning':
        'Editing the original story directly may desync the position data of already extracted structure or generated episodes.',
    'ugcExtractButton': 'Extract',
    'ugcExtractResultSaved': 'Extraction results saved.',
    'ugcExtractError': 'Structure extraction failed.',
    'ugcExtractErrorDialogTitle': 'Extraction Error',
    'ugcExtractCancelConfirmTitle': 'Extraction in Progress',
    'ugcExtractCancelConfirmMessage': 'Detailed extraction is in progress. You can let it continue in the background or cancel it.',
    'ugcExtractCancelWaitButton': 'Keep Waiting',
    'ugcExtractBackgroundButton': 'Continue in Background',
    'ugcExtractStopButton': 'Stop Extraction',
    'ugcExtractNoRefundNotice': 'The AI call already in progress cannot be cancelled, and gems are not refunded if you stop the extraction.',
    'ugcExtractPaidTitle': 'Precision Extract',
    'ugcExtractPaidConfirmExisting':
        'Current content will be replaced with AI results.\nExisting episodes will be deleted.\nResults will be saved automatically.\n2 gems will be consumed.',
    'ugcExtractPaidConfirmNew':
        'Scene-level precision analysis will run.\nResults will be saved automatically.\n2 gems will be consumed. Continue?',
    'ugcExtractPaidButton': 'Extract (💎2)',
    'ugcExtractProgressAnalyzingScenes': 'Analyzing scenes…',
    'ugcExtractProgressAnalyzingFlow': 'Analyzing story flow…',
    'ugcExtractProgressAnalyzingRelations': 'Organizing event relationships…',
    'ugcExtractProgressTitle': 'Precision Analysis in Progress',
    'ugcExtractProgressCharUnit': ' chars',
    'ugcExtractProgressSceneUnit': ' scenes',
    'ugcExtractCompleteTitle': 'Analysis Complete',
    'ugcExtractCompleteMessage': '{events} events, {chars} characters saved.',
    'ugcExtractWarningTitle': 'Extraction Complete',
    'ugcExtractWarningDesc': 'AI extraction results applied to form.',
    'ugcExtractPaidError': 'Precision extraction failed.',
    'ugcGemInsufficient': 'Not enough gems. (1 gem required)',
    'ugcExtractPaidGemInsufficient': 'Not enough gems. (2 gems required)',
    'ugcEvalErrorScoreTooLow': 'Score below 60. Check re-evaluation time.',
    'ugcEvalErrorNetwork': 'A network error occurred.',
    'ugcAutoSaveError': 'Auto-save failed.',
    'ugcSaveError': 'Failed to save content.',
    'ugcCharIdError': 'Failed to get character ID.',
    'ugcContentLoadError': 'Failed to load content.',
    'ugcImageGenError': 'Image generation failed.',
    'ugcRegisterSuccess': 'Registered as private.',
    'ugcRegisterError': 'Registration failed.',
    'ugcAutoSaveSuccess': 'Auto-saved.',
    'ugcLeaveConfirmTitle': 'Leave',
    'ugcLeaveConfirmMessage': 'You have unsaved changes.\nSave and leave the content creation screen?',
    'ugcLeaveConfirmMessageWithRestore': 'You have unsaved changes.\nYou can restore to the state before editing, or save the current state and leave.',
    'ugcRestoreSnapshotButton': 'Restore',
    'ugcLeaveWithoutSaveButton': 'Save & Leave',
    'ugcEpisodeDeleteTooltip': 'Delete episode',
    'ugcEpisodeDeleteTitle': 'Delete',
    'ugcEpisodeDeleteConfirm': 'Deleting this episode will also remove its content from the context.\nProceed?',
    'ugcEpisodeDeleteSuccess': 'Episode deleted.',
    'ugcEpisodeDeleteError': 'Failed to delete episode.',
    'ugcEpisodeRegenerateTooltip': 'Regenerate episode',
    'ugcEpisodeRegenerateTitle': 'Regenerate',
    'ugcEpisodeRegenerateConfirm': 'Regenerate this episode using 1 gem.',
    'ugcEpisodeRegenerateHint': 'Enter what you\'d like changed (optional)',
    'ugcEpisodeRegenerateSuccess': 'Episode regenerated.',
    'ugcSavePublishedTitle': 'Save Changes',
    'ugcSavePublishedDesc':
        'Editing a published work sets it to saved and unpublishes it. Continue?',
    'ugcSavePublishedButton': 'Save',
    'ugcSavePublishedSuccess': 'Saved. Publication cancelled.',
    'ugcUnlockEditTitle': 'Edit Work',
    'ugcUnlockEditDesc':
        'Selecting Edit will unregister the work. Do you want to proceed?',
    'ugcUnlockEditButton': 'Edit',
    'ugcCharNameHint': 'Character name',
    'ugcGenderLabel': 'Gender',
    'ugcGenderUnknown': 'Unspecified',
    'ugcGenderMale': 'Male',
    'ugcGenderFemale': 'Female',
    'ugcAgeGroupLabel': 'Age Group',
    'ugcAgeGroupUnknown': 'Unknown',
    'ugcAgeGroupChild': 'Child',
    'ugcAgeGroupTeen': 'Teen',
    'ugcAgeGroupYoungAdult': 'Young Adult',
    'ugcAgeGroupAdult': 'Adult',
    'ugcAgeGroupMiddle': 'Middle-aged',
    'ugcAgeGroupOld': 'Senior',
    'ugcVoiceSettingsTitle': 'Voice Settings (TTS)',
    'ugcVoiceToneLabel': 'Tone',
    'ugcVoiceToneEnergetic': 'Energetic',
    'ugcVoiceToneCold': 'Cold',
    'ugcVoiceToneAffectionate': 'Warm',
    'ugcVoiceToneSickly': 'Sickly',
    'ugcVoiceToneCalm': 'Calm',
    'ugcVoiceToneRough': 'Rough',
    'ugcVoiceToneNoble': 'Noble',
    'ugcVoiceToneMysterious': 'Mysterious',
    'ugcVoicePitchLabel': 'Pitch',
    'ugcVoiceSpeedLabel': 'Speed',
    'ugcVoicePreviewButton': 'Preview voice',
    'ugcVoicePreviewTitle': 'Voice preview',
    'ugcVoicePreviewError': 'Failed to preview voice.',
    'ugcVoicePitchUnsupported': 'Pitch adjustment preview is not supported on this device; playing at default pitch.',
    'ugcEmotionBgmTitle': 'Emotion BGM',
    'ugcEmotionJoy': 'Joy',
    'ugcEmotionAnger': 'Anger',
    'ugcEmotionSadness': 'Sadness',
    'ugcEmotionPleasure': 'Pleasure',
    'ugcRequiredAppearanceLabel': 'Required',
    'ugcPlayableLabel': 'Playable',
    'ugcCharImageGenButtonNew': 'Generate Character Image (💎1)',
    'ugcCharImageGenButtonRegen': 'Regenerate Image (💎1)',
    'ugcBgmGenButtonNew': 'Generate Theme BGM (💎2)',
    'ugcBgmGenButtonRegen': 'Regenerate (💎2)',
    'ugcCharBgmGenButtonNew': 'Generate Character BGM (💎2)',
    'ugcCharBgmGenButtonRegen': 'Regenerate (💎2)',
    'ugcCharCloseupGenTitle': 'Generate Closeup Image',
    'ugcCharCloseupGenButtonNew': 'Generate Closeup Image (💎1)',
    'ugcCharCloseupGenButtonRegen': 'Regenerate Closeup (💎1)',
    'ugcCharDeleteTooltip': 'Delete Character',
    'ugcCharMergeAction': 'Merge into Another',
    'ugcCharDeleteAction': 'Delete',
    'ugcCharMergeSelectTitle': 'Select Target Character',
    'ugcCharMergeConfirmTitle': 'Merge Characters',
    'ugcCharMergeConfirmBody':
        'Merge {a} into {b}.\n\n'
        '- {a}\'s titles, empty fields, and relationships will be transferred to {b}.\n'
        '- References to {a} in events will be replaced with {b}.\n'
        '- The {a} character will be deleted.\n\n'
        'This action cannot be undone.',
    'ugcCharMergeConfirmButton': 'Merge',
    'ugcCharMergeSuccess': 'Merge complete',
    'ugcCharMergeError400': 'Character not found.',
    'ugcCharMergeError403': 'Only your own works can be edited.',
    'ugcCharMergeErrorNetwork': 'An error occurred. Please try again.',
    'ugcCharMergeCandidatesTitle': 'Character merge candidates',
    'ugcCharMergeCandidatesDesc':
        'These shorter names appear to be part of the full name below. Only checked items will be merged into the full name.',
    'ugcCharMergeCandidatesSkip': 'Skip',
    'ugcCharMergeCandidatesApply': 'Apply merge',
    'ugcCharProtagonistMarker': '(Protagonist)',
    'ugcBehavioralInfo': 'Behavioral Info',
    'ugcAddFieldButton': 'Add Field',
    'ugcRelationshipAffection': 'Affection',
    'ugcRelationshipHostility': 'Hostility',
    'ugcRelationshipTrust': 'Trust',
    'ugcRelationshipFear': 'Fear',
    'ugcEventNameLabel': 'Event Name',
    'ugcEventNameHint': 'e.g. First Meeting',
    'ugcEventStageRange': 'Stage Range',
    'stage_0': 'Not Occurred',
    'stage_1': 'Introduction',
    'stage_2': 'Development',
    'stage_3': 'Crisis',
    'stage_4': 'Climax',
    'stage_5': 'Resolution',
    'stage_6': 'End',
    'ugcEventPriority': 'Priority',
    'ugcEventTriggersTitle': 'Trigger Conditions',
    'ugcEventTriggersEventStages': 'Event Stage Conditions',
    'ugcEventTriggersEventResults': 'Event Result Conditions',
    'ugcEventTriggersCharStates': 'Character State Conditions',
    'ugcEventTriggersCharRelations': 'Character Relation Conditions',
    'ugcEventTriggersCharLocations': 'Character Location Conditions',
    'ugcEventTriggersTime': 'Time Condition',
    'ugcEventTriggersRequiredChars': 'Required Characters',
    'ugcEventTriggersForbiddenChars': 'Forbidden Characters',
    'ugcEventTriggersNoCondition': 'No Condition',
    'ugcTriggerCharDropdown': 'Character',
    'ugcTriggerEventDropdown': 'Select Event',
    'ugcTriggerTimeHint': 'e.g. night, morning, summer',
    'ugcTriggerLocationHint': 'Location keyword',
    'ugcTriggerResultHint': 'Result content (200 chars)',
    'ugcTriggerMinLabel': 'Min',
    'ugcTriggerMaxLabel': 'Max',
    'ugcMainThemeBgm': 'Main Theme BGM',
    'ugcBgmNone': 'None',
    'ugcBgmShopNote': 'Purchase BGM sets in the store to select.',
    'ugcUnownedItemMsg': '"{name}" requires purchase.',
    'ugcUnownedItemPriceLabel': 'Price: 💎',
    'ugcUnownedItemPurchase': 'Purchase',
    'ugcUnownedItemPurchaseSuccess': 'Purchase complete!',
    'ugcUnownedItemPurchaseError': 'Purchase failed.',
    'ugcMediaPickerTitle': 'Select Character Image',
    'ugcIncludeAllMedia': 'All',
    'ugcContextOverLimitConfirm': 'The text exceeds the limit ({count}/{limit}); the excess will be deleted. Proceed?',
    'ugcMediaPickerEmpty': 'No saved character images.',
    'ugcCharNameEmpty': 'No name',
    'ugcEvalScoreTotal': '/ 100',
    'ugcEvalResultMasterpiece': '🏆 Featured criteria met!',
    'ugcEvalResultPass': '✅ Eligible for registration',
    'ugcEvalResultFail': '❌ Ineligible (below 60)',
    'ugcEvalScoreOriginality': 'Originality',
    'ugcEvalScoreImmersion': 'Immersion',
    'ugcEvalScoreCharacter': 'Character Appeal',
    'ugcEvalScoreInteractivity': 'Interactivity',
    'ugcEvalScoreSuffix': 'pts',
    'ugcEvalRegisterButton': 'Register Work',
    'ugcEvalReasonLabel': 'Evaluation Comment',
    // Character field labels
    'cf_intro': 'Introduction',
    'cf_race': 'Race',
    'cf_personality': 'Personality', 'cf_speechStyle': 'Speech Style',
    'cf_appearance': 'Appearance', 'cf_face': 'Face',
    'cf_bodyType': 'Body Type', 'cf_skinTone': 'Skin Tone',
    'cf_atmosphere': 'Atmosphere', 'cf_job': 'Job',
    'cf_secret': 'Secret (Narrative)', 'cf_hidden': 'Secret (AI)',
    'cf_forbidden': 'Absolute Prohibition', 'cf_talent': 'Talent',
    'cf_background': 'Background', 'cf_goals': 'Goals',
    'cf_plans': 'Plans', 'cf_tasks': 'Tasks',
    'cf_values': 'Values', 'cf_restrictions': 'Restrictions',
    'cf_desires': 'Desires', 'cf_abilities': 'Abilities',
    'cf_trauma': 'Trauma',
    // Character field hints
    'cfh_intro': 'A summary introducing the character (within 100 chars)',
    'cfh_race': 'e.g. human, elf, dragon',
    'cfh_personality': 'e.g. cynical, analytical; warm, passionate',
    'cfh_speechStyle': 'e.g. formal, casual, technical jargon',
    'cfh_appearance': 'e.g. red hair, tall, dark eyes',
    'cfh_face': 'e.g. sharp eyes, gentle impression',
    'cfh_bodyType': 'e.g. slim and tall',
    'cfh_skinTone': 'e.g. light peach, dark brown',
    'cfh_atmosphere': 'e.g. cold and aristocratic',
    'cfh_job': 'e.g. detective, doctor, student',
    'cfh_secret': 'Hidden secret in the story',
    'cfh_hidden': 'Hidden fact known only to AI',
    'cfh_forbidden': 'Actions/speech AI must never perform',
    'cfh_talent': 'Special talents or abilities',
    'cfh_background': "Character's past and origin",
    'cfh_goals': 'Current objectives',
    'cfh_plans': 'Plans in progress',
    'cfh_tasks': 'Assigned tasks',
    'cfh_values': 'Important values',
    'cfh_restrictions': 'Factors limiting behavior',
    'cfh_desires': 'Deep desires or obsessions',
    'cfh_abilities': 'Skills and special abilities',
    'cfh_trauma': 'Emotional wounds or trauma',
    // Event field labels/hints
    'ef_description': 'Description', 'ef_summary': 'Summary',
    'efh_description': 'Event details',
    'efh_summary': 'Brief event summary (under 100 chars)',
    // Navigation Bar
    'navHome': 'Home',
    'navCreator': 'Create',
    'navStore': 'Store',
    'navProfile': 'My Page',
    'navDeletionPending': 'Withdrawal Pending',
    'navDeletionPendingDesc':
        'Your withdrawal request has been submitted.\nProcessing may take up to 7 days.',
    'navLogout': 'Logout',
    'navCancelDeletion': 'Cancel Withdrawal',
    'navCancelDeletionError': 'Failed to cancel withdrawal.',
    // Usage Screen
    'usageAppbarTitle': 'Usage',
    'usageLoadError': 'Failed to load usage data.',
    'usageLabelGameTurns': 'Game Turns',
    'usageLabelImageGen': 'Image Generation',
    'usageLabelEval': 'Content Evaluation',
    'usageLabelExtract': 'Content Extraction',
    'usageDailyLabel': '{date} Daily Usage',
    'usageDailyReset': '* Resets daily at midnight (UTC).',
    'usageGradeUser': 'User',
    'usageGradeCreator': 'Creator',
    'usageGradeProUser': 'Pro User',
    'usageGradeProCreator': 'Pro Creator',
    // Transactions Screen
    'transAppbarTitle': 'Transactions',
    'transEmpty': 'No transactions found.',
    'transDailyBonus': 'Daily Bonus',
    'transPlayMission': 'Play Mission Reward',
    'transTutorialMission': 'Tutorial Reward',
    'transAdWatch': 'Ad Watched',
    'transGameTurn': 'Game Turn',
    'transGemToCoin': 'Gems → Coins',
    'transPurchase': 'Purchase',
    'transCreatorRevenue': 'Creator Revenue',
    'transCashout': 'Cashout',
    // My Page Screen
    'myPageAppbarTitle': 'Profile',
    'myPageNicknameEmpty': '(No nickname)',
    'myPageCoinsGems': '{coins} coins · {gems} gems',
    'myPageNicknameTooltip': 'Change Nickname',
    'myPageAdultVerifTitle': 'Age Verification',
    'myPageAdultVerifComplete': 'Verified',
    'myPageAdultVerifIncomplete': 'Unverified (adult content restricted)',
    'myPageVerifyButton': 'Verify',
    'myPageNsfwTitle': 'Disable NSFW Filter',
    'myPageNsfwDesc': 'Show adult content in your feed',
    'myPageLogoutTitle': 'Logout',
    'myPageWithdrawTitle': 'Withdraw',
    'myPageWithdrawDesc':
        'There is a 24-hour holding period after requesting withdrawal.',
    'myPageWithdrawCancelTitle': 'Cancel Withdrawal\nRequested: {date}',
    'myPageWithdrawCancelDesc': 'Cancellable within 24 hours',
    'myPageLogoutConfirm': 'Are you sure you want to logout?',
    'myPageNicknameDialogTitle': 'Change Nickname',
    'myPageNicknameHint': 'New nickname (2–20 characters)',
    'myPageChangeButton': 'Change',
    'myPageNicknameChanged': 'Nickname updated.',
    'myPageNicknameChangeFailed': 'Failed to change nickname.',
    'myPageNsfwChangeFailed': 'Failed to update NSFW setting.',
    'myPageAdultDialogTitle': 'Age Verification',
    'myPageAdultDialogContent':
        'Are you 19 or older and consent to adult content?',
    'myPageAgreeButton': 'Agree',
    'myPageDisagreeButton': 'No',
    // Linked Accounts Screen
    'linkedUnlinkTitle': 'Unlink {label}',
    'linkedUnlinkContent': 'Are you sure you want to unlink {label}?',
    'linkedUnlinkButton': 'Unlink',
    'linkedUnlinkSuccess': '{label} unlinked.',
    'linkedGoogleSuccess': 'Google account linked.',
    'linkedGoogleError': 'Google link failed: {err}',
    'linkedAppleSuccess': 'Apple account linked.',
    'linkedAppleError': 'Apple link failed: {err}',
    'linkedEmailSuccess': 'Email linked.',
    'linkedPhoneSuccess': 'Phone number linked.',
    'linkedPhoneVerifCodeSent': 'Verification code sent to {phone}.',
    'linkedPhoneVerified': 'Phone number verified.',
    'linkedInvalidCode': 'Invalid verification code.',
    'linkedEmailTitle': 'Link Email/Password',
    'linkedEmailField': 'Email',
    'linkedPasswordField': 'Password',
    'linkedLinkButton': 'Link',
    'linkedPhoneTitle': 'Link Phone Number',
    'linkedPhoneField': 'Phone Number',
    'linkedPhoneFormat': 'e.g. +821012345678',
    'linkedCodeField': 'Verification Code',
    'linkedVerifyButton': 'Verify',
    'linkedSendCodeButton': 'Send Code',
    'linkedReenterPhone': 'Re-enter phone number',
    'linkedAppbarTitle': 'Linked Accounts',
    'linkedInfoText':
        'You can sign in with linked accounts.\nThe last linked account cannot be removed.',
    'linkedStatusLinked': 'Linked',
    'linkedStatusNotLinked': 'Not linked',
    'linkedLastProviderTooltip': 'Cannot remove the last linked account',
    'linkedEmailProviderLabel': 'Email/Password',
    'linkedPhoneProviderLabel': 'Phone Number',
    'linkedAlreadyLinked': 'Account already linked.',
    'linkedCredentialTaken': 'Credentials already used by another account.',
    // Creator Dashboard
    'dashAppbarTitle': 'Creator Studio',
    'dashInitialLoading': 'Loading your creator data...',
    'dashLoadError': 'Failed to load data.',
    'dashRevenueInfoTitle': '📝 Revenue Policy',
    'dashRevenueRate':
        '{rate}% of coin consumption in your content is settled as cash.',
    'dashRevenueRule1': 'Settlement requests available 14 days after accrual.',
    'dashRevenueRule2':
        'Approved amounts are paid on the 10th of the following month.',

    'dashCurrentRankLabel': 'Current Creator Ranking',
    'dashTopRank': 'Top {rank}',
    'dashAppliedRate': 'Rate: {rate}%',
    'dashNextRankSteps': '{steps} steps to next rank',
    'dashCashableLabel': 'Your FAM',
    'dashCashableAmount': '{amount} cash',
    'dashPendingLabel': 'Pending',
    'dashPendingAmount': '+{amount} cash',

    'dashCashoutNeedsPro': 'Cashout (PRO Creator required)',
    'dashCashoutMinAmount': 'Minimum 10,000 cash required (current: {amount})',
    'dashCashoutButton': 'Request Cashout',
    'dashProBenefit': 'PRO subscription unlocks cashout and ad removal',
    'dashCashoutDialogTitle': 'Request Cashout',
    'dashCashoutAmount': 'Amount: {amount} cash',
    'dashCashoutAccountInfo': 'Deposit account: {account}',
    'dashCashoutImmediate': 'Deposited to your registered account immediately.',
    'dashBankCodeLabel': 'Bank Code',
    'dashBankCodeHint': 'e.g. 004 (Kookmin), 020 (Woori)',
    'dashAccountLabel': 'Account Number',
    'dashAccountHint': 'Numbers only (e.g. 12345678901234)',
    'dashAccountHolderLabel': 'Account Holder',
    'dashAccountHolderHint': 'Enter account holder name',
    'dashResidentLabel': 'Resident No. last 7 digits',
    'dashResidentHint': 'For withholding tax report',
    'dashPayoutAccountTitle': 'Payout Account',
    'dashPayoutAccountNone':
        'No account registered. Register one to cash out.',
    'dashPayoutAccountLoading': 'Loading account details...',
    'dashPayoutAccountLoadError':
        'Failed to load account details. Pull down to refresh.',
    'dashPayoutAccountRegister': 'Register',
    'dashPayoutAccountChange': 'Change',
    'dashPayoutAccountSaved': 'Payout account registered.',
    'dashPayoutAccountSaveFailed':
        'Failed to register the account. Please try again later.',
    'dashPayoutAccountRequired': 'Please register your bank account first.',
    'dashSubmitButton': 'Submit',
    'dashValidationError': 'Please fill in all fields correctly.',
    'dashCashoutSuccess':
        '✅ Settlement complete. Deposited to your registered account immediately.',
    'dashCashoutScheduled':
        '✅ Settlement scheduled. Deposited to your registered account on {date}.',
    'dashCashoutFailed': 'Request failed. Please try again later.',
    'error_PAYOUT_ACCOUNT_NOT_REGISTERED':
        'No payout account registered. Please register your bank account first.',
    'error_PAYOUT_NOT_CONFIGURED':
        'The payout service is not ready yet. Please try again later.',
    'error_TOSS_PAYOUT_FAILED':
        'Deposit request failed. Your cash has been refunded — please try again later.',
    'error_TOSS_SELLER_REGISTRATION_FAILED':
        'Payout account verification failed. Please check your account details.',
    // Multi Session Lobby
    'sessionMinPlayers': 'At least 2 players required.',
    'sessionStartFailed': 'Failed to start game.',
    'sessionIdCopied': 'Session ID copied.',
    'sessionContentLabel': 'Content',
    'sessionIdLabel': 'Session ID',
    'sessionCopyButton': 'Copy',
    'sessionConflictLabel': 'Conflict Resolution',
    'sessionPlayersCount': '{current} / {max}',
    'sessionParticipantsLabel': 'Participants',
    'sessionStarting': 'Starting...',
    'sessionWaitingForHost':
        'Game will start automatically when the host begins.',
    'sessionHostBadge': 'Host',
    'sessionMeBadge': 'Me',
    'sessionWaitingSlot': 'Waiting...',
    // Report Screen
    'reportAppbarTitle': 'Report',
    'reportTargetTypeContent': 'Content',
    'reportTargetTypeComment': 'Comment',
    'reportTargetTypeUser': 'User',
    'reportReasonSpam': 'Spam',
    'reportReasonHate': 'Hate Speech',
    'reportReasonAdult': 'Adult Content',
    'reportReasonCopyright': 'Copyright Violation',
    'reportReasonOther': 'Other',
    'reportDetailHint': 'Add details (optional)',
    'reportSubmitButton': 'Submit Report',
    'reportSuccess': 'Report submitted.',
    'reportFailed': 'Failed to submit report.',
    'reportTypeLabel': 'Report Type',
    'reportReasonLabel': 'Reason',
    'reportDetailLabel': 'Details',
    // Pro Subscription Screen
    'proAppbarTitle': 'PRO Subscription',
    'proCurrentPlan': 'Current Plan',
    'proUserPlan': 'User',
    'proCreatorPlan': 'Creator',
    'proProUserPlan': 'PRO User',
    'proProCreatorPlan': 'PRO Creator',
    'proSubscribeButton': 'Subscribe',
    'proManageButton': 'Manage Subscription',
    'proLoadError': 'Failed to load subscription info.',
    'proFeaturesTitle': 'Benefits',
    'proBenefit1': 'Revenue cashout (10,000 coins or more)',
    'proBenefit2': 'Ad-free experience (during subscription)',
    'proBenefit3': 'Premium creator analytics dashboard',
    'proBenefit4': 'PRO profile badge',
    'proBenefit5': '10% discount on game turns (coming soon)',
    'proProPlanLabel': 'PRO Active',
    'proFreePlanLabel': 'Free Plan',
    'proEnjoyingLabel': 'Enjoying all PRO benefits',
    'proUpgradePrompt': 'Subscribe to unlock premium benefits',
    'proMonthlyLabel': 'Monthly Subscription',
    'proMonthlyPrice': '₩11,000 / month',
    'proSubscribingLabel': 'Subscribed',
    'proStartButton': 'Start PRO Subscription',
    'proRestoreButton': 'Restore Purchases',
    'proLegalText':
        '• Subscriptions are managed via App Store / Google Play.\n• Auto-renews unless cancelled 24h before billing date.\n• Refunds follow each store\'s policy.',
    'reportReasonPrivacy': 'Privacy Violation',
    'reportSelectReason': 'Please select a reason.',
    'reportMinLength': 'Please enter at least 10 characters.',
    'reportDetailTitle': 'Add details (10+ characters)',
    'reportDetailPlaceholder': 'Describe the issue in detail.',
    'reportFalseWarning': 'False reports may result in service restrictions.',
    'reportSubmitLabel': 'Submit Report',
    'reportSuccessWithNote':
        'Report submitted. We will review and take action.',
    // Profile condition labels
    'conditionAttendanceDays': 'Attendance Days',
    'conditionEvalScore80': 'Popularity Score 80+',
    'conditionUniqueUsers10': 'Unique Players 10+',
    'conditionPlayCount100': 'Play Count 100+',
    'conditionUniqueUsers30': 'Unique Players 30+',
    'conditionRating1535': 'Ratings 15+ & Score 3.5+',
    // Multi Lobby Screen
    'multiLobbyAppbarTitle': 'Multiplayer Lobby',
    'multiLobbyInviteCopied': 'Invite code copied.',
    'multiLobbyJoinError': 'Failed to join session.',
    'multiLobbyContentLoadError': 'Failed to load content info.',
    'multiLobbyAdultBlocked': 'This content requires adult verification.',
    'multiLobbyCreateError': 'Failed to create session.',
    'multiLobbyRoomCreateError': 'Failed to create room.',
    'multiLobbyInviteTooltip': 'Copy invite code',
    'multiLobbyInviteShareTooltip': 'Share invite link',
    'multiLobbyInviteShareText': "Let's play together on Liv_ay!",
    'multiLobbyNewRoom': 'New Room',
    'multiLobbyJoinCodeHint': 'Enter invite code',
    'multiLobbyEnterButton': 'Enter',
    'multiLobbyInviteCode': 'Invite Code',
    'multiLobbyParticipants': '{current}/{max}',
    'multiLobbyNewParty': 'New Party',
    'multiLobbyGameRules': 'Game Rules',
    'multiLobbyIndividualNotice':
        'This game progresses independently for each party. The same event may unfold differently for different parties.',
    'multiLobbyTempSoloNotice':
        'Party members can temporarily switch to solo to act independently during the game.',
    'multiLobbyStartGame': 'Start Game',
    'multiLobbyStartingGame': 'Starting game...',
    'multiLobbyNoParty': 'No parties yet',
    'multiLobbyPartyN': 'Party {id}',
    'multiLobbyJoinParty': 'Join Party',
    'multiLobbyMyParty': 'My Party',
    'multiLobbyRoomSettings': 'Room Settings',
    'multiLobbyGameMode': 'Game Mode',
    'multiLobbySyncMode': 'Turn-Based (All Submit)',
    'multiLobbyAsyncMode': 'Real-Time (Instant)',
    'multiLobbyMaxPlayers': 'Max Players',
    'multiLobbyMaxPlayersFixed': 'Set by content',
    'multiLobbyPartySize': 'Party Size',
    'multiLobbyTurnTimeLimit': 'Turn Time Limit',
    'multiLobbyNoTimeLimit': 'No Limit',
    'multiLobbyTimeoutChange': 'Timeout Effect',
    'multiLobbyTimeoutNone': 'None',
    'multiLobbyTimeoutMinor': 'Minor',
    'multiLobbyTimeoutModerate': 'Moderate',
    'multiLobbyTimeoutDrastic': 'Drastic',
    'multiLobbyCharacterSelection': 'Character Selection',
    'multiLobbyCharSelPlayer': 'Player Chooses',
    'multiLobbyCharSelRandom': 'Random Assign',
    'multiLobbyRandomCharacter': 'Random Character',
    'multiLobbyRandomCharLabel': 'Random',
    'multiLobbyCharPublic': 'Nickname Visible',
    'multiLobbyAllowLateJoin': 'Allow Late Join',
    'multiLobbyAllowPartyChange': 'Allow Party Change',
    'multiLobbySelectCharacter': 'Select Character',
    'multiLobbyCharacterSelectionPending':
        'All party members must select a character before the game can start.',
    'multiLobbyCharacterIdHint': 'Enter character ID',
    'multiLobbyJoinVotePending': 'Join request vote in progress',
    'multiLobbyLeaveParty': 'Leave',
    'multiLobbyLeaveConfirmTitle': 'Leave Party',
    'multiLobbyLeaveConfirmContent': 'Are you sure you want to leave the party?',
    'multiLobbyLeaveConfirmSoloContent': 'You are the only member. Leaving will delete this party. Continue?',
    'multiLobbyPartyNameHint': 'Enter party name',
    'multiLobbyKickConfirmTitle': 'Remove Member',
    'multiLobbyKickConfirmContent': 'Remove {nickname} from the party?',
    'multiLobbyKickConfirmButton': 'Remove',
    // Language Settings
    'langSettingsTitle': 'Language Settings',
    'langSettingsUiLanguage': 'UI Language',
    'langSettingsGameLanguage': 'AI Text Language',
    'langSettingsGameLanguageSub': 'Language for AI-generated stories and dialogues',
    'langKo': '한국어', 'langEn': 'English', 'langJa': '日本語', 'langZh': '中文',
    'langSettingsSaved': 'Language settings saved.',
    'settingsTitle': 'Settings',
    'settingsVolumeSection': 'Volume',
    'settingsSfxLabel': 'SFX',
    'settingsLanguageSection': 'Language',
    'settingsGameplayLabel': 'Gameplay',
    'settingsSaveFailed': 'Failed to save.',
    'settingsNotificationSection': 'Notifications',
    'settingsNotificationLabel': 'Push Notifications',
    'settingsNotificationDesc': 'Receive notifications for multiplayer scene updates, etc.',
    'settingsNotificationConsentTitle': 'Enable Notifications',
    'settingsNotificationConsentBody': 'Would you like to receive push notifications?\nYou will be notified about multiplayer scene updates, etc.',
    'settingsNotificationRevokeTitle': 'Disable Notifications',
    'settingsNotificationRevokeBody': 'Would you like to disable push notifications?\nYou will no longer receive notifications.',
    'authNotificationConsentLabel': '(Optional) I agree to receive push notifications.',
    'notificationPanelTitle': 'Notifications',
    'notificationPanelEmpty': 'No notifications.',
    'settingsThemeSection': 'Theme',
    'settingsThemeLabel': 'Display mode',
    'settingsThemeLight': 'Light',
    'settingsThemeDark': 'Dark',
    'settingsThemeSystem': 'System',
    // Structured API error codes
    'error_ACCESS_DENIED': 'You do not have access permission.',
    'error_ACCOUNT_SUSPENDED': 'This account has been permanently suspended.',
    'error_ACCOUNT_SUSPENDED_MULTIPLAYER': 'This account is permanently suspended and cannot use multiplayer.',
    'error_ADULT_VERIFICATION_REQUIRED': 'Adult verification is required.',
    'error_ADULT_VERIFICATION_UNAVAILABLE': 'Adult verification is not available yet. Please try again later.',
    'error_ADULT_VERIFICATION_UNDERAGE': 'You must be 19 or older to use this.',
    'error_VERIFICATION_ALREADY_USED': 'This verification was already used. Please verify again.',
    'error_AGE_RESTRICTION': 'Users under 14 cannot sign up.',
    'error_ALREADY_JOINED_SESSION': 'You are already in this session.',
    'error_AUTH_METHOD_MISMATCH': 'Verification method mismatch.',
    'error_CANNOT_JOIN_SINGLE_SESSION': 'Cannot join a single-play session.',
    'error_CANNOT_REPORT_SELF': 'You cannot report yourself.',
    'error_CASHOUT_BELOW_MINIMUM': 'Minimum cashout amount: {min_cash} cash',
    'error_CASHOUT_INSUFFICIENT_CASH': 'Not enough cashable cash. Balance: {balance} cash',
    'error_CASH_DEDUCTION_FAILED': 'Cash deduction failed: {reason}',
    'error_CASH_RATE_NOT_AVAILABLE': 'Cash exchange rate information is not yet available. Please check again tomorrow.',
    'error_CHARACTER_NOT_FOUND': 'Character not found.',
    'error_CONTENT_ID_MISSING': 'content_id is missing.',
    'error_CONTENT_NOT_FOUND': 'Content not found.',
    'error_CONTENT_SUITABILITY_CHECK_FAILED': 'Content suitability check failed: adult-only content was found in a work registered as non-adult.',
    'error_COPYRIGHT_HOLD_ACTIVE': 'Publishing is on hold over a possible copyright issue. It will be released after review.',
    'error_CREATOR_GRADE_REQUIRED': 'Only Creator grade or above can publish publicly.',
    'error_DAILY_USAGE_LIMIT_EXCEEDED': 'Daily usage limit ({limit} uses) exceeded. Please try again tomorrow.',
    'error_EVAL_SCORE_INSUFFICIENT': 'Evaluation score too low (current {score}, minimum {min_score} required)',
    'error_EXTRACTION_ALREADY_IN_PROGRESS': 'Detailed extraction is already in progress.',
    'error_FIRST_SCENE_NOT_READY': 'The first scene is not ready yet.',
    'error_FULL_BODY_IMAGE_REQUIRED': 'A full-body image is required to generate a close-up image.',
    'error_GAME_NOT_STARTED_HOST_MUST_READY': 'The game has not started yet. The host must start the game.',
    'error_GEM_REFILL_NOT_YET_AVAILABLE': "It's not yet time for gem replenishment.",
    'error_HOST_ONLY_CAN_START': 'Only the host can start the game.',
    'error_CONTENT_MODERATION_BLOCKED': 'Blocked because inappropriate content was detected.',
    'error_MODERATION_UNAVAILABLE': 'Content review is temporarily unavailable. Please try again later.',
    'error_INSUFFICIENT_CASH': 'Not enough cash. Balance: {balance} cash, required: {required} cash',
    'error_INSUFFICIENT_COINS': 'Not enough coins.',
    'error_INSUFFICIENT_GEMS': 'Not enough gems. ({required} gems required)',
    'error_INVALID_EMAIL_FORMAT': 'Invalid email format.',
    'error_ITEM_ALREADY_OWNED': 'You already own this item.',
    'error_ITEM_NOT_FOR_SALE': 'This item is not currently for sale.',
    'error_ITEM_NOT_FOUND': 'Item not found.',
    'error_LANGUAGE_SETTING_REQUIRED': 'No language setting to change.',
    'error_MEDIA_CHARACTER_ID_MISSING': 'This media has no character_id.',
    'error_MEDIA_NOT_FOUND': 'Media not found.',
    'error_MIN_PLAYERS_REQUIRED': 'At least {min_players} players are required to start the game.',
    'error_NAME_REQUIRED': 'Please enter a name.',
    'error_NAME_SELECTION_SINGLE_ONLY': 'Name selection is only available in single-play sessions.',
    'error_NICKNAME_ALREADY_TAKEN': 'This nickname is already taken.',
    'error_NICKNAME_CHANGE_COOLDOWN': 'Nickname can only be changed once every 30 days. (Available again in {days_left} days)',
    'error_NICKNAME_LENGTH_INVALID': 'Nickname must be between {min_length} and {max_length} characters.',
    'error_NICKNAME_SAME_AS_CURRENT': 'This is the same as your current nickname.',
    'error_NOT_MULTI_SESSION': 'This is not a multiplayer session.',
    'error_PHONE_NUMBER_ALREADY_USED': 'This phone number is already in use.',
    'error_PHONE_NUMBER_MISSING': 'No phone number information.',
    'error_PLAYABLE_CHARACTERS_INSUFFICIENT': 'The number of playable characters ({playable_count}) is fewer than the number of participants ({max_players}).',
    'error_PROTAGONIST_NOT_DESIGNATED': 'No protagonist has been designated.',
    'error_PRO_CREATOR_ONLY': 'Only PRO creators can use this.',
    'error_PRO_SUBSCRIBER_ONLY_GEMS': 'Only Pro subscribers can receive gems.',
    'error_RATING_NOT_ENABLED': 'This content does not have ratings enabled.',
    'error_REPORT_RESTRICTED_MULTIPLAYER': 'Multiplayer access has been restricted due to accumulated reports. Lifted at: {until}',
    'error_REPORT_ROOM_PARTICIPANTS_ONLY': 'Only participants of this room can report.',
    'error_REPORT_TARGET_NOT_IN_ROOM': 'The reported user is not in this room.',
    'error_SERVER_DAILY_BUDGET_EXCEEDED': 'The server daily budget ({budget_krw} KRW) has been exceeded. Please try again tomorrow.',
    'error_SESSION_ALREADY_STARTED': 'This session has already started.',
    'error_SESSION_FULL': 'The session is full ({max_players} players).',
    'error_SUBSCRIPTION_EXPIRED': 'Subscription has expired.',
    'error_SUPPORT_CATEGORY_REQUIRED': 'Please select a category.',
    'error_SUPPORT_CONTENT_TOO_SHORT': 'Please enter at least {min_length} characters.',
    'error_TOO_MANY_REQUESTS': 'Too many requests. Please try again shortly.',
    'error_TTS_SYNTHESIS_FAILED': 'TTS synthesis failed.',
    'error_UNKNOWN_TARGET': 'Unknown target: {target}',
    'error_UNSUPPORTED_AUTH_METHOD': 'Unsupported verification method.',
    'error_UNSUPPORTED_MEDIA_TYPE': 'Unsupported media type: {media_type}',
    'error_USER_NOT_FOUND': 'User not found.',
    'error_VERIFICATION_ATTEMPTS_EXCEEDED': 'Too many attempts. Please request a new code.',
    'error_VERIFICATION_CODE_EXPIRED': 'The verification code has expired. Please request a new one.',
    'error_VERIFICATION_CODE_INVALID': 'The verification code is incorrect.',
    'error_VERIFICATION_NOT_COMPLETE': 'Verification is not complete.',
    'error_VERIFICATION_REQUEST_NOT_FOUND': 'Verification request not found.',
    'error_VERIFICATION_REQUEST_NOT_YOURS': 'This is not your verification request.',
    // Multiplayer party/room error codes
    'error_ALREADY_IN_A_PARTY': 'You are already in a party.',
    'error_ALREADY_IN_THIS_PARTY': 'You are already in this party.',
    'error_CANNOT_TOGGLE_SOLO_STATUS': 'Cannot toggle solo mode in the current status.',
    'error_CHARACTER_ALREADY_SELECTED': 'This character has already been selected by another party member.',
    'error_CHARACTER_SELECTION_AUTOMATIC': 'Characters are assigned automatically in this room.',
    'error_CONTENT_DATA_NOT_FOUND': 'Content data not found.',
    'error_CONTENT_HIDDEN': 'This content has been hidden.',
    'error_GAME_ALREADY_STARTED': 'The game has already started.',
    'error_GAME_NOT_ACTIVE': 'The game is not active.',
    'error_HOST_ONLY_CAN_END_GAME': 'Only the host can end the game.',
    'error_HOST_ONLY_CAN_REMOVE_MEMBERS': 'Only the host can remove members.',
    'error_HOST_ONLY_CAN_RENAME_ROOM': 'Only the host can rename the room.',
    'error_INSUFFICIENT_COIN_BALANCE': 'Not enough coins.',
    'error_KICK_LOBBY_ONLY': 'Kicking is only available in the lobby.',
    'error_NOT_ALL_PLAYERS_READY': 'Not all players are ready yet.',
    'error_NOT_ELIGIBLE_TO_VOTE': 'You are not eligible to vote.',
    'error_NOT_IN_THIS_PARTY': 'You are not in this party.',
    'error_NOT_IN_THIS_ROOM': 'You are not in this room.',
    'error_PARTY_CHANGE_NOT_ALLOWED_DURING_GAME': 'Party changes are not allowed while the game is in progress.',
    'error_PARTY_CHANGE_NOT_ALLOWED_IN_ROOM': 'Party changes are not allowed in this room.',
    'error_PARTY_FULL': 'The party is full.',
    'error_PARTY_LEADER_ONLY_CAN_PROPOSE_VOTE': 'Only the party leader can propose an expel vote.',
    'error_PARTY_LEADER_ONLY_CAN_RENAME': 'Only the party leader can rename the party.',
    'error_PARTY_NOT_FOUND': 'Party not found.',
    'error_ROOM_FULL': 'The room is full.',
    'error_ROOM_NOT_ACCEPTING_PLAYERS': 'This room is not accepting players right now.',
    'error_ROOM_NOT_FOUND': 'Room not found.',
    'error_SOLO_ACTION_NOT_ALLOWED': 'Solo mode is not allowed for this content.',
    'error_TARGET_NOT_IN_PARTY': 'The target is not in this party.',
    'error_VOTE_ALREADY_IN_PROGRESS': 'A vote for this target is already in progress.',
    'error_VOTE_ALREADY_RESOLVED': 'This vote has already been resolved.',
    'error_VOTE_NOT_FOUND': 'Vote not found.',
    // Additional error codes (full backend sweep)
    'error_AD_WATCH_LIMIT_REACHED': "You've reached today's ad-watch limit ({limit}).",
    'error_ALREADY_RATED_CONTENT': 'You have already rated this content.',
    'error_ALREADY_WITHDRAWN': 'This account has already been withdrawn.',
    'error_CANNOT_MERGE_CHARACTER_WITH_ITSELF': 'Cannot merge a character with itself.',
    'error_CHARACTER_ID_REQUIRED': 'Please select a character.',
    'error_CHOICE_NOT_FOUND': 'Choice not found.',
    'error_CONTENT_SLOT_LIMIT_REACHED': 'Content slot limit reached ({limit}). Delete an existing work first.',
    'error_CONTEXT_TOO_LONG': 'Content is too long. (max {max_length} characters)',
    'error_DAILY_COIN_ALREADY_CLAIMED': "You've already claimed today's daily coin.",
    'error_DUPLICATE_ORDER': 'This order has already been processed.',
    'error_EPISODE_NOT_FOUND': 'Episode not found.',
    'error_FIRST_CONTENT_REWARD_ALREADY_CLAIMED': "You've already claimed the first-content reward.",
    'error_GENERATION_FAILED': 'Generation failed. Please try again shortly.',
    'error_INSUFFICIENT_CASH_BALANCE': 'Not enough cash.',
    'error_INSUFFICIENT_GEM_BALANCE': 'Not enough gems.',
    'error_INVALID_CHANNEL': 'Invalid channel.',
    'error_INVALID_LANGUAGE_CODE': 'Unsupported language code: {language}',
    'error_INVALID_NAME_CHOICE': 'Invalid name choice: {name_choice}',
    'error_INVALID_RECEIPT': 'Invalid purchase receipt.',
    'error_INVALID_STATUS': 'Invalid status.',
    'error_NOT_ELIGIBLE_FIRST_ACCOUNT_REWARD': 'This reward is only for the first account per device/phone.',
    'error_NOT_SINGLE_SESSION': 'This is not a single-play session.',
    'error_NOT_YOUR_SESSION': 'This is not your session.',
    'error_NO_WITHDRAW_REQUEST': 'No withdrawal request found.',
    'error_PHONE_VERIFY_REWARD_ALREADY_CLAIMED': "You've already claimed the phone verification reward.",
    'error_PROVIDER_NOT_CONFIGURED': 'This feature is currently unavailable. Please try again later.',
    'error_SCENE_DATA_EMPTY': 'Scene data is empty.',
    'error_SESSION_NOT_FOUND': 'Session not found.',
    'error_SESSION_SLOTS_FULL': 'Session slots are full ({limit}).',
    'error_TARGET_NOT_IN_ROOM': 'The target is not in this room.',
    'error_TOO_MANY_CHARACTERS': 'Too many characters. (max {max_characters})',
    'error_TOO_MANY_EVENTS': 'Too many events. (max {max_events})',
    'error_UNKNOWN_PRODUCT': 'Unknown product: {product_id}',
    'error_UNKNOWN_STORE': 'Unknown store: {store}',
    'error_VIRAL_REWARD_ALREADY_GRANTED': 'This content has already received the viral reward.',
    'error_WITHDRAWN_USER': 'This user has already withdrawn.',
    'error_WITHDRAW_ALREADY_REQUESTED': 'Withdrawal has already been requested.',
    'error_WITHDRAW_HOLD_EXPIRED': 'The withdrawal hold period has expired.',
    'error_WITHDRAW_HOLD_NOT_EXPIRED': 'The withdrawal hold period has not ended yet.',
    // ── Added: multilingual audit follow-up ──
    'noticeListTitle': 'Notice List',
    'noticeLoadError': 'Failed to load notices.',
    'noticeEmpty': 'No notices.',
    'noticeImportantBadge': 'Important',
    'noticeTitle': 'Notices',
    'noticeImportantNotice': 'Important Notice',
    'noticeNoMorePosts': 'No more posts',
    'privacyPolicyTitle': 'Privacy Policy',
    'privacyFallbackText': 'Liv-ay values and protects your personal information. For details, please see our official website (https://cho-fam.web.app/liv-ay/en/privacy.html).',
    'volumeSettingsTitle': 'Volume Settings',
    'volumeBgmSubtitle': 'Background music volume',
    'volumeSfxLabel': 'SFX',
    'volumeSfxSubtitle': 'SFX volume',
    'multiSubmittedCount': '{submitted}/{total} submitted',
    'notifJustNow': 'Just now',
    'notifMinutesAgo': '{minutes}m',
    'notifHoursAgo': '{hours}h',
    'notifDaysAgo': '{days}d',
    'ratingSubmitSuccess': 'Your rating has been submitted. Thank you!',
    'ratingAlreadyRated': 'You have already rated this content.',
    'ratingSubmitError': 'An error occurred while submitting your rating.',
    'ratingUnknownError': 'An unknown error occurred.',
    'voteExpelTitle': 'Expel Vote',
    'voteJoinRequestTitle': 'Party Join Request',
    'voteExpelMessage': 'Expel {uid}... from the party?',
    'voteJoinMessage': 'Approve {uid}... to join the party?',
    'voteCompletedLabel': 'Vote complete: {response}',
    'voteReject': 'Reject',
    'voteAgree': 'Agree',
    'voteAbstain': 'Abstain',
    'votePending': 'Pending',
    'mediaAvailability24h': 'Available for download and viewing within 24 hours of creation',
    'mediaPartyShare': 'Share with Party',
    'mediaDownloadButton': 'Download',
    'creatorStatusWithScore': '{status} • Score {score}',
    'charCountMinimum': '{minimum}+ characters',
    'seeMore': 'See More',
    'error_NETWORK_UNAVAILABLE': 'Cannot connect to the server.',
    'error_CONNECTION_TIMEOUT': 'Connection timed out.',
    'error_GENERIC_SERVER_ERROR': 'Server error',
    'error_INSUFFICIENT_GEM': 'Not enough gems.',
    'error_DAILY_EXTRACT_LIMIT_EXCEEDED': 'You have exceeded today\'s extraction limit.',
    'error_EXTRACT_PERMISSION_DENIED': 'You do not have permission.',
    'error_EXTRACT_FAILED': 'Extraction failed.',
    'adErrorDisabled': 'Your ad-free pass is currently active.',
    'adErrorWebUnsupported': 'Watching ads is not supported on the web. Please use the mobile app.',
    'adErrorNotReady': 'The ad is not ready yet. Please try again in a moment.',
    'adErrorPlayback': 'An error occurred while playing the ad.',
    'adErrorDailyLimitExceeded': 'You have exceeded today\'s ad viewing limit (3 times).',
    'purchaseStreamError': 'A purchase stream error occurred.',
    'purchaseStoreUnavailable': 'Store purchases are not available in this environment.',
    'purchaseProductNotFound': 'Product not found: {productId}',
    'purchaseStoreConnectFailed': 'Could not connect to the store.',
    'purchaseFailed': 'Purchase failed. Please try again.',
    'purchaseProSubscriptionActivated': 'Your Pro subscription has been activated!',
    'purchaseGemCharged': '💎 Gems have been charged! (Balance: {balance} gems)',
    'purchaseVerificationFailed': 'Purchase verification failed. Please keep your receipt.',
    'storeGemCount': '{count} Gems',
    'storeCashCost': '{cost} Cash',
    'linkedPhoneRewardGranted': 'You received 5 gems! Balance: {balance}',
    'linkedPhoneVerifyErrorDuplicate': 'This number cannot be verified. Please use a different number.',
    'linkedPhoneVerifyErrorGeneric': 'Please try phone verification again.',
    'authVerificationFailed': 'Verification failed: {message}',
    'authVerificationRequestFailed': 'The verification request failed.',
    'authInvalidVerificationCode': 'The verification code is incorrect.',
    'authCredentialAlreadyLinked': 'This number is already linked to another account.',
    'authErrorWithMessage': 'Error: {message}',
    'authVerifyButton': 'Verify',
    'authSendCodeButton': 'Get Verification Code',
    'authDefaultNickname': 'Newbie',
    'authSignupServerError': 'A server error occurred during sign-up.',
    'authDefaultUserName': 'User',
    'authGoogleError': 'Google error: {message}',
    'authSignInFailed': 'Sign-in failed: {message}',
    'authAppleError': 'Apple sign-in error: {message}',
    'authAppleSignInFailed': 'Apple sign-in failed: {message}',
    'authTermsAgreementTemplate': 'I agree to Liv-ay\'s {terms} and {privacy}. (Required)',
    'authTermsLabel': 'Terms of Service',
    'profileCategoryPrefTitle': 'Preferred Category',
    'profileCategoryAll': 'No Preference',
    'profileCategoryFemale': 'Female-oriented',
    'profileCategoryMale': 'Male-oriented',
    'profilePlayModeTitle': 'Play Mode',
    'profilePlayModeAll': 'All',
    'profilePlayModeSingle': 'Single',
    'profilePlayModeMulti': 'Multi',
    'profileChangePasswordTitle': 'Change Password',
    'profileChangePasswordFillAll': 'Please fill in all fields.',
    'profileChangePasswordTooShort': 'Your new password must be at least 6 characters.',
    'profileChangePasswordConfirmMismatch': 'The new password and confirmation do not match.',
    'profileChangePasswordSuccess': 'Your password has been changed successfully.',
    'profileChangePasswordUserNotFound': 'User information not found.',
    'profileChangePasswordWrongCurrent': 'Your current password is incorrect.',
    'profileChangePasswordTooWeak': 'Your new password is too weak.',
    'profileChangePasswordFailed': 'Failed to change password: {message}',
    'profileChangePasswordRetry': 'An error occurred. Please try again.',
    'profileChangePasswordCurrentLabel': 'Current Password',
    'profileChangePasswordCurrentHint': 'Please enter your current password.',
    'profileChangePasswordNewLabel': 'New Password',
    'profileChangePasswordNewHint': 'Please enter your new password.',
    'profileChangePasswordConfirmLabel': 'Confirm New Password',
    'profileChangePasswordConfirmHint': 'Please re-enter your new password.',
    'profileChangePasswordSubmit': 'Change',
    'profileSavePreferenceFailed': 'Failed to save settings.',
    'durationHoursLabel': '{hours}h',
    'durationMinutesLabel': '{minutes}m',
    'multiLobbyRoomAppbarTitle': 'Multiplayer Room',
    'multiLobbyRoomNameHintOptional': 'Room name (optional)',
    'multiLobbyAvailableRooms': 'Available Rooms',
    'multiLobbyNoWaitingRooms': 'No rooms waiting.',
    'multiLobbyPlayersCount': '{players} / {max}',
    'multiLobbyJoinFailed': 'Failed to join',
    'multiLobbyFull': 'Full',
    'multiLobbySetRoomName': 'Set Room Name',
    'multiLobbyReadyComplete': 'Ready',
    'multiLobbyReady': 'Ready Up',
    'multiLobbyRoomNameTitle': 'Room Name',
    'multiLobbyRoomNameInputHint': 'Enter room name',
    'searchAppbarTitle': 'Search',
    'searchHint': 'Search by title or keyword...',
    'searchTrendingQueries': 'Trending Searches',
    'searchTrendingAuthors': 'Trending Authors',
    'searchRecentSearches': 'Recent Searches',
    'searchClearAll': 'Clear All',
    'searchNoData': 'No data',
    'searchError': 'An error occurred while searching.',
    'searchNoResults': 'No search results.',
    // ── Added: multilingual audit follow-up batch 2 ──
    'dashCashRateLoadError': 'Unable to load the cash exchange rate.',
    'dashCashRateTitle': 'Cash Exchange Rate',
    'dashCashRateDate': 'As of: {date}',
    'dashCashRateGemUnit': 'Gem',
    'dashCashUnit': 'FAM',
    'unitFam': 'FAM',
    'unitChoFam': 'CHO-FAM',
    'dashFamUsageHint': 'FAM can be exchanged for gems and coins in the store.',
    'dashCashRateRevenueRate': 'Revenue Rate',
    'dashCashRateExpectedRoyalty': 'Expected Royalty',
    'dashCashRateFootnote': '* This is the estimated amount attributed to the creator per gem consumed.\\n* Updated daily at midnight.',
    'gameplayDebugSheetError': 'Debug sheet error: {message}',
    'gameplayVolumeZero': 'Volume is 0',
    'multiGameplaySharedToParty': 'Shared with the party.',
    'multiGameplayShareFailed': 'Failed to share with the party.',
    'multiGameplayTurnCount': 'Turn {count}',
    'multiGameplayRealtimeMode': 'Real-time Mode',
    'multiGameplayTurnBasedMode': 'Turn-based Mode',
    'multiGameplaySceneGenerationFailed': 'Failed to generate the scene.',
    'multiGameplayResubmitAction': 'Please resubmit your action.',
    'multiGameplayExpelVote': 'Expel Vote',
    'multiGameplayJoinRequest': 'Join Request',
    'multiGameplayApproved': 'Approved',
    'multiGameplayRejected': 'Rejected',
    'partyChatTabLabel': 'Party Chat',
    'partyChatLoadOlderMessages': 'Load older messages',
    'partyChatNoOtherPlayers': 'There are no other players in this room.',
    'partyChatPartyLabelWithNick': '({nick}\'s Party)',
    'partyChatPartyLabel': '(Party)',
    'partyChatMyMedia': 'My Media',
    'partyChatNoGeneratedMedia': 'No media generated yet.',
    'partyChatNoSharedMedia': 'No media shared yet.',
    'partyChatMessageHint': 'Enter a message...',
    // ── Added: multilingual audit follow-up batch 3 ──
    'eventPriorityUrgent': 'Urgent',
    'eventPriorityMain': 'Main',
    'eventPrioritySub': 'Sub',
    'eventPriorityDaily': 'Daily',
    'eventStageNone': 'Not Started',
    'eventStageIntro': 'Intro',
    'eventStageDevelop': 'Development',
    'eventStageCrisis': 'Crisis',
    'eventStageClimax': 'Climax',
    'eventStageConclusion': 'Conclusion',
    'eventStageEnd': 'End',
    'ugcStatStamina': 'Stamina',
    'ugcStatReason': 'Reason',
    'ugcStatWill': 'Will',
    'ugcStatInjury': 'Injury',
    'ugcStatStress': 'Stress',
    'ugcStatFatigue': 'Fatigue',
    'ugcTriggerRelationAffection': 'Affection',
    'ugcTriggerRelationHostility': 'Hostility',
    'ugcTriggerRelationTrust': 'Trust',
    'ugcTriggerRelationFear': 'Fear',
    'ugcCharUnnamed': '(Unnamed)',
    'ugcCharCloseupModTitle': 'Change Closeup Image',
    'ugcCharCloseupModQuestion': 'Load this character\'s closeup image from your library?',
    'ugcCharCloseupModButton': 'Change',
    'ugcDeleteTitleConfirm': 'Delete {name}\'s title \'{title}\'?',
    'ugcCharDefaultName': 'Character {index}',
    'ugcCharProtagonistLabel': 'Protagonist',
    'ugcEvalNsfwLabel': 'NSFW Status',
    'ugcEvalNsfwNormal': 'General',
    'ugcEvalCopyrightLabel': 'Copyright Review',
    'ugcEvalCopyrightClear': 'No issues',
    'ugcEvalCopyrightFlagged': 'Possible violation',
    'ugcEvalNsfwBlockedWarning': 'This was classified as NSFW content, but your NSFW setting is off, so it cannot be registered.\\nPlease check the content\'s NSFW setting.',
    // ── Added: BGM composer follow-up ──
    'ugcFreeExtractLimit': 'Free extraction for 5,000 characters or less',
    'ugcBgmAiGenerated': 'AI-Generated BGM',
    'ugcBgmPlanGenerationFailed': 'Failed to generate the music plan: {message}',
    'ugcBgmInsufficientGem': 'Not enough gems. (Cost: 2 gems)',
    'ugcBgmCompositionFailed': 'Failed to compose the BGM: {message}',
    'ugcBgmMainThemeLabel': 'Main Theme BGM',
    'ugcBgmComposerTitle': 'AI BGM Composer',
    'ugcBgmPlanningInProgress': 'The AI is analyzing your work\'s context\\nand drafting a BGM plan...',
    'ugcBgmComposingInProgress': 'The AI is composing the music...\\n(Takes up to 3 minutes, elapsed: {seconds}s)',
    'ugcBgmComposingDetail': 'Composing the melody, making the beat, and mixing instruments in real time.',
    'ugcBgmGenerationComplete': 'AI BGM generation complete!',
    'ugcBgmPlanSongTitle': 'Song Title',
    'ugcBgmPlanGenre': 'Genre',
    'ugcBgmPlanStyle': 'Style',
    'ugcBgmPlanMood': 'Mood',
    'ugcBgmPlanSongStructure': 'Song Structure',
    'ugcBgmStopButton': 'Stop',
    'ugcBgmListenButton': 'Listen to Generated Music',
    'ugcBgmReplanButton': 'Re-plan',
    'ugcBgmComposeButton': 'Compose BGM (2 Gems)',
    'ugcBgmPreviewTitle': 'BGM Preview',
    'ugcBgmSaveRequiredError': 'Failed to save your work. Please save it first.',
    'ugcBgmCharacterIdNotFound': 'Character ID not found. Please try again.',
    // ── Added: game debug panel follow-up ──
    'gameDebugTempCharSuffix': '{hint} (temp)',
    'gameDebugOutcomeLine': 'Result: {outcome}',
    'gameDebugTimeArrowLine': 'Time→ {time}',
    'gameDebugPlaceArrowLine': 'Place→ {place}',
    'gameDebugParenLine': '{label}({content})',
    'gameDebugEmotionLabel': 'Emotion',
    'gameDebugEnergyLabel': 'Energy',
    'gameDebugImpairmentLabel': 'Impairment',
    'gameDebugLocationArrowLine': 'Location→{location}',
    'gameDebugOutfitLine': 'Outfit:{outfit}',
    'gameDebugHairLine': 'Hair:{hair}',
    'gameDebugAppearanceLabel': 'Appearance',
    'gameDebugSecretLine': 'Secret:{secret}',
    'gameDebugNoChangeCompact': 'No change',
    'gameDebugEventActivatedLine': 'Events activated: {events}',
    'gameDebugNoChanges': 'No changes',
    'gameDebugNoStageChanges': 'No stage changes',
    'gameDebugStageTransition': '{event}: Stage {prev} → Stage {curr}',
    'gameDebugReferencedSceneSection': 'Referenced Scene',
    'gameDebugSceneIdLine': 'Scene ID: {id}',
    'gameDebugScenePositionLine': 'Location: {pct}%',
    'gameDebugPromptCharsSection': 'Prompt Characters',
    'gameDebugNoActiveEvents': 'No active events',
    'gameDebugSimilarityLine': 'Similarity:{value}',
    'gameDebugNoStateChanges': 'No state changes',
    'gameDebugLocationLabel': 'Location',
    'gameDebugRelationshipsSection': 'Character Relationships',
    'gameDebugNoRelationshipChanges': 'No relationship changes',
    'gameDebugBgmNone': '🎵 BGM: None',
    'gameDebugBgmLine': '🎵 BGM: [{trackType}] {url} ({action})',
    'gameDebugSfxLine': '🔊 SFX: {sfx}',
    'gameDebugTtsNone': '🗣 TTS: None',
    'gameDebugTtsDefault': '🗣 TTS: {charId} (default)',
    'gameDebugRawStateChangesSection': 'State Changes (raw)',
    'gameDebugStageChangesSection': 'Stage Changes',
    'gameDebugTimeLine': 'Time: {value}',
    'gameDebugPlaceLine': 'Place: {value}',
    // ── Added: match-rate description (frontend) ──
    'gameMatchRateExcellent': 'You recreated the original almost perfectly! Your storytelling instincts are amazing.',
    'gameMatchRateGreat': 'Your story followed the original quite closely! You have a great sense of storytelling.',
    'gameMatchRateHalf': 'Your story matched the original about halfway. You\'ve created a story of your own.',
    'gameMatchRateDifferent': 'Your story diverged a lot from the original. You created a completely new story!',
  };
  static const Map<String, String> _ja = {
    'model3d_title': 'キャラクター3D',
    'model3d_description': '端末でモデルを描画し、画像・動画AIの参照として保存します。',
    'model3d_jobId': '作業ID',
    'model3d_load': '状態を読み込む',
    'model3d_admin': '管理者：3Dモデル生成',
    'model3d_seed': 'シード',
    'model3d_create': '有料モデル生成を依頼',
    'model3d_paidNotice': 'StudioノードIDではなくコンテンツ・キャラクターIDを入力してください。外部APIの料金が発生します。同じ入力は再利用し、seed変更は新たな有料生成です。',
    'model3d_advance': '生成状態を確認・続行',
    'model3d_foreground': '描画中はアプリを表示してください。バックグラウンドやロックで中止しますが、同じ作業IDで再試行できます。',
    'model3d_render': '端末で8枚描画・保存',
    'model3d_review': '8枚すべてを元のキャラクターと照合してください。アップロードは形式のみ検証され、自動承認されません。',
    'model3d_apply': 'AI生成の参照として適用',
    'model3d_applied': '参照を適用しました',
    'model3d_stale': '元画像または所有者が変更されたため適用できません。',
    'model3d_progress': '処理中',
    'model3d_status_pending': '受付待ち',
    'model3d_status_submitting': '受付中',
    'model3d_status_generating': '外部APIでモデル生成中',
    'model3d_status_rendering': 'モデル準備中',
    'model3d_status_awaiting_client_render': '端末描画の準備完了',
    'model3d_status_ready': '確認可能',
    'model3d_status_failed': '生成失敗',
    'model3d_status_render_failed': '描画失敗',
    'model3d_status_stale': '元画像変更',
    'model3d_status_submission_unknown': '受付不明：管理者による復旧が必要',
    'model3d_status_deleting': '削除中',
    'model3d_status_deleted': '削除済み',
    'model3d_view_front': '正面候補',
    'model3d_view_left': '左側候補',
    'model3d_view_back': '背面候補',
    'model3d_view_right': '右側候補',
    'model3d_view_front_closeup': '正面の上半身',
    'model3d_view_left_closeup': '左側の上半身',
    'model3d_view_back_closeup': '背面の上半身',
    'model3d_view_right_closeup': '右側の上半身',
    'model3d_error_MODEL3D_TAB_HIDDEN': 'タブが非表示のため中止しました。表示して再実行してください。',
    'model3d_error_MODEL3D_API_NOT_CONFIGURED': 'メディアAPIのURLが未設定です。',
    'model3d_error_MODEL3D_DISABLED': 'サーバーの3D機能はまだ無効です。',
    'model3d_error_ACCESS_DENIED': '権限がありません。生成は管理者、確認・適用は作者か管理者のみ可能です。',
    'model3d_error_MODEL3D_RENDER_PROFILE_MISMATCH': '描画仕様が異なります。画面とサーバーのバージョンを確認してください。',
    'model3d_error_MODEL3D_CONTEXT_LOST': 'GPU接続が失われました。他のGPU処理を閉じて再試行してください。',
    'model3d_error_MODEL3D_IN_PROGRESS': '同じ作業を処理中です。しばらくして状態を再読込してください。',
    'model3d_unsupported': '端末での描画はAndroid・iOSに対応しています。',
    'model3d_error_MODEL3D_WRONG_CHARACTER': '選択したコンテンツ・キャラクターの作業ではありません。',
    'model3d_error_MODEL3D_INVALID_SEED': 'シードは0〜2147483647の整数にしてください。',
    'model3d_error_MODEL3D_RENDER_FAILED': '描画に失敗しました。アプリを表示して再試行してください。',
    'model3d_error_MODEL3D_RENDER_CANCELLED': '描画を中止しました。同じ作業IDで再試行してください。',
    // Common
    'cancel': 'キャンセル', 'confirm': 'OK', 'delete': '削除', 'close': '閉じる',
    'homeWorkIntroPlayButton': 'プレイ',
    'reportUserTitle': 'ユーザー通報',
    'reportUserConfirm': "'{name}'を通報しますか？通報した会話内容が保存されます。",
    'supportCenterTitle': 'カスタマーセンター',
    'supportCenterSubtitle': 'お問い合わせ・通報・規約',
    'supportInquiry': 'お問い合わせ',
    'supportReport': '通報',
    'supportTerms': '規約を見る',
    'supportInquiryHint': 'お問い合わせ内容を入力してください。',
    'supportReportHint': '通報内容を入力してください。',
    'supportSubmit': '送信',
    'supportSubmitted': '受け付けました。確認後に対応します。',
    'supportCategoryLabel': '種類を選択',
    'supportCategoryRequired': '種類を選択してください。',
    'inquiryCategoryPayment': '決済/返金',
    'inquiryCategoryBug': 'バグ/エラー',
    'inquiryCategoryAccount': 'アカウント',
    'inquiryCategoryContent': 'コンテンツ',
    'inquiryCategoryOther': 'その他',
    'reportReasonSpam': 'スパム',
    'reportReasonHate': 'ヘイト発言',
    'reportReasonAdult': 'アダルトコンテンツ',
    'reportReasonCopyright': '著作権侵害',
    'reportReasonPrivacy': '個人情報の露出',
    'reportReasonOther': 'その他',
    'termsTitle': '利用規約・プライバシーポリシー',
    'save': '保存', 'retry': '再試行', 'none': 'なし', 'later': '後で',
    'complete': '完了', 'allowed': '許可', 'denied': '拒否',
    'possible': '可能', 'impossible': '不可',
    'public': '公開', 'private': '非公開',
    'moderationBlockedTitle': '審査によりブロックされました',
    'moderationBlockedDesc': '以下の理由で内容がブロックされました。内容を修正して再度お試しください。',
    'moderationCategoryProfanity': '暴言',
    'moderationCategoryPersonalInfo': '個人情報',
    'moderationCategoryCopyright': '著作権',
    'moderationCategorySexual': '成人向けコンテンツ',
    'moderationCategoryViolence': '暴力性',
    'moderationCategoryPolitics': '政治',
    'moderationCategoryHate': 'ヘイト表現',
    'moderationCategorySelfHarm': '自傷・自殺',
    'moderationCategoryCrime': '犯罪助長',
    // AppBar
    'mediaLibraryTooltip': 'メディアライブラリ',
    // Home
    'homeAppbarTitle': '今すぐプレイ',
    'homeJoinSessionTooltip': 'マルチセッションに参加',
    'homeSearchPlaceholder': 'コンテンツを検索...',
    'homeMultiSessionStartFailed': 'マルチセッションの作成に失敗しました。',
    'homeMultiSessionJoinTitle': 'マルチセッションに参加',
    'homeSessionIdHint': 'セッションIDを入力',
    'homeJoinButton': '参加',
    'homeMultiSessionJoinFailed': 'セッションへの参加に失敗しました。',
    'homeGameStartFailed': 'ゲームの開始に失敗しました。再試行してください。',
    'homeInitialLoading': 'ホーム画面を読み込んでいます...',
    'gameFirstSceneLoading': 'LIV-AYが最初のシーンを準備しています...',
    'gameResumeLoading': 'LIV-AYが記憶を取り戻しています...',
    'homeNameChoiceTitle': '名前を選択',
    'homeNameChoiceNickname': 'ニックネーム',
    'homeNameChoiceCharacter': 'キャラクターの名前',
    'homeNameChoiceCustom': '直接入力',
    'homeNameChoiceCustomHint': '名前を入力',
    'homeNameChoiceCustomGemNotice': '宝石1個消費',
    'homeNameChoiceGemInsufficient': '宝石が不足しています。デフォルトの名前で開始します。',
    'homeGameSessionsLoadFailed': 'ゲームリストの読み込みに失敗しました。',
    'homeGameSlotFullTitle': 'ゲームスロットが満杯',
    'homeGameSlotFullContent': '削除するゲームを選択してください。',
    'homeGameSlotLabel': 'スロット',
    'homeGameDeleteTitle': 'ゲームを削除',
    'homeGameDeleteConfirm': '「{title}」を削除しますか？\nすべての進行が消えます。',
    'homeGameDeleteFailed': '削除に失敗しました。',
    'homeContentPlayAlone': 'ソロプレイ',
    'homeContentPlayMulti': 'マルチプレイ',
    'homeContentPlayMultiSubtitle': 'リアルタイムで最大10人',
    'homeContentReport': '報告',
    'blockContentAction': 'このコンテンツをブロック',
    'blockAuthorAction': 'この作者をブロック',
    'blockUserAction': 'このユーザーをブロック',
    'blockConfirmTitle': 'ブロック',
    'blockContentConfirmDesc': 'ブロックしたコンテンツは一覧に表示されなくなります。続行しますか？',
    'blockUserConfirmDesc': 'ブロックしたユーザーのコンテンツは一覧から隠され、チャットメッセージも非表示になります。続行しますか？',
    'blockSuccessMessage': 'ブロックしました。',
    'blockFailed': 'ブロックに失敗しました。',
    'homeFeaturedTitle': '🏆 今日のおすすめ',
    'homeTrendingTitle': '🔥 トレンド',
    'homeTrendingPlays': ' プレイ',
    'homeRecentSearchesTitle': '最近の検索',
    'homeRecentSearchesClearAll': '全て削除',
    'homePopularKeywordsTab': '人気キーワード',
    'homeAuthorRankingsTab': '作者ランキング',
    'homePopularKeywordsNoData': '人気キーワードデータがありません。',
    'homeAuthorRankingsNoData': '作者ランキングデータがありません。',
    'homeAuthorWorksLabel': '作品',
    'homeResumeSectionTitle': '▶ 続きから',
    'homeEmptySlotLabel': '空きスロット',
    'homeTurnsProgress': 'ターン',
    'homeSearchResultsError': '検索中にエラーが発生しました。',
    'homeSearchResultsEmpty': '結果が見つかりません。',
    'homeDailyRewardTitle': '毎日ログイン報酬',
    'homeDailyRewardButton': '20コインを受け取る',
    'homeDailyRewardSuccess': '20コインを受け取りました！',
    'homeDailyRewardAlreadyClaimed': '本日の報酬は受け取り済みです。',
    'homeDailyRewardClaimed': 'チェック済み',
    'homeMissionBanner': '本日のミッション',
    'missionDailySection': 'デイリーミッション',
    'missionAchievementSection': '達成ミッション',
    'missionAttendance': '出席チェック',
    'missionPlayTurns': '{target}ターンプレイする',
    'missionAdWatch': '広告視聴',
    'missionFirstContent': '初コンテンツを公開する',
    'missionViral90': 'ヒット期待作(90点以上)を達成する',
    'missionPhoneVerify': '電話番号認証',
    'missionTutorialSection': 'チュートリアル',
    'missionFirstSinglePlay': '初めてのシングルプレイ',
    'missionFirstMultiPlay': '初めてのマルチプレイ',
    'missionFirstContentCreate': '初めての作品作成',
    'missionFirstImageGen': '初めての画像生成',
    'missionFirstBgmGen': '初めての音楽生成',
    'missionClaim': '受け取る',
    'missionDone': '完了',
    'missionGo': '移動',
    'homeFirstContentBanner': '最初のコンテンツを公開して100コインを獲得！',
    'home90ScoreBanner': 'ヒット期待作（90点以上）を達成して200コインを獲得！',
    'homeMyWorksSectionTitle': '✏️ 自分の作品',
    'homeFeaturedNoData': 'おすすめコンテンツはまだありません。',
    'homeFeaturedEvalScore': '★ AIスコア:',
    'homeTrendingNoData': '現在トレンドコンテンツはありません。',
    'homeRecentContentsTitle': '新着作品',
    'homeRecentNoData': '最近登録された作品はありません。',
    'homeRecentLoadFailed': '新着作品の読み込みに失敗しました。',
    'homeFeaturedLoadFailed': 'データの読み込みに失敗しました。',
    'homeTrendingLoadFailed': 'トレンドコンテンツの読み込みに失敗しました。',
    'homeDetailsBadge': '詳細',
    'homeUpdateAvailableTitle': 'アップデートのお知らせ',
    'homeUpdateAvailableBody': '新しいバージョンが利用可能です。アップデートしますか?',
    'homeUpdateRequiredBody': 'このバージョンはサポートされていません。続けるにはアップデートが必要です。',
    'homeUpdateLaterButton': '後で',
    'homeUpdateNowButton': 'アップデート',
    // Auth
    'authTagline': 'AIで作るビジュアルノベル',
    'authGoogleButton': 'Googleで続ける',
    'authAppleButton': 'Appleで続ける',
    'authDividerText': 'または',
    'authEmailButton': 'メールでサインイン',
    'authPhoneButton': '電話番号でサインイン',
    'authAutoLoginLabel': '自動ログイン',
    'authAnonymousButton': '🛠 ローカルテスト（匿名）',
    'authTermsText': '登録することで、利用規約とプライバシーポリシーに同意したことになります。',
    'authDuplicateAccountTitle': 'アカウントが既に存在します',
    'authDuplicateAccountContent':
        'このソーシャルアカウント{emailStr}は既に別の方法で登録されています。\n\n元の方法でサインインしてソーシャルアカウントを連携してください。',
    'authDuplicateLinkButton': 'メールでサインイン',
    'authSocialLinked': 'ソーシャルアカウントを連携しました。',
    'authOnboardingTitle': 'アカウント設定',
    'authOnboardingSubtitle': 'マイページからいつでも設定できます。',
    'authOnboardingLater': '後で',
    'authOnboardingPhoneTitle': '電話番号認証',
    'authOnboardingPhoneSubtitle': 'ストア決済に必要',
    'authPhoneFormat': '+81901234567（E.164形式）',
    'authOtpLabel': '6桁の認証コード',
    'authOtpSendButton': 'コードを送信',
    'authOtpConfirmButton': '認証',
    'authOnboardingAdultTitle': '年齢確認',
    'authOnboardingAdultSubtitle': '成人コンテンツに必要',
    'authAdultVerifyTitle': '年齢確認',
    'authAdultVerifyContent': '18歳以上で、成人コンテンツへのアクセスに同意しますか？',
    'authAdultVerifyNo': 'いいえ',
    'authAdultVerifyYes': '同意する',
    'authAdultVerifyFailed': '年齢確認に失敗しました。再試行してください。',
    'authNicknameTitle': 'ようこそ！🎉',
    'authNicknameContent': 'ニックネームを入力してください。',
    'authNicknamePlaceholder': 'ニックネーム（12文字以内）',
    'authNicknameStartButton': '始める',
    'authBirthDateLabel': '生年月日',
    'authBirthDateHint': '生年月日を選択してください',
    'authBirthDateUnder14': '満14歳以上の方のみご登録いただけます。',
    'authBirthDateRequired': '生年月日を入力してください。',
    'authTermsCheckboxLabel': '利用規約とプライバシーポリシーに同意します。',
    'authTermsRequiredError': '利用規約に同意する必要があります。',
    'authAdultVerifyMethodTitle': '年齢確認方法を選択',
    'authAdultVerifyPassButton': '携帯電話本人認証（PASS）',
    'authAdultVerifyCardButton': 'クレジットカード認証',
    'authAdultVerifyConfirmButton': '認証完了を確認',
    'authAdultVerifyPendingSubtitle': '本人認証完了後、下のボタンを押してください。',
    'authEmailLoginTitle': 'メールサインイン',
    'authEmailSignupTitle': 'メール登録',
    'authEmailLabel': 'メール',
    'authPasswordLabel': 'パスワード',
    'authSigninButton': 'サインイン',
    'authSignupButton': '登録',
    'authSwitchToSignup': 'アカウントがない → 登録',
    'authSwitchToSignin': 'アカウントがある → サインイン',
    'authEmailNotFound': 'アカウントが見つかりません。',
    'authWrongPassword': 'メールまたはパスワードが正しくありません。',
    'authEmailAlreadyInUse': 'このメールは既に使用されています。',
    'authInvalidEmail': 'メール形式が正しくありません。',
    'authWeakPassword': 'パスワードは6文字以上必要です。',
    'authTooManyRequests': '試行回数が多すぎます。後でお試しください。',
    'authGenericError': 'エラーが発生しました。',
    'authEmailCodeSent': '{email}に認証コードを送信しました。',
    'authEmailCodeInvalid': '認証コードが正しくありません。',
    'authEmailCodeResend': 'コード再送信',
    'emailSpamCheckNotice': '認証メールが届かない場合は、迷惑メールフォルダもご確認ください。',
    'authPhoneLoginTitle': '電話番号サインイン',
    'authPhoneFormatNote': '国番号を含めてください（例：+81901234567）',
    'authPhoneOtpSent': '{phone}にコードを送信しました。',
    'authPhoneRetry': '番号を再入力',
    'authRegistrationError': '登録中にサーバーエラーが発生しました。',
    'authDefaultUsername': '新規ユーザー',
    'authLinkEmailTitle': 'メールでもログインする',
    'authLinkEmailSubtitle': '{email}にパスワードを設定するとメールでもログインできます。',
    'authLinkEmailSetButton': 'パスワード設定',
    'authPasswordConfirmLabel': 'パスワード確認',
    'authPasswordMismatch': 'パスワードが一致しません。',
    // Profile
    'profileAppbarTitle': 'マイページ',
    'profileMyPageTitle': 'プロフィール',
    'profileMyPageSubtitle': 'プロフィール・年齢確認・アカウント削除',
    'profileLinkedAccountsTitle': '連携アカウント',
    'profileLinkedAccountsSubtitle': 'Google・Apple・メール・電話',
    'profileCreatorStudioTitle': 'PROクリエイタースタジオ',
    'profileCreatorStudioSubtitle': '収益・精算申請',
    'profileCreatorStatusTitle': 'クリエイターステータス:',
    'profileCreatorPromotionCondition': '昇格条件',
    'profileNormalGrade': '一般ユーザー',
    'profileCreatorGrade': 'クリエイター',
    'profileProCreatorGrade': 'PROクリエイター',
    'profileCreatorQualified': 'クリエイター資格達成！自動昇格。',
    'profileUsageTitle': '利用状況',
    'playChapter': '原作 {p}/{c}回',
    'playStartTitle': 'どう始めますか？',
    'playAsCanon': '原作の人物で',
    'playAsOriginal': '自分の人物で',
    'playNameHint': '主人公の名前',
    'playSearchHint': '人物を検索',
    'playStartChapter': '開始時点',
    'playTogether': '一緒に遊ぶ人数',
    'playStartButton': '始める',
    'playFreeActionHint': '自由に行動 (10コイン)',
    'playSend': '送る',
    'playInviteCode': '招待コード',
    'playCodeCopied': '招待コードをコピーしました',
    'playJoinTitle': '一緒に遊ぶ主人公を選んでください',
    'playJoinButton': '参加する',
    'playConflict': '他の人が先に行動しました。もう一度どうぞ',
    'playNotReady': '原作ライブラリをまだ作成中です',
    'playFailed': 'シーンを作れませんでした',
    'playRefresh': '更新',
    'canonCreateTitle': '原文から作る',
    'canonTitleHint': 'タイトル',
    'canonSynopsisHint': '紹介 (任意)',
    'canonTextHint': '原文を貼り付けてください',
    'canonAdult': '成人向けコンテンツ',
    'canonCreateButton': 'ライブラリを作る',
    'canonBuilding': 'ライブラリを作成中です。長さによって数分〜数十分かかります',
    'canonReady': '{chapters}回 · 人物 {characters}人',
    'canonFailed': 'ライブラリを作れませんでした',
    'canonRebuild': '作り直す',
    'canonCards': '人物カード',
    'canonFaction': '所属',
    'canonDescription': '紹介',
    'canonSave': '保存',
    'canonSaved': '保存しました',
    'canonMyWorks': '自分の原作',
    'adminSelfModelTitle': '自前モデルを使う（管理者）',
    'adminSelfModelNotConfigured': 'サーバーに自前モデルが設定されていません',
    'adminSelfModelUnreachable': '自前モデルのPCがオフです。その間は通常のモデルで動きます',
    'adminSelfModelModelMissing': 'PCはオンですが、モデルがまだダウンロードされていません',
    'adminSelfModelReady': '{model} 準備完了。オンにするとゲームAIがこのモデルで動きます',
    'adminSelfModelExtras': '画像 {image} · 音声 {voice}',
    'adminSelfModelStateReady': '準備完了',
    'adminSelfModelStateOff': 'オフ',
    'adminSelfModelStateNotSet': '未設定',
    'profileUsageSubtitle': '1日のAI機能使用量',
    'profileTransactionsTitle': '取引履歴',
    'profileTransactionsSubtitle': 'コイン・ジェム・購入履歴',
    'profileLanguageSettingsTitle': '言語設定',
    'profileLanguageSettingsSubtitle': 'UI言語・AIテキスト言語',
    'profileSettingsSubtitle': '言語・通知・音量',
    // Store
    'storeAppbarTitle': 'ストア',
    'storeGemShopTab': 'ジェムショップ',
    'storeUiSetTab': 'UIセット',
    'storeSfxSetTab': 'SFXセット',
    'storeBgmSetTab': 'BGMセット',
    'storeCharBgmTab': 'キャラクターBGM',
    'storeVoiceConceptTab': 'ボイスコンセプト',
    'storePhoneRequiredTitle': '電話番号認証が必要',
    'storePhoneRequiredContent':
        '決済には電話番号認証が必要です。\nプロフィール > 連携アカウントから認証してください。',
    'storePurchaseConfirmTitle': '購入',
    'storePurchaseGemLabel': '{amount}ジェム',
    'storePurchaseCoinLabel': '{amount}コイン',
    'storePurchaseConfirmContent': '{label}を{cashCost}キャッシュで購入しますか？',
    'storePurchaseButton': '購入',
    'storePurchaseSuccess': '購入完了！',
    'storePurchaseFailed': '購入に失敗しました。',
    'storeAdSectionTitle': '🎥 広告でコイン獲得',
    'storeGemExchangeTitle': '🔄 ジェム → コイン（1ジェム = 50コイン）',
    'storeGemPackagesTitle': '💎 ジェムパッケージ',
    'storeRefundPolicyNotice': '購入後7日以内、未使用時は返金可能（詳細を見る）',
    'storeTestModeNotice': 'テスト決済モードです。実際の請求はなく、テストカードのみ使用可能です。',
    'storeProSubscriptionTitle': '👑 PROサブスクリプション',
    'storeProCashStoreTitle': '💰 PROクリエイターFAMストア',
    'storeProCashStoreSubtitle': 'コンテンツ収益キャッシュでジェム・コインを購入。',
    'storeAdWatchTitle': '広告1本で10コイン',
    'storeAdWatchRemaining': '本日残り{count}回（最大3回/日）',
    'storeAdWatchButton': '広告を見る',
    'storeAdRewardGranted': '🎉 10コイン付与！',
    'storeExchangeGemsOwned': '所持ジェム',
    'storeExchangeGemsHint': '交換するジェム数',
    'storeExchangeGemsSuffix': 'ジェム',
    'storeExchangeButton': '交換',
    'storeExchangeInvalidAmount': '有効なジェム数を入力してください。',
    'storeExchangeSuccess': '交換完了！',
    'storeExchangeFailed': '交換に失敗しました。',
    'storeNoProducts': '利用可能な商品がありません。',
    'storeNoShopItems': '利用可能なアイテムがありません。',
    'storeShopItemOwned': '所持済み',
    'storeProductBestLabel': 'BEST',
    'storeProSubscriptionButton': 'PROに登録',
    'storeProSubscribed': 'PRO有効',
    'storeProSubscribedDetail': '広告削除を含む全特典を享受中',
    'storeProSubscriptionPrice': '¥2,900/月・広告なし＆さらに多くの特典',
    'storeShopItemPurchaseConfirm': '💎 {gemCost}ジェムで購入しますか？',
    // Creator
    'creatorAppbarTitle': '創作スタジオ',
    'creatorNewContentButton': '新規作成',
    'creatorSlotLimitWarning': 'コンテンツスロット{used}/{max}使用中。新規作成にはコンテンツを削除してください。',
    'creatorMyWorksTitle': '自分の作品',
    'creatorNoWorksTitle': 'まだ作品がありません。',
    'creatorNoWorksSubtitle': '最初の作品を作りましょう！',
    'creatorFirstContentBonus': '初回公開で100コイン、スコア90達成で+200コイン獲得。',
    'creatorSlotFullTitle': 'スロット上限に達しました',
    'creatorSlotFullContent': 'スロットが全て埋まっています。\n新規作成にはコンテンツを削除してください。',
    'creatorDuplicateTitle': '複製できません',
    'creatorDuplicateSlotFull': 'スロットが満杯です（{used}/{max}）。\n先にコンテンツを削除してください。',
    'creatorDuplicateSuccess': '「{title}」を複製しました。',
    'creatorDuplicateFailed': '複製に失敗しました。',
    'creatorStatusDraft': '下書き',
    'creatorStatusSaved': '保存済み',
    'creatorStatusRegistered': '登録済み',
    'creatorStatusPublished': '公開中',
    'creatorStatusCheckNeeded': '要確認',
    'creatorStatusEvalScore': 'スコア',
    'creatorStatusExtracting': '抽出中',
    'creatorMenuUnpublish': '非公開にする',
    'creatorMenuPublish': '公開する',
    'creatorMenuCopyLink': 'リンクをコピー',
    'creatorMenuDuplicate': '複製',
    'creatorMenuDelete': '削除',
    'creatorDeleteConfirmTitle': '作品を削除',
    'creatorDeleteConfirmContent': '「{title}」を削除しますか？',
    'creatorDeleteWarning': '⚠️ このコンテンツのカバー・キャラクター画像は再利用できず、保存期間後に自動削除されます。',
    'creatorDeleteSuccess': '削除しました。',
    'creatorDeleteFailed': '削除に失敗しました。',
    'creatorPublishConfirmTitle': '公開',
    'creatorPublishConfirmContent': '「{title}」を公開しますか？',
    'creatorPublishButton': '公開',
    'creatorPublishSuccess': '公開しました。',
    'creatorPublishFailed': '公開に失敗しました。',
    'creatorUnpublishConfirmTitle': '非公開',
    'creatorUnpublishConfirmContent': '「{title}」を非公開にしますか？',
    'creatorUnpublishButton': '非公開にする',
    'creatorUnpublishSuccess': '非公開にしました。',
    'creatorUnpublishFailed': '非公開設定に失敗しました。',
    'creatorLinkCopied': 'コピーしました。',
    'creatorWorksLoadFailed': '作品の読み込みに失敗しました。',
    // Gameplay
    'gameEndConfirmTitle': 'ゲーム終了',
    'gameEndConfirmContent': '今終了するとカノン一致率を確認できます。\n本当によろしいですか？',
    'gameContinuePlaying': 'プレイを続ける',
    'gameEndButton': '終了',
    'gameGenericError': 'エラーが発生しました。',
    'gameMatchRateTitle': 'カノン一致率',
    'gameHintTitle': '💡 ヒント',
    'gameHintInsufficientCoin': 'コインが不足しています。',
    'gameHintFailed': 'ヒントを取得できませんでした。',
    'gameChoiceConservative': '🟢 保持',
    'gameChoiceProgressive': '🔴 変化',
    'gameChoiceMovement': '➡️ 移動',
    'gameChoiceCost': '🪙3',
    'gameHintCost': '🪙2',
    'gameTtsCost': '🪙5',
    'gameCustomInputHint': 'カスタム入力（🪙10）',
    'gameStylePickerTitle': 'スタイルを選択',
    'gameStyleAnime': 'アニメ',
    'gameStyleWebtoon': 'ウェブトゥーン',
    'gameStyleSemiRealistic': 'セミリアル',
    'gameStyleRealistic': 'リアル',
    'gameStyleComics': 'アメコミ',
    'gameStyleDiorama': '絵画',
    'gameStyleGameCg': 'ゲームCG',
    'gameStylePixelArt': 'ピクセルアート',
    'gameImageGenTitle': 'シーン画像生成',
    'gameVideoGenTitle': 'シーン動画生成',
    'gameMediaGenConfirmContent': '{cost}のジェムが消費されます。\n生成後24時間以内にダウンロード・閲覧できます。\n続けますか？',
    'gameImageGenFailed': '画像生成に失敗しました。',
    'gameVideoGenFailed': '生成失敗',
    'gameVideoGenErrorContent': '動画生成に失敗しました。\nジェムは自動的に返還されました。',
    'gameLoadingText': 'AIがストーリーを続けています...',
    'gameInsufficientGem': 'ジェムが不足しています。ストアへ移動しますか？',
    'gameInsufficientCoin': 'コインが不足しています。ストアへ移動しますか？',
    'gameStorePopupTitle': 'お知らせ',
    'gameStorePopupCharge': 'チャージ',
    'gameRateLimitError': 'リクエスト制限を超えました。後でお試しください。',
    'gameDailyLimitReached': '本日のプレイ回数をすべて使いました。明日また続けてください。',
    'gameFirstPolicyRejected': '他のプレイヤーが先に送信しました。',
    'gamePermissionDenied': 'アクセス権限がありません。',
    'gameNetworkError': 'ネットワークエラーが発生しました。',
    'gameRatingDialogTitle': 'ストーリーを楽しんでいますか？',
    'gameRatingLater': 'あとで',
    'gameVideoMaxTime': '最大5分...',
    'gameMultiWaiting': '他のプレイヤーを待っています...',
    'gameMultiWaitingCount': '{count}/{total} 送信済み',
    'gameClearTitle': 'ゲームクリア！',
    'gameClearContinue': 'フリープレイで続ける',
    'gameFreePlayBadge': 'フリープレイ',
    'gameFreePlayCost': '5コイン',
    'gameDebugTitle': '🛠 デバッグ情報',
    'gameDebugButton': 'デバッグ',
    'gameDebugTimePlaceSection': '時間・場所',
    'gameDebugUnset': '未設定',
    'gameDebugEventsSection': 'イベント状況',
    'gameDebugCharSection': 'キャラクター状態',
    'gameDebugAudioSection': 'オーディオ',
    'gameConflictHostText': 'ホストの選択が結果を決定します。',
    'gameConflictMajorityText': '全員送信後、最多得票の選択が確定します。',
    'gameConflictFirstText': '最初に送信された選択が確定します。',
    'gameTtsNotSupported': '再生できる音声がありません。',
    'gameMultiExpelVoteTitle': '追放投票の発議',
    'gameMultiExpelVoteContent': '{nickname} さんをパーティから追放しますか？',
    'gameMultiExpelVoteButton': '追放投票',
    'gameMultiSceneProcessing': '世界の変化を感知中...',
    'gameMultiSceneLoading': '最初の画面を読み込み中...',
    'gameMultiSceneGenerating': 'シーン生成中...',
    'gameMultiModeSolo': 'ソロモード',
    'gameMultiModeIndividual': '個別行動モード',
    'gameMultiStatusSingle': 'ソロプレイ',
    'gameMultiStatusMulti': 'マルチプレイ（{count}人）',
    'gameMultiPartySubmit': 'パーティ提出 {count}/{total}',
    'gameMultiProcessingStart': '処理開始中...',
    'gameMultiActionSubmitted': 'LIV-AYが次のシーンを準備しています...',
    'gameMultiWaitingFor': '待機中: {members}',
    'gameMultiCustomInputHint': 'カスタム入力（🪙10）',
    'gameMultiReturnToParty': 'パーティに戻る',
    'gameMultiSwitchToSolo': 'ソロに切り替え',
    'gameMultiInactiveError': 'ゲームがアクティブではありません。更新が必要です。',
    'gameMultiPartyPaused': '応答がないためパーティが一時停止されました。行動を送信すると再開します。',
    'gameMultiRoomEndedTitle': 'ゲーム終了',
    'gameMultiRoomEndedMessage': 'この部屋のゲームは終了しました。ホームに戻ります。',
    'gameMultiExitMenuTitle': '退出',
    'gameMultiChatTitle': 'チャット',
    'gameMultiContactsTitle': '連絡先',
    'gameMultiContactsPlayers': 'プレイヤー',
    'gameMultiContactsNpcs': '登場人物',
    'gameMultiContactsEmpty': 'まだ登場した人物がいません。',
    'gameMultiExitTemporary': '一時退出',
    'gameMultiExitTemporaryDesc': 'ゲームはそのまま継続されます。後で再入場できます。',
    'gameMultiExitEnd': 'ゲーム終了',
    'gameMultiExitEndDesc': 'ゲームを終了し、セーブスロットから削除されます。',
    'gameMultiExitEndConfirmTitle': 'ゲームを終了しますか？',
    'gameMultiExitEndConfirmMessage': 'ゲームを終了すると、セーブスロットから削除されます。',
    'gameMultiExitLeave': 'ゲームを抜ける',
    'gameMultiExitLeaveDesc': 'パーティから退出します。ゲームは続行されます。',
    'gameMultiExitLeaveConfirmTitle': 'ゲームから抜けますか？',
    'gameMultiExitLeaveConfirmMessage': 'パーティから抜けると再参加できません。',
    // Media Library
    'mediaAppbarTitle': 'メディアライブラリ',
    'mediaTabAll': '全て', 'mediaTabImage': '画像',
    'mediaTabVideo': '動画', 'mediaTabCharacter': 'キャラクター',
    'mediaTabCover': 'カバー',
    'mediaLoadFailed': 'メディアの読み込みに失敗しました。',
    'mediaExpiryExpired': '期限切れ',
    'mediaExpiryHoursLeft': '時間残り',
    'mediaExpiryMinutesLeft': '分残り',
    'mediaSavedToGallery': 'ギャラリーに保存しました。',
    'mediaDownloadFailed': 'ダウンロードに失敗しました。',
    'mediaStampPreparing': 'AI表示を付けています。少々お待ちください。',
    'mediaDeleteConfirmTitle': 'メディアを削除',
    'mediaDeleteConfirmImage': 'この画像を削除しますか？',
    'mediaDeleteConfirmVideo': 'この動画を削除しますか？',
    'mediaDeleteSuccess': '削除しました。',
    'mediaDeleteFailed': '削除に失敗しました。',
    'mediaApplyCover': 'カバー',
    'mediaApplyCharacter': 'キャラクター画像',
    'mediaApplyConfirm': 'この画像を{typeLabel}として適用しますか？',
    'mediaApplyButton': '適用',
    'mediaApplySuccess': '{typeLabel}として適用しました。',
    'mediaApplyFailed': '適用に失敗しました。',
    'mediaDetailOpenVideo': '動画を開く',
    'mediaDetailCopyUrl': 'URLをコピー',
    'mediaDetailDownload': '保存',
    'mediaUrlCopied': 'URLをコピーしました。',
    'mediaEmptyStateTitle': '生成されたメディアがありません。',
    'mediaEmptyStateSubtitle': 'ゲームプレイ中に画像・動画を生成してください。',
    // UGC
    'ugcAppbarTitleNew': '新規ストーリー作成',
    'ugcAppbarTitleEdit': '作品編集',
    'ugcSaveTooltip': '下書き保存',
    'ugcSaving': '保存中...',
    'ugcSavePublishedTooltip': '変更を保存',
    'ugcUnlockEditTooltip': '作品を編集',
    'ugcDeleteTooltip': '作品を削除',
    'ugcTitleLabel': 'コンテンツタイトル',
    'ugcTitleHint': '例：月明かりの騎士',
    'ugcSynopsisLabel': 'あらすじ',
    'ugcSynopsisHint': '興味を引く簡単な説明を入力してください。',
    'ugcContextLabel': '世界観（コンテキスト）',
    'ugcContextHint': '世界観と背景を詳しく記述してください。最低{min}文字。',
    'ugcNsfwLabel': '成人向け（NSFW）コンテンツ',
    'ugcNsfwDesc': '性的または暴力的な内容が含まれる作品の場合はオンにしてください。',
    'ugcEraLabel': '時代・時期',
    'ugcEraHint': '例：中世日本、近未来ディストピア、現代',
    'ugcCoverImageExistingButton': '再生成（💎1~3）',
    'ugcCoverImageNewButton': 'カバー生成（💎1~3）',
    'ugcStructureExtractionSubtitle': '原作ストーリーから人物と事件を抽出',
    'ugcEpisodeGenerationSubtitle': '新しいエピソードを作成し人物と事件を抽出',
    'ugcWhatIfSectionTitle': 'もしも.. (What if) / 続編',
    'ugcWhatIfSectionHint': '設定を変えたり物語を続けたりします。既存コンテンツを複製してから進めることを推奨します。',
    'ugcWhatIfButton': 'もしも..',
    'ugcSequelButton': '続編を書く',
    'ugcWhatIfDuplicateRecommend': '登録済みの作品は原本を残すため複製本で進行します。',
    'ugcWhatIfChangeHint': '変更したい設定を入力（例：舞台を現代都市に、主人公を刑事に）',
    'ugcWhatIfEventsAction': '事件を再構成 💎1',
    'ugcWhatIfStoryAction': 'ストーリーを書き直す 💎2',
    'ugcWhatIfEventsDone': '変更設定に応じて事件が再構成されました。',
    'ugcWhatIfStoryDone': 'ストーリーが新しい設定に合わせて書き直されました。',
    'ugcWhatIfError': '処理に失敗しました。後でもう一度お試しください。',
    'ugcSequelHint': '続き・変化する設定を入力（例：10年後、主人公は引退）',
    'ugcSequelAction': '続編を書く 💎2',
    'ugcSequelDone': '続編の下書きが作成されました。場面構造は構造抽出で補強できます。',
    'error_CONTENT_LOCKED_DUPLICATE_FIRST': '登録済みの作品は編集できません。複製で進めてください。',
    'error_WHATIF_DRAFT_REQUIRED': '先に事件の再構成を行ってください。',
    'error_WHATIF_AI_PARSE_FAILED': 'AI応答の処理に失敗しました。もう一度お試しください。',
    'ugcFreeExtractButton': '無料抽出',
    'ugcExtractingButton': '分析中...',
    'ugcPaidExtractButton': '精密抽出 (💎2)',
    'ugcEpisodeGenerateButton': 'エピソード生成 (💎1)',
    'ugcEpisodeNextButton': '次のエピソード生成 (💎1)',
    'ugcEpisodeDirectionHint': '次のエピソードの方向を入力してください（任意）',
    'ugcEpisodeGenerating': 'エピソード生成中...',
    'ugcEpisodeExtracting': 'イベント抽出中...',
    'ugcEpisodeListTitle': 'エピソード一覧',
    'ugcEpisodeLabel': 'エピソード',
    'ugcEpisodeConfirmGenerate': '1ジェムを使用してエピソードを生成します。',
    'ugcEpisodeGemInsufficient': 'ジェムが不足しています。（1ジェム必要）',
    'ugcContextHasNoEvents': '精密抽出後に進行する必要があります。',
    'ugcContextAutoFreeExtract': '無料抽出後に進行します。',
    'ugcSynopsisMinError': 'シノプシスを10文字以上入力してください。',
    'ugcExtractionFastDesc': '高速分析、ジェム不要',
    'ugcExtractionPrecisionDesc': 'シーンレベル分析、長編小説に推奨',
    'ugcParticipantsHeader': 'プレイヤー設定',
    'ugcMaxPlayersLabel': '最大プレイヤー数',
    'ugcPlayersSuffix': ' 人',
    'ugcGameModeLabel': 'ゲームモード',
    'ugcGameModeRealtime': 'リアルタイム',
    'ugcGameModeTurn': 'ターン制',
    'ugcTurnLimitLabel': 'ターン制限時間',
    'ugcTimeoutChangeLabel': '時間切れ時',
    'ugcTimeoutChangeNone': 'なし',
    'ugcTimeoutChangeMinor': '軽微',
    'ugcTimeoutChangeModerate': '中程度',
    'ugcTimeoutChangeDrastic': '大幅',
    'ugcGameRulesLabel': 'ゲームルール',
    'ugcGameRulesHint': 'マルチプレイルール、禁止行動、特別ルールなどを入力してください。',
    'ugcLateJoinLabel': '途中参加',
    'ugcPartyLimitLabel': 'パーティ人数',
    'ugcPartySoloPlay': 'ソロプレイ',
    'ugcPartyMembersSuffix': ' 名',
    'ugcPartyChangeLabel': 'ゲーム中のパーティ変更',
    'ugcIndividualActivityLabel': '個別行動',
    'ugcIndividualActivityDesc': '各パーティが独立したイベントを処理します。',
    'ugcTempSoloLabel': '一時ソロ許可',
    'ugcTempSoloDesc': 'パーティメンバーが一時的にソロ行動できます。',
    'ugcCharacterSelectionLabel': 'キャラクター選択',
    'ugcCharacterSelectionPlayer': 'プレイヤー選択',
    'ugcCharacterSelectionRandom': 'ランダム',
    'ugcCharacterPublicLabel': 'ニックネーム公開',
    'ugcCharactersSection': 'キャラクター',
    'ugcCountSuffix': '',
    'ugcRelationshipsSection': '関係性',
    'ugcEventsSection': 'イベント',
    'ugcAudioSection': '🎵 オーディオ設定',
    'ugcEvalButton': '作品を評価する',
    'ugcFloatingTop': 'トップ',
    'ugcFloatingCharacters': '人物',
    'ugcFloatingRelations': '関係',
    'ugcFloatingEvents': 'イベント',
    'ugcFloatingRegister': '登録',
    'ugcValidationTitleEmpty': 'コンテンツタイトルを入力してください。',
    'ugcValidationCharName': 'キャラクター{index}の名前を入力してください。',
    'ugcValidationSynopsisShort': 'あらすじは最低{min}文字必要です。（現在：{current}）',
    'ugcValidationContextShort': '世界観は最低{min}文字必要です。（現在：{current}）',
    'ugcTimeLimitUnlimited': '制限なし',
    'ugcTimeLimitMinSuffix': ' 分',
    'ugcTimeLimitHourSuffix': ' 時間',
    'ugcTimeReevalNow': '再評価が可能です',
    'ugcTimeMinutesAfter': '{min}分後（{time}）',
    'ugcTimeHoursAfter': '{h}時間{m}分後（{time}）',
    'ugcUnownedItemsTitle': '未購入アイテムあり',
    'ugcUnownedItemsDesc': '一部のオーディオアイテムが未購入です。\n利用不可のアイテムを除いて続行しますか？',
    'ugcUnownedItemsExclude': '除外して続行',
    'ugcDraftFoundTitle': '作成中の作品',
    'ugcDraftFoundDesc': '作成中の作品があります。続けて編集しますか？',
    'ugcDraftFoundResume': '続けて作成',
    'ugcDraftFoundNew': '新規作成',
    'ugcDeleteTitle': '作品を削除',
    'ugcDeleteContent': 'この作品を削除しますか？\nこの操作は取り消せません。',
    'ugcDeleteWarning': '⚠️ カバーとキャラクター画像は再利用できず、保存期間後に自動削除されます。',
    'ugcDeleteSuccess': '作品を削除しました。',
    'ugcCoverPickerTitle': 'カバー画像を選択',
    'ugcCoverPickerEmpty': 'カバー画像がありません。',
    'ugcCoverGenTitle': 'カバー画像を生成',
    'ugcCoverGenCharacters': '登場キャラクター',
    'ugcCoverGenMaxChars': '（最大4人）',
    'ugcCoverGenStyleLabel': 'スタイル',
    'ugcCoverGenGenerate': '生成',
    'ugcCharImageGenStyleSelect': 'スタイルを選択',
    'ugcCharCloseupKeepStyleHint': '元のキャラクターとアートスタイルをそのまま維持します。',
    'ugcAdultGenNoRefundNotice':
        '⚠️ 成人向けコンテンツを許可すると、画像の安全ガイドラインがバイパスされます。AIモデル自体の検閲で生成が拒否されても、ジェムは返還されません。',
    'ugcCharImageGenLoading': '画像を生成中...',
    'ugcCharImageModTitle': 'キャラクター画像を修正',
    'ugcCharImageModQuestion': 'キャラクター画像を修正しますか？',
    'ugcCharImageModButton': '修正',
    'ugcMediaLibError': 'メディアライブラリの読み込みに失敗しました。',
    'ugcExtractExistingDisabled': '登録済みの作品は修正できません。',
    'ugcExtractNoTitle': 'まずコンテンツタイトルを入力してください。',
    'ugcExtractSynopsisShort': 'あらすじは最低{min}文字必要です。',
    'ugcExtractContextShort': '世界観は最低{min}文字必要です。',
    'ugcExtractOverlapTitle': '構造を上書き',
    'ugcExtractOverlapContent': '現在のキャラクター・関係性・イベントをAI抽出結果で置き換えます。\n既存のエピソードは削除されます。\n結果は自動保存されます。',
    'ugcContextEditWarning': '原文を直接修正すると、既に抽出された構造や生成されたエピソードの位置情報がずれる可能性があります。',
    'ugcExtractButton': '抽出',
    'ugcExtractResultSaved': '抽出結果を保存しました。',
    'ugcExtractError': '構造抽出に失敗しました。',
    'ugcExtractErrorDialogTitle': '抽出エラー',
    'ugcExtractCancelConfirmTitle': '抽出進行中',
    'ugcExtractCancelConfirmMessage': '詳細抽出が進行中です。バックグラウンドで続行するか、抽出をキャンセルできます。',
    'ugcExtractCancelWaitButton': '待機を続ける',
    'ugcExtractBackgroundButton': 'バックグラウンドで続行',
    'ugcExtractStopButton': '抽出を中断',
    'ugcExtractNoRefundNotice': '実行中のAI呼び出しはキャンセルされず、抽出を中断しても宝石は返金されません。',
    'ugcExtractPaidTitle': '精密抽出',
    'ugcExtractPaidConfirmExisting': '現在のコンテンツがAI結果で置き換えられます。\n既存のエピソードは削除されます。\n結果は自動保存されます。\n2ジェムが消費されます。',
    'ugcExtractPaidConfirmNew': 'シーンレベルの精密分析を実行します。\n結果は自動保存されます。\n2ジェムが消費されます。続行しますか？',
    'ugcExtractPaidButton': '抽出(💎2)',
    'ugcExtractProgressAnalyzingScenes': 'シーンを分析中…',
    'ugcExtractProgressAnalyzingFlow': 'ストーリーフローを分析中…',
    'ugcExtractProgressAnalyzingRelations': 'イベント関係を整理中…',
    'ugcExtractProgressTitle': '精密分析中',
    'ugcExtractProgressCharUnit': ' 文字',
    'ugcExtractProgressSceneUnit': ' シーン',
    'ugcExtractCompleteTitle': '分析完了',
    'ugcExtractCompleteMessage': '{events}イベント、{chars}キャラクターを保存しました。',
    'ugcExtractWarningTitle': '抽出完了',
    'ugcExtractWarningDesc': 'AI抽出結果をフォームに適用しました。',
    'ugcExtractPaidError': '精密抽出に失敗しました。',
    'ugcGemInsufficient': 'ジェムが不足しています。（1ジェム必要）',
    'ugcExtractPaidGemInsufficient': 'ジェムが不足しています。（2ジェム必要）',
    'ugcEvalErrorScoreTooLow': 'スコアが60未満です。再評価時間を確認してください。',
    'ugcEvalErrorNetwork': 'ネットワークエラーが発生しました。',
    'ugcAutoSaveError': '自動保存に失敗しました。',
    'ugcSaveError': 'コンテンツの保存に失敗しました。',
    'ugcCharIdError': 'キャラクターIDの取得に失敗しました。',
    'ugcContentLoadError': 'コンテンツの読み込みに失敗しました。',
    'ugcImageGenError': '画像生成に失敗しました。',
    'ugcRegisterSuccess': '非公開として登録しました。',
    'ugcRegisterError': '登録に失敗しました。',
    'ugcAutoSaveSuccess': '自動保存しました。',
    'ugcLeaveConfirmTitle': '退出',
    'ugcLeaveConfirmMessage': '保存されていない変更があります。\n保存して作品作成画面を離れますか？',
    'ugcLeaveConfirmMessageWithRestore': '保存されていない変更があります。\n編集前の状態に戻すか、現在の状態を保存して退出できます。',
    'ugcRestoreSnapshotButton': '元に戻す',
    'ugcLeaveWithoutSaveButton': '保存して退出',
    'ugcEpisodeDeleteTooltip': 'エピソード削除',
    'ugcEpisodeDeleteTitle': '削除',
    'ugcEpisodeDeleteConfirm': 'エピソードを削除すると、コンテキストからも内容が削除されます。\n削除しますか？',
    'ugcEpisodeDeleteSuccess': 'エピソードが削除されました。',
    'ugcEpisodeDeleteError': 'エピソードの削除に失敗しました。',
    'ugcEpisodeRegenerateTooltip': 'エピソードを再生成',
    'ugcEpisodeRegenerateTitle': '再生成',
    'ugcEpisodeRegenerateConfirm': '1ジェムを使用してこのエピソードを再生成します。',
    'ugcEpisodeRegenerateHint': '変更したい方向を入力してください（任意）',
    'ugcEpisodeRegenerateSuccess': 'エピソードを再生成しました。',
    'ugcSavePublishedTitle': '変更を保存',
    'ugcSavePublishedDesc': '公開中の作品を編集すると保存済みになり非公開になります。続行しますか？',
    'ugcSavePublishedButton': '保存',
    'ugcSavePublishedSuccess': '保存しました。公開をキャンセルしました。',
    'ugcUnlockEditTitle': '作品を編集',
    'ugcUnlockEditDesc': '編集を選択すると登録が解除されます。続行しますか？',
    'ugcUnlockEditButton': '編集する',
    'ugcCharNameHint': 'キャラクター名',
    'ugcGenderLabel': '性別',
    'ugcGenderUnknown': '未指定',
    'ugcGenderMale': '男性',
    'ugcGenderFemale': '女性',
    'ugcAgeGroupLabel': '年齢層',
    'ugcAgeGroupUnknown': '不明',
    'ugcAgeGroupChild': '子供',
    'ugcAgeGroupTeen': 'ティーン',
    'ugcAgeGroupYoungAdult': '若者',
    'ugcAgeGroupAdult': '大人',
    'ugcAgeGroupMiddle': '中年',
    'ugcAgeGroupOld': '高齢者',
    'ugcVoiceSettingsTitle': '音声設定（TTS）',
    'ugcVoiceToneLabel': 'トーン',
    'ugcVoiceToneEnergetic': '元気',
    'ugcVoiceToneCold': '冷静',
    'ugcVoiceToneAffectionate': '温かい',
    'ugcVoiceToneSickly': '病的',
    'ugcVoiceToneCalm': '穏やか',
    'ugcVoiceToneRough': '荒々しい',
    'ugcVoiceToneNoble': '気高い',
    'ugcVoiceToneMysterious': '神秘的',
    'ugcVoicePitchLabel': 'ピッチ',
    'ugcVoiceSpeedLabel': 'スピード',
    'ugcVoicePreviewButton': '音声プレビュー',
    'ugcVoicePreviewTitle': '音声プレビュー',
    'ugcVoicePreviewError': '音声プレビューに失敗しました。',
    'ugcVoicePitchUnsupported': 'この端末では音程（ピッチ）調整のプレビューに対応していないため、デフォルトの音程で再生します。',
    'ugcEmotionBgmTitle': '感情BGM',
    'ugcEmotionJoy': '喜び',
    'ugcEmotionAnger': '怒り',
    'ugcEmotionSadness': '悲しみ',
    'ugcEmotionPleasure': '楽しみ',
    'ugcRequiredAppearanceLabel': '必須',
    'ugcPlayableLabel': 'プレイ可能',
    'ugcCharImageGenButtonNew': 'キャラクター画像生成（💎1）',
    'ugcCharImageGenButtonRegen': '画像を再生成（💎1）',
    'ugcBgmGenButtonNew': 'テーマBGM生成（💎2）',
    'ugcBgmGenButtonRegen': '再生成（💎2）',
    'ugcCharBgmGenButtonNew': 'キャラクターBGM生成（💎2）',
    'ugcCharBgmGenButtonRegen': '再生成（💎2）',
    'ugcCharCloseupGenTitle': 'クローズアップ画像生成',
    'ugcCharCloseupGenButtonNew': 'クローズアップ画像生成（💎1）',
    'ugcCharCloseupGenButtonRegen': 'クローズアップを再生成（💎1）',
    'ugcCharDeleteTooltip': 'キャラクターを削除',
    'ugcCharMergeAction': '別のキャラクターに統合',
    'ugcCharDeleteAction': '削除',
    'ugcCharMergeSelectTitle': '統合先キャラクターを選択',
    'ugcCharMergeConfirmTitle': 'キャラクター統合',
    'ugcCharMergeConfirmBody':
        '{a}を{b}に統合します。\n\n'
        '- {a}の称号・不足情報・関係が{b}に引き継がれます。\n'
        '- イベント内の{a}参照が{b}に変更されます。\n'
        '- {a}キャラクターは削除されます。\n\n'
        'この操作は元に戻せません。',
    'ugcCharMergeConfirmButton': '統合',
    'ugcCharMergeSuccess': '統合完了',
    'ugcCharMergeError400': 'キャラクターが見つかりません。',
    'ugcCharMergeError403': '自分の作品のみ編集できます。',
    'ugcCharMergeErrorNetwork': 'エラーが発生しました。再試行してください。',
    'ugcCharMergeCandidatesTitle': 'キャラクター統合候補',
    'ugcCharMergeCandidatesDesc':
        '短い名前は下の本名の一部と判断されました。チェックした項目のみ本名に統合されます。',
    'ugcCharMergeCandidatesSkip': 'スキップ',
    'ugcCharMergeCandidatesApply': '統合を適用',
    'ugcCharProtagonistMarker': '（主人公）',
    'ugcBehavioralInfo': '行動情報',
    'ugcAddFieldButton': 'フィールドを追加',
    'ugcRelationshipAffection': '愛情',
    'ugcRelationshipHostility': '敵意',
    'ugcRelationshipTrust': '信頼',
    'ugcRelationshipFear': '恐れ',
    'ugcEventNameLabel': 'イベント名',
    'ugcEventNameHint': '例：初めての出会い',
    'ugcEventStageRange': 'ステージ範囲',
    'stage_0': '未発生',
    'stage_1': '導入',
    'stage_2': '展開',
    'stage_3': '危機',
    'stage_4': '絶頂',
    'stage_5': '結論',
    'stage_6': '終了',
    'ugcEventPriority': '優先度',
    'ugcEventTriggersTitle': 'トリガー条件',
    'ugcEventTriggersEventStages': 'イベントステージ条件',
    'ugcEventTriggersEventResults': 'イベント結果条件',
    'ugcEventTriggersCharStates': 'キャラクター状態条件',
    'ugcEventTriggersCharRelations': 'キャラクター関係条件',
    'ugcEventTriggersCharLocations': 'キャラクター位置条件',
    'ugcEventTriggersTime': '時間条件',
    'ugcEventTriggersRequiredChars': '必須キャラクター',
    'ugcEventTriggersForbiddenChars': '禁止キャラクター',
    'ugcEventTriggersNoCondition': '条件なし',
    'ugcTriggerCharDropdown': 'キャラクター',
    'ugcTriggerEventDropdown': 'イベントを選択',
    'ugcTriggerTimeHint': '例：夜、朝、夏',
    'ugcTriggerLocationHint': '場所キーワード',
    'ugcTriggerResultHint': '結果内容（200文字）',
    'ugcTriggerMinLabel': '最小',
    'ugcTriggerMaxLabel': '最大',
    'ugcMainThemeBgm': 'メインテーマBGM',
    'ugcBgmNone': 'なし',
    'ugcBgmShopNote': 'ストアでBGMセットを購入して選択できます。',
    'ugcUnownedItemMsg': '「{name}」は購入が必要です。',
    'ugcUnownedItemPriceLabel': '価格: 💎',
    'ugcUnownedItemPurchase': '購入',
    'ugcUnownedItemPurchaseSuccess': '購入完了！',
    'ugcUnownedItemPurchaseError': '購入に失敗しました。',
    'ugcMediaPickerTitle': 'キャラクター画像を選択',
    'ugcIncludeAllMedia': '全て',
    'ugcContextOverLimitConfirm': '文字数が上限を超えています（{count}/{limit}）。超過分は削除されます。続行しますか？',
    'ugcMediaPickerEmpty': '保存されたキャラクター画像がありません。',
    'ugcCharNameEmpty': '名前なし',
    'ugcEvalScoreTotal': '/ 100',
    'ugcEvalResultMasterpiece': '🏆 おすすめ基準達成！',
    'ugcEvalResultPass': '✅ 登録資格あり',
    'ugcEvalResultFail': '❌ 資格なし（60未満）',
    'ugcEvalScoreOriginality': '独創性',
    'ugcEvalScoreImmersion': '没入感',
    'ugcEvalScoreCharacter': 'キャラクター魅力',
    'ugcEvalScoreInteractivity': 'インタラクティブ性',
    'ugcEvalScoreSuffix': '点',
    'ugcEvalRegisterButton': '作品を登録',
    'ugcEvalReasonLabel': '評価コメント',
    // Character field labels
    'cf_intro': '紹介',
    'cf_race': '種族',
    'cf_personality': '性格', 'cf_speechStyle': '話し方',
    'cf_appearance': '外見', 'cf_face': '顔',
    'cf_bodyType': '体型', 'cf_skinTone': '肌色',
    'cf_atmosphere': '雰囲気', 'cf_job': '職業',
    'cf_secret': '秘密（物語）', 'cf_hidden': '秘密（AI）',
    'cf_forbidden': '絶対禁止', 'cf_talent': '才能',
    'cf_background': '背景', 'cf_goals': '目標',
    'cf_plans': '計画', 'cf_tasks': 'タスク',
    'cf_values': '価値観', 'cf_restrictions': '制限',
    'cf_desires': '欲望', 'cf_abilities': '能力',
    'cf_trauma': 'トラウマ',
    // Character field hints
    'cfh_intro': 'キャラクターを紹介する100文字以内の要約',
    'cfh_race': '例：人間、エルフ、ドラゴン',
    'cfh_personality': '例：皮肉屋、分析的；温かい、情熱的',
    'cfh_speechStyle': '例：丁寧語、タメ口、専門用語',
    'cfh_appearance': '例：赤い髪、高身長、黒い瞳',
    'cfh_face': '例：鋭い目、優しい印象',
    'cfh_bodyType': '例：細身で背が高い',
    'cfh_skinTone': '例：白い肌、小麦色の肌',
    'cfh_atmosphere': '例：冷たく高貴な雰囲気',
    'cfh_job': '例：探偵、医師、学生',
    'cfh_secret': '物語の中で隠された秘密',
    'cfh_hidden': 'AIのみが知る隠された事実',
    'cfh_forbidden': 'AIが絶対に行ってはいけない行動・発言',
    'cfh_talent': '特別な才能や能力',
    'cfh_background': 'キャラクターの過去と出自',
    'cfh_goals': '現在の目標',
    'cfh_plans': '進行中の計画',
    'cfh_tasks': '割り当てられたタスク',
    'cfh_values': '大切にする価値観',
    'cfh_restrictions': '行動を制限する要因',
    'cfh_desires': '深い欲望や執着',
    'cfh_abilities': 'スキルと特殊能力',
    'cfh_trauma': '心の傷やトラウマ',
    // Event field labels/hints
    'ef_description': '説明', 'ef_summary': 'まとめ',
    'efh_description': 'イベントの詳細',
    'efh_summary': 'イベントの簡単なまとめ（100文字以内）',
    // Navigation Bar
    'navHome': 'ホーム',
    'navCreator': '創作',
    'navStore': 'ストア',
    'navProfile': 'マイページ',
    'navDeletionPending': '退会処理中',
    'navDeletionPendingDesc': '退会リクエストが受理されました。\n完了まで最大7日かかります。',
    'navLogout': 'ログアウト',
    'navCancelDeletion': '退会取消',
    'navCancelDeletionError': '退会取消に失敗しました。',
    // Usage Screen
    'usageAppbarTitle': '使用量',
    'usageLoadError': '使用量を読み込めませんでした。',
    'usageLabelGameTurns': 'ゲーム進行',
    'usageLabelImageGen': '画像生成',
    'usageLabelEval': '評価',
    'usageLabelExtract': '構造抽出',
    'usageDailyLabel': '{date} 日別使用量',
    'usageDailyReset': '* 毎日深夜(UTC)にリセットされます。',
    'usageGradeUser': 'ユーザー',
    'usageGradeCreator': 'クリエイター',
    'usageGradeProUser': 'Proユーザー',
    'usageGradeProCreator': 'Proクリエイター',
    // Transactions Screen
    'transAppbarTitle': '取引履歴',
    'transEmpty': '取引履歴がありません。',
    'transDailyBonus': '出席ボーナス',
    'transPlayMission': 'プレイミッション報酬',
    'transTutorialMission': 'チュートリアル報酬',
    'transAdWatch': '広告視聴',
    'transGameTurn': 'ゲームターン消費',
    'transGemToCoin': 'ジェム→コイン交換',
    'transPurchase': 'ジェム購入',
    'transCreatorRevenue': 'クリエイター収益',
    'transCashout': '出金申請',
    // My Page Screen
    'myPageAppbarTitle': 'プロフィール',
    'myPageNicknameEmpty': '(ニックネームなし)',
    'myPageCoinsGems': '{coins}コイン・{gems}ジェム',
    'myPageNicknameTooltip': 'ニックネーム変更',
    'myPageAdultVerifTitle': '年齢認証',
    'myPageAdultVerifComplete': '認証済み',
    'myPageAdultVerifIncomplete': '未認証 (成人コンテンツ制限中)',
    'myPageVerifyButton': '認証する',
    'myPageNsfwTitle': 'NSFWフィルター解除',
    'myPageNsfwDesc': '成人コンテンツをフィードに表示',
    'myPageLogoutTitle': 'ログアウト',
    'myPageWithdrawTitle': 'アカウント削除',
    'myPageWithdrawDesc': '削除リクエスト後24時間の保留期間があります。',
    'myPageWithdrawCancelTitle': '削除取消\nリクエスト日: {date}',
    'myPageWithdrawCancelDesc': '24時間以内に取消可能',
    'myPageLogoutConfirm': 'ログアウトしますか？',
    'myPageNicknameDialogTitle': 'ニックネーム変更',
    'myPageNicknameHint': '新しいニックネーム (2～20文字)',
    'myPageChangeButton': '変更',
    'myPageNicknameChanged': 'ニックネームを変更しました。',
    'myPageNicknameChangeFailed': 'ニックネームの変更に失敗しました。',
    'myPageNsfwChangeFailed': 'NSFW設定の変更に失敗しました。',
    'myPageAdultDialogTitle': '年齢認証',
    'myPageAdultDialogContent': '19歳以上であり、成人コンテンツの利用に同意しますか？',
    'myPageAgreeButton': '同意',
    'myPageDisagreeButton': 'いいえ',
    // Linked Accounts Screen
    'linkedUnlinkTitle': '{label} 連携解除',
    'linkedUnlinkContent':
        '{label} アカウントの連携を解除しますか？\n解除後はこのアカウントでログインできなくなります。',
    'linkedUnlinkButton': '解除',
    'linkedUnlinkSuccess': '{label} の連携を解除しました。',
    'linkedGoogleSuccess': 'Googleアカウントを連携しました。',
    'linkedGoogleError': 'Googleエラー: {err}',
    'linkedAppleSuccess': 'Appleアカウントを連携しました。',
    'linkedAppleError': 'Appleエラー: {err}',
    'linkedEmailSuccess': 'メールアカウントを連携しました。',
    'linkedPhoneSuccess': '電話番号を連携しました。',
    'linkedPhoneVerifCodeSent': '{phone}に認証コードを送信しました。',
    'linkedPhoneVerified': '電話番号を連携しました。',
    'linkedInvalidCode': '認証コードが正しくありません。',
    'linkedEmailTitle': 'メール/パスワード連携',
    'linkedEmailField': 'メールアドレス',
    'linkedPasswordField': 'パスワード (6文字以上)',
    'linkedLinkButton': '連携する',
    'linkedPhoneTitle': '電話番号連携',
    'linkedPhoneField': '+821012345678 (E.164形式)',
    'linkedPhoneFormat': '国番号を含めてください (例: +821012345678)',
    'linkedCodeField': '6桁認証コード',
    'linkedVerifyButton': '認証する',
    'linkedSendCodeButton': '認証コード送信',
    'linkedReenterPhone': '番号再入力',
    'linkedAlreadyLinked': 'すでに連携済みのアカウントです。',
    'linkedCredentialTaken': 'この認証情報は他のアカウントと連携されています。',
    'linkedAppbarTitle': 'アカウント連携',
    'linkedInfoText': '連携済みのアカウントでログインできます。\n最後の連携アカウントは解除できません。',
    'linkedStatusLinked': '連携済み',
    'linkedStatusNotLinked': '未連携',
    'linkedLastProviderTooltip': '最後の連携アカウントは解除できません',
    'linkedEmailProviderLabel': 'メール/パスワード',
    'linkedPhoneProviderLabel': '電話番号',
    // Creator Dashboard
    'dashAppbarTitle': 'クリエイタースタジオ',
    'dashInitialLoading': 'クリエイター情報を読み込んでいます...',
    'dashLoadError': 'データの読み込みに失敗しました。\n',
    'dashRevenueInfoTitle': '📝 収益精算について',
    'dashRevenueRate': 'コンテンツでのコイン消費量の{rate}%がキャッシュとして精算されます。',
    'dashRevenueRule1': '収益発生から14日後に精算申請が可能です。',
    'dashRevenueRule2': '申請された金額は翌月10日に一括支払われます。',
    'dashCurrentRankLabel': 'クリエイターランキング',
    'dashTopRank': 'Top {rank}',
    'dashAppliedRate': '適用収益率: {rate}%',
    'dashNextRankSteps': '次のランクまで{steps}ステップ',
    'dashCashableLabel': '保有FAM',
    'dashCashableAmount': '{amount} キャッシュ',
    'dashPendingLabel': '精算待ち',
    'dashPendingAmount': '+{amount} キャッシュ',
    'dashCashoutNeedsPro': '出金申請 (PROクリエイター必要)',
    'dashCashoutMinAmount': '最低10,000キャッシュ必要 (現在: {amount})',
    'dashCashoutButton': '収益出金申請',
    'dashProBenefit': 'PRO加入で出金申請・広告非表示特典',
    'dashCashoutDialogTitle': '収益出金申請',
    'dashCashoutAmount': '出金申請金額: {amount} キャッシュ',
    'dashCashoutAccountInfo': '入金口座: {account}',
    'dashCashoutImmediate': '申請後すぐに登録口座へ入金されます。',
    'dashBankCodeLabel': '銀行コード',
    'dashBankCodeHint': '例: 004 (KB), 020 (Woori)',
    'dashAccountLabel': '口座番号',
    'dashAccountHint': '数字のみ (例: 12345678901234)',
    'dashAccountHolderLabel': '口座名義',
    'dashAccountHolderHint': '口座名義人を入力してください',
    'dashResidentLabel': '住民登録番号 下7桁',
    'dashResidentHint': '源泉徴収申告用',
    'dashPayoutAccountTitle': '受取口座 (通帳)',
    'dashPayoutAccountNone': '登録された口座がありません。出金には口座登録が必要です。',
    'dashPayoutAccountLoading': '口座情報を読み込んでいます...',
    'dashPayoutAccountLoadError': '口座情報を読み込めませんでした。引っ張って更新してください。',
    'dashPayoutAccountRegister': '口座登録',
    'dashPayoutAccountChange': '変更',
    'dashPayoutAccountSaved': '受取口座を登録しました。',
    'dashPayoutAccountSaveFailed': '口座登録に失敗しました。後でもう一度お試しください。',
    'dashPayoutAccountRequired': '先に口座を登録してください。',
    'dashSubmitButton': '申請する',
    'dashValidationError': 'すべての項目を正しく入力してください。',
    'dashCashoutSuccess': '✅ 精算が完了し、登録口座へすぐに入金されます。',
    'dashCashoutScheduled': '✅ 精算を予約しました。{date}に登録口座へ入金されます。',
    'dashCashoutFailed': '申請に失敗しました。後でもう一度お試しください。',
    'error_PAYOUT_ACCOUNT_NOT_REGISTERED': '受取口座が登録されていません。先に口座を登録してください。',
    'error_PAYOUT_NOT_CONFIGURED': '支払いサービスの準備ができていません。後でもう一度お試しください。',
    'error_TOSS_PAYOUT_FAILED': '入金リクエストに失敗しました。キャッシュは返金されました。後でもう一度お試しください。',
    'error_TOSS_SELLER_REGISTRATION_FAILED': '受取口座の確認に失敗しました。口座情報をご確認ください。',
    // Multi Session Lobby
    'sessionMinPlayers': '最低2人必要です。',
    'sessionStartFailed': 'ゲームの開始に失敗しました。',
    'sessionIdCopied': 'セッションIDをコピーしました。',
    'sessionContentLabel': 'コンテンツ',
    'sessionIdLabel': 'セッションID',
    'sessionCopyButton': 'コピー',
    'sessionConflictLabel': '競合解決',
    'sessionPlayersCount': '{current} / {max}人',
    'sessionParticipantsLabel': '参加者',
    'sessionStarting': '開始中...',
    'sessionWaitingForHost': 'ホストがゲームを開始すると自動的に始まります。',
    'sessionHostBadge': 'ホスト',
    'sessionMeBadge': '自分',
    'sessionWaitingSlot': '待機中...',
    // Report Screen
    'reportAppbarTitle': '報告',
    'reportTargetTypeContent': 'コンテンツ',
    'reportTargetTypeComment': 'コメント',
    'reportTargetTypeUser': 'ユーザー',
    'reportDetailHint': '詳細を入力してください(任意)',
    'reportSubmitButton': '報告を送信',
    'reportSuccess': '報告を受け付けました。',
    'reportFailed': '報告に失敗しました。',
    'reportTypeLabel': '報告タイプ',
    'reportReasonLabel': '報告理由',
    'reportDetailLabel': '詳細内容',
    // Pro Subscription Screen
    'proAppbarTitle': 'PRO購読',
    'proCurrentPlan': '現在のプラン',
    'proUserPlan': '一般ユーザー',
    'proCreatorPlan': 'クリエイター',
    'proProUserPlan': 'PROユーザー',
    'proProCreatorPlan': 'PROクリエイター',
    'proSubscribeButton': '購読する',
    'proManageButton': '購読管理',
    'proLoadError': '購読情報を読み込めませんでした。',
    'proFeaturesTitle': '特典',
    'proBenefit1': '収益の現金化(10,000コイン以上で申請可能)',
    'proBenefit2': '広告なしの体験(購読期間中)',
    'proBenefit3': 'プレミアムクリエイター分析ダッシュボード',
    'proBenefit4': 'プロフィールPROバッジ',
    'proBenefit5': 'ゲームターン10%割引(近日適用予定)',
    'proProPlanLabel': 'PRO購読中',
    'proFreePlanLabel': '現在無料プラン',
    'proEnjoyingLabel': 'すべてのPRO特典をご利用中です',
    'proUpgradePrompt': '購読してプレミアム特典を楽しもう',
    'proMonthlyLabel': '月額購読',
    'proMonthlyPrice': '₩11,000 / 月',
    'proSubscribingLabel': '購読中',
    'proStartButton': 'PRO購読を始める',
    'proRestoreButton': '購入を復元',
    'proLegalText':
        '・購読はApp Store / Google Playで管理されます。\n・次回請求日の24時間前までに解約しない場合、自動更新されます。\n・返金は各ストアのポリシーに従います。',
    'reportSelectReason': '報告理由を選択してください。',
    'reportMinLength': '報告内容を10文字以上入力してください。',
    'reportDetailTitle': '詳細を入力してください。(10文字以上)',
    'reportDetailPlaceholder': '報告内容を詳しく説明してください。',
    'reportFalseWarning': '虚偽の報告はサービス利用が制限される場合があります。',
    'reportSubmitLabel': '報告受付',
    'reportSuccessWithNote': '報告を受け付けました。確認後、対応いたします。',
    // Profile condition labels
    'conditionAttendanceDays': '出席日数',
    'conditionEvalScore80': '人気スコア80点以上',
    'conditionUniqueUsers10': 'ユニークプレイヤー10人以上',
    'conditionPlayCount100': 'プレイ回数100回以上',
    'conditionUniqueUsers30': 'ユニークプレイヤー30人以上',
    'conditionRating1535': '評価15件+評点3.5以上',
    // Multi Lobby Screen
    'multiLobbyAppbarTitle': 'マルチプレイロビー',
    'multiLobbyInviteCopied': '招待コードをコピーしました。',
    'multiLobbyJoinError': '入室失敗',
    'multiLobbyContentLoadError': 'コンテンツ情報の読み込みに失敗しました。',
    'multiLobbyAdultBlocked': '成人認証が必要なコンテンツです。',
    'multiLobbyCreateError': 'パーティ作成失敗',
    'multiLobbyRoomCreateError': 'ルーム作成失敗',
    'multiLobbyInviteTooltip': '招待コードをコピー',
    'multiLobbyInviteShareTooltip': '招待リンクを共有',
    'multiLobbyInviteShareText': 'Liv_ayで一緒にプレイしよう！',
    'multiLobbyNewRoom': '新しいルームを作成',
    'multiLobbyJoinCodeHint': '招待コード (6桁)',
    'multiLobbyEnterButton': '入室',
    'multiLobbyInviteCode': '招待コード: ',
    'multiLobbyParticipants': '参加者 {current}/{max}',
    'multiLobbyNewParty': '新しいパーティを作成',
    'multiLobbyGameRules': 'ゲームルール',
    'multiLobbyIndividualNotice':
        'このゲームではパーティごとに独立した事件が進行します。同じ事件でもパーティによって結果が異なる場合があります。',
    'multiLobbyTempSoloNotice':
        'パーティメンバーはゲーム中に一時的にソロに切り替えて独立行動できます。',
    'multiLobbyStartGame': 'ゲーム開始',
    'multiLobbyStartingGame': 'ゲーム開始中...',
    'multiLobbyNoParty': 'パーティなし',
    'multiLobbyPartyN': 'パーティ{id}',
    'multiLobbyJoinParty': '参加申請',
    'multiLobbyMyParty': 'マイパーティ',
    'multiLobbyRoomSettings': 'ルーム設定',
    'multiLobbyGameMode': 'ゲームモード',
    'multiLobbySyncMode': 'ターン制（全員提出）',
    'multiLobbyAsyncMode': 'リアルタイム（即時進行）',
    'multiLobbyMaxPlayers': '最大人数',
    'multiLobbyMaxPlayersFixed': 'コンテンツ設定',
    'multiLobbyPartySize': 'パーティサイズ',
    'multiLobbyTurnTimeLimit': 'ターン制限時間',
    'multiLobbyNoTimeLimit': '制限なし',
    'multiLobbyTimeoutChange': 'タイムアウト効果',
    'multiLobbyTimeoutNone': 'なし',
    'multiLobbyTimeoutMinor': '小',
    'multiLobbyTimeoutModerate': '中',
    'multiLobbyTimeoutDrastic': '大',
    'multiLobbyCharacterSelection': 'キャラクター選択',
    'multiLobbyCharSelPlayer': 'プレイヤー選択',
    'multiLobbyCharSelRandom': 'ランダム配定',
    'multiLobbyRandomCharacter': 'ランダムキャラ',
    'multiLobbyRandomCharLabel': 'ランダム',
    'multiLobbyCharPublic': 'ニックネーム公開',
    'multiLobbyAllowLateJoin': '途中参加許可',
    'multiLobbyAllowPartyChange': 'パーティ移動許可',
    'multiLobbySelectCharacter': 'キャラクター選択',
    'multiLobbyCharacterSelectionPending': '全パーティメンバーがキャラクターを選択するとゲームを開始できます。',
    'multiLobbyCharacterIdHint': 'キャラクターID入力',
    'multiLobbyJoinVotePending': '参加申請投票中',
    'multiLobbyLeaveParty': '退出する',
    'multiLobbyLeaveConfirmTitle': 'パーティ退出',
    'multiLobbyLeaveConfirmContent': 'パーティから退出しますか？',
    'multiLobbyLeaveConfirmSoloContent': '一人のパーティを退出するとパーティが削除されます。退出しますか？',
    'multiLobbyPartyNameHint': 'パーティ名を入力',
    'multiLobbyKickConfirmTitle': 'メンバーを追放',
    'multiLobbyKickConfirmContent': '{nickname} さんをパーティから追放しますか？',
    'multiLobbyKickConfirmButton': '追放',

    // Language Settings
    'langSettingsTitle': '言語設定',
    'langSettingsUiLanguage': 'UI言語',
    'langSettingsGameLanguage': 'AI生成テキスト言語',
    'langSettingsGameLanguageSub': 'AIが生成するストーリー・台詞の言語',
    'langKo': '한국어', 'langEn': 'English', 'langJa': '日本語', 'langZh': '中文',
    'langSettingsSaved': '言語設定を保存しました。',
    'settingsTitle': '設定',
    'settingsVolumeSection': '音量',
    'settingsSfxLabel': '効果音',
    'settingsLanguageSection': '言語',
    'settingsGameplayLabel': 'ゲームプレイ',
    'settingsSaveFailed': '保存に失敗しました。',
    'settingsNotificationSection': '通知',
    'settingsNotificationLabel': 'プッシュ通知',
    'settingsNotificationDesc': 'マルチプレイのシーン更新などの通知を受け取ります。',
    'settingsNotificationConsentTitle': '通知設定',
    'settingsNotificationConsentBody': 'プッシュ通知の受信に同意しますか？\nマルチプレイのシーン更新などの通知を受け取ります。',
    'settingsNotificationRevokeTitle': '通知解除',
    'settingsNotificationRevokeBody': 'プッシュ通知の受信を解除しますか？\n通知が届かなくなります。',
    'authNotificationConsentLabel': '（任意）プッシュ通知の受信に同意します。',
    'notificationPanelTitle': '通知',
    'notificationPanelEmpty': '通知はありません。',
    'settingsThemeSection': 'テーマ',
    'settingsThemeLabel': '表示モード',
    'settingsThemeLight': 'ライト',
    'settingsThemeDark': 'ダーク',
    'settingsThemeSystem': 'システム',
    // Structured API error codes
    'error_ACCESS_DENIED': 'アクセス権限がありません。',
    'error_ACCOUNT_SUSPENDED': 'アカウントが永久停止されています。',
    'error_ACCOUNT_SUSPENDED_MULTIPLAYER': 'アカウントが永久停止されているため、マルチプレイを利用できません。',
    'error_ADULT_VERIFICATION_REQUIRED': '成人認証が必要です。',
    'error_ADULT_VERIFICATION_UNAVAILABLE': '成人認証サービスを準備中です。後でもう一度お試しください。',
    'error_ADULT_VERIFICATION_UNDERAGE': '19歳未満はご利用いただけません。',
    'error_VERIFICATION_ALREADY_USED': 'すでに使用された認証です。再度認証してください。',
    'error_AGE_RESTRICTION': '満14歳未満は登録できません。',
    'error_ALREADY_JOINED_SESSION': 'すでに参加中のセッションです。',
    'error_AUTH_METHOD_MISMATCH': '認証方式が一致しません。',
    'error_CANNOT_JOIN_SINGLE_SESSION': 'シングルセッションには参加できません。',
    'error_CANNOT_REPORT_SELF': '自分自身を通報することはできません。',
    'error_CASHOUT_BELOW_MINIMUM': '最低換金額: {min_cash}キャッシュ',
    'error_CASHOUT_INSUFFICIENT_CASH': '換金可能なキャッシュが不足しています。残高: {balance}キャッシュ',
    'error_CASH_DEDUCTION_FAILED': 'キャッシュの差し引きに失敗しました: {reason}',
    'error_CASH_RATE_NOT_AVAILABLE': 'キャッシュ相場情報がまだありません。明日改めてご確認ください。',
    'error_CHARACTER_NOT_FOUND': 'キャラクターが見つかりません。',
    'error_CONTENT_ID_MISSING': 'content_idがありません。',
    'error_CONTENT_NOT_FOUND': 'コンテンツが見つかりません。',
    'error_CONTENT_SUITABILITY_CHECK_FAILED': 'コンテンツ適合性チェック不合格: 非成人向けとして登録された作品に成人向け内容が含まれています。',
    'error_COPYRIGHT_HOLD_ACTIVE': '著作権侵害の懸念により公開が保留されています。運営の確認後に解除されます。',
    'error_CREATOR_GRADE_REQUIRED': 'クリエイター以上の等級のみ公開投稿できます。',
    'error_DAILY_USAGE_LIMIT_EXCEEDED': '1日の利用上限({limit}回)を超えました。明日また試してください。',
    'error_EVAL_SCORE_INSUFFICIENT': '評価点が不足しています(現在{score}点、最低{min_score}点必要)',
    'error_EXTRACTION_ALREADY_IN_PROGRESS': 'すでに詳細抽出が進行中です。',
    'error_FIRST_SCENE_NOT_READY': '最初のシーンがまだ準備できていません。',
    'error_FULL_BODY_IMAGE_REQUIRED': '全身画像がないとクローズアップ画像を生成できません。',
    'error_GAME_NOT_STARTED_HOST_MUST_READY': 'ゲームがまだ開始されていません。ホストがゲームを開始する必要があります。',
    'error_GEM_REFILL_NOT_YET_AVAILABLE': 'まだジェムの補充時間になっていません。',
    'error_HOST_ONLY_CAN_START': 'ホストのみがゲームを開始できます。',
    'error_CONTENT_MODERATION_BLOCKED': '不適切な内容が検出されたため、ブロックされました。',
    'error_MODERATION_UNAVAILABLE': 'コンテンツ審査サービスを一時的にご利用いただけません。しばらくしてから再度お試しください。',
    'error_INSUFFICIENT_CASH': 'キャッシュが不足しています。残高: {balance}キャッシュ、必要: {required}キャッシュ',
    'error_INSUFFICIENT_COINS': 'コインが不足しています。',
    'error_INSUFFICIENT_GEMS': 'ジェムが不足しています。({required}ジェム必要)',
    'error_INVALID_EMAIL_FORMAT': 'メールアドレスの形式が正しくありません。',
    'error_ITEM_ALREADY_OWNED': 'すでに所有しているアイテムです。',
    'error_ITEM_NOT_FOR_SALE': '現在販売していないアイテムです。',
    'error_ITEM_NOT_FOUND': 'アイテムが見つかりません。',
    'error_LANGUAGE_SETTING_REQUIRED': '変更する言語設定がありません。',
    'error_MEDIA_CHARACTER_ID_MISSING': 'character_idのないメディアです。',
    'error_MEDIA_NOT_FOUND': 'メディアが見つかりません。',
    'error_MIN_PLAYERS_REQUIRED': 'ゲーム開始には最低{min_players}人必要です。',
    'error_NAME_REQUIRED': '名前を入力してください。',
    'error_NAME_SELECTION_SINGLE_ONLY': 'シングルプレイセッションでのみ名前を選択できます。',
    'error_NICKNAME_ALREADY_TAKEN': 'すでに使用されているニックネームです。',
    'error_NICKNAME_CHANGE_COOLDOWN': 'ニックネームは30日に1回のみ変更できます。({days_left}日後に変更可能)',
    'error_NICKNAME_LENGTH_INVALID': 'ニックネームは{min_length}〜{max_length}文字以内で入力してください。',
    'error_NICKNAME_SAME_AS_CURRENT': '現在のニックネームと同じです。',
    'error_NOT_MULTI_SESSION': 'マルチセッションではありません。',
    'error_PHONE_NUMBER_ALREADY_USED': 'この電話番号はすでに使用されています。',
    'error_PHONE_NUMBER_MISSING': '電話番号の情報がありません。',
    'error_PLAYABLE_CHARACTERS_INSUFFICIENT': 'プレイ可能なキャラクター数({playable_count})が参加者数({max_players})より少ないです。',
    'error_PROTAGONIST_NOT_DESIGNATED': '主人公が指定されていません。',
    'error_PRO_CREATOR_ONLY': 'PROクリエイターのみ利用できます。',
    'error_PRO_SUBSCRIBER_ONLY_GEMS': 'PRO購読者のみジェムを受け取れます。',
    'error_RATING_NOT_ENABLED': '評価機能が有効になっていないコンテンツです。',
    'error_REPORT_RESTRICTED_MULTIPLAYER': '通報の蓄積によりマルチプレイの利用が制限されています。解除: {until}',
    'error_REPORT_ROOM_PARTICIPANTS_ONLY': 'この部屋の参加者のみ通報できます。',
    'error_REPORT_TARGET_NOT_IN_ROOM': '通報対象がこの部屋にいません。',
    'error_SERVER_DAILY_BUDGET_EXCEEDED': 'サーバーの1日の予算({budget_krw}ウォン)を超過しました。明日また試してください。',
    'error_SESSION_ALREADY_STARTED': 'すでに開始されたセッションです。',
    'error_SESSION_FULL': 'セッション定員({max_players}人)に達しました。',
    'error_SUBSCRIPTION_EXPIRED': 'サブスクリプションの有効期限が切れています。',
    'error_SUPPORT_CATEGORY_REQUIRED': '種類を選択してください。',
    'error_SUPPORT_CONTENT_TOO_SHORT': 'お問い合わせ内容を{min_length}文字以上入力してください。',
    'error_TOO_MANY_REQUESTS': 'リクエストが多すぎます。しばらくしてから再度お試しください。',
    'error_TTS_SYNTHESIS_FAILED': 'TTS合成に失敗しました。',
    'error_UNKNOWN_TARGET': '不明な対象です: {target}',
    'error_UNSUPPORTED_AUTH_METHOD': 'サポートされていない認証方式です。',
    'error_UNSUPPORTED_MEDIA_TYPE': '適用できないメディアタイプです: {media_type}',
    'error_USER_NOT_FOUND': 'ユーザーが見つかりません。',
    'error_VERIFICATION_ATTEMPTS_EXCEEDED': '試行回数を超えました。コードを再送信してください。',
    'error_VERIFICATION_CODE_EXPIRED': '認証コードの有効期限が切れました。再送信してください。',
    'error_VERIFICATION_CODE_INVALID': '認証コードが正しくありません。',
    'error_VERIFICATION_NOT_COMPLETE': '認証が完了していません。',
    'error_VERIFICATION_REQUEST_NOT_FOUND': '認証リクエストが見つかりません。',
    'error_VERIFICATION_REQUEST_NOT_YOURS': 'ご本人の認証リクエストではありません。',
    // Multiplayer party/room error codes
    'error_ALREADY_IN_A_PARTY': 'すでにパーティに所属しています。',
    'error_ALREADY_IN_THIS_PARTY': 'すでにこのパーティに所属しています。',
    'error_CANNOT_TOGGLE_SOLO_STATUS': '現在の状態ではソロモードを切り替えられません。',
    'error_CHARACTER_ALREADY_SELECTED': 'このキャラクターは他のパーティメンバーがすでに選択しています。',
    'error_CHARACTER_SELECTION_AUTOMATIC': 'この部屋ではキャラクターが自動的に割り当てられます。',
    'error_CONTENT_DATA_NOT_FOUND': 'コンテンツデータが見つかりません。',
    'error_CONTENT_HIDDEN': 'このコンテンツは非表示になっています。',
    'error_GAME_ALREADY_STARTED': 'すでにゲームが開始されています。',
    'error_GAME_NOT_ACTIVE': 'ゲームが有効な状態ではありません。',
    'error_HOST_ONLY_CAN_END_GAME': 'ホストのみがゲームを終了できます。',
    'error_HOST_ONLY_CAN_REMOVE_MEMBERS': 'ホストのみがメンバーを除外できます。',
    'error_HOST_ONLY_CAN_RENAME_ROOM': 'ホストのみが部屋名を変更できます。',
    'error_INSUFFICIENT_COIN_BALANCE': 'コインが不足しています。',
    'error_KICK_LOBBY_ONLY': 'キックはロビーでのみ可能です。',
    'error_NOT_ALL_PLAYERS_READY': 'まだ準備ができていないプレイヤーがいます。',
    'error_NOT_ELIGIBLE_TO_VOTE': '投票の対象ではありません。',
    'error_NOT_IN_THIS_PARTY': 'このパーティに所属していません。',
    'error_NOT_IN_THIS_ROOM': 'この部屋に所属していません。',
    'error_PARTY_CHANGE_NOT_ALLOWED_DURING_GAME': 'ゲーム進行中はパーティ変更ができません。',
    'error_PARTY_CHANGE_NOT_ALLOWED_IN_ROOM': 'この部屋ではパーティ変更が許可されていません。',
    'error_PARTY_FULL': 'パーティの定員に達しています。',
    'error_PARTY_LEADER_ONLY_CAN_PROPOSE_VOTE': 'パーティリーダーのみが追放投票を提案できます。',
    'error_PARTY_LEADER_ONLY_CAN_RENAME': 'パーティリーダーのみがパーティ名を変更できます。',
    'error_PARTY_NOT_FOUND': 'パーティが見つかりません。',
    'error_ROOM_FULL': '部屋の定員に達しています。',
    'error_ROOM_NOT_ACCEPTING_PLAYERS': '現在参加者を受け付けていない部屋です。',
    'error_ROOM_NOT_FOUND': '部屋が見つかりません。',
    'error_SOLO_ACTION_NOT_ALLOWED': 'このコンテンツではソロモードが許可されていません。',
    'error_TARGET_NOT_IN_PARTY': '対象がパーティにいません。',
    'error_VOTE_ALREADY_IN_PROGRESS': 'この対象への投票はすでに進行中です。',
    'error_VOTE_ALREADY_RESOLVED': 'この投票はすでに終了しています。',
    'error_VOTE_NOT_FOUND': '投票が見つかりません。',
    // Additional error codes (full backend sweep)
    'error_AD_WATCH_LIMIT_REACHED': '本日の広告視聴回数({limit}回)をすべて使用しました。',
    'error_ALREADY_RATED_CONTENT': 'すでに評価済みのコンテンツです。',
    'error_ALREADY_WITHDRAWN': 'すでに退会したアカウントです。',
    'error_CANNOT_MERGE_CHARACTER_WITH_ITSELF': '同じキャラクター同士は統合できません。',
    'error_CHARACTER_ID_REQUIRED': 'キャラクターを選択してください。',
    'error_CHOICE_NOT_FOUND': '選択肢が見つかりません。',
    'error_CONTENT_SLOT_LIMIT_REACHED': 'コンテンツ登録可能数({limit}件)を超えました。既存の作品を削除してください。',
    'error_CONTEXT_TOO_LONG': '本文が長すぎます。(最大{max_length}文字)',
    'error_DAILY_COIN_ALREADY_CLAIMED': '本日の出席コインはすでに受け取り済みです。',
    'error_DUPLICATE_ORDER': 'すでに処理済みの注文です。',
    'error_EPISODE_NOT_FOUND': 'エピソードが見つかりません。',
    'error_FIRST_CONTENT_REWARD_ALREADY_CLAIMED': 'すでに初回コンテンツ報酬を受け取っています。',
    'error_GENERATION_FAILED': '生成に失敗しました。しばらくしてから再度お試しください。',
    'error_INSUFFICIENT_CASH_BALANCE': 'キャッシュが不足しています。',
    'error_INSUFFICIENT_GEM_BALANCE': 'ジェムが不足しています。',
    'error_INVALID_CHANNEL': '無効なチャンネルです。',
    'error_INVALID_LANGUAGE_CODE': 'サポートされていない言語コードです: {language}',
    'error_INVALID_NAME_CHOICE': '無効な名前選択です: {name_choice}',
    'error_INVALID_RECEIPT': '無効な購入レシートです。',
    'error_INVALID_STATUS': '無効な状態です。',
    'error_NOT_ELIGIBLE_FIRST_ACCOUNT_REWARD': 'この報酬は端末/電話番号ごとの初回アカウントのみ対象です。',
    'error_NOT_SINGLE_SESSION': 'シングルプレイセッションではありません。',
    'error_NOT_YOUR_SESSION': 'ご本人のセッションではありません。',
    'error_NO_WITHDRAW_REQUEST': '退会申請の履歴がありません。',
    'error_PHONE_VERIFY_REWARD_ALREADY_CLAIMED': 'すでに電話番号認証報酬を受け取っています。',
    'error_PROVIDER_NOT_CONFIGURED': '現在利用できない機能です。しばらくしてから再度お試しください。',
    'error_SCENE_DATA_EMPTY': 'シーンデータが空です。',
    'error_SESSION_NOT_FOUND': 'セッションが見つかりません。',
    'error_SESSION_SLOTS_FULL': 'セッション定員({limit}件)に達しました。',
    'error_TARGET_NOT_IN_ROOM': '対象がこの部屋にいません。',
    'error_TOO_MANY_CHARACTERS': 'キャラクター数が多すぎます。(最大{max_characters}人)',
    'error_TOO_MANY_EVENTS': 'イベント数が多すぎます。(最大{max_events}件)',
    'error_UNKNOWN_PRODUCT': '不明な商品です: {product_id}',
    'error_UNKNOWN_STORE': '不明なストアです: {store}',
    'error_VIRAL_REWARD_ALREADY_GRANTED': 'このコンテンツはすでにバイラル報酬を受け取っています。',
    'error_WITHDRAWN_USER': 'すでに退会したユーザーです。',
    'error_WITHDRAW_ALREADY_REQUESTED': 'すでに退会申請済みです。',
    'error_WITHDRAW_HOLD_EXPIRED': '退会保留期間が終了しました。',
    'error_WITHDRAW_HOLD_NOT_EXPIRED': '退会保留期間がまだ終了していません。',
    // ── Added: multilingual audit follow-up ──
    'noticeListTitle': 'お知らせ一覧',
    'noticeLoadError': 'お知らせの読み込み中にエラーが発生しました。',
    'noticeEmpty': 'お知らせがありません。',
    'noticeImportantBadge': '重要',
    'noticeTitle': 'お知らせ',
    'noticeImportantNotice': '重要なお知らせ',
    'noticeNoMorePosts': 'これ以上投稿はありません',
    'privacyPolicyTitle': 'プライバシーポリシー',
    'privacyFallbackText': 'Liv-ayサービスは利用者の個人情報を大切に管理しています。詳しい方針は公式ウェブサイト(https://cho-fam.web.app/liv-ay/ja/privacy.html)でご確認いただけます。',
    'volumeSettingsTitle': '音量設定',
    'volumeBgmSubtitle': '背景音楽の音量',
    'volumeSfxLabel': '効果音',
    'volumeSfxSubtitle': '効果音の音量',
    'multiSubmittedCount': '{submitted}/{total}人が提出済み',
    'notifJustNow': 'たった今',
    'notifMinutesAgo': '{minutes}分',
    'notifHoursAgo': '{hours}時間',
    'notifDaysAgo': '{days}日',
    'ratingSubmitSuccess': '評価が登録されました。ありがとうございます!',
    'ratingAlreadyRated': 'すでに評価済みのコンテンツです。',
    'ratingSubmitError': '評価の登録中にエラーが発生しました。',
    'ratingUnknownError': '不明なエラーが発生しました。',
    'voteExpelTitle': '追放投票',
    'voteJoinRequestTitle': 'パーティー参加申請',
    'voteExpelMessage': '{uid}...さんをパーティーから追放しますか?',
    'voteJoinMessage': '{uid}...さんのパーティー参加を承認しますか?',
    'voteCompletedLabel': '投票完了: {response}',
    'voteReject': '反対',
    'voteAgree': '賛成',
    'voteAbstain': '棄権',
    'votePending': '保留',
    'mediaAvailability24h': '生成後24時間以内にダウンロード・閲覧が可能です',
    'mediaPartyShare': 'パーティーに共有',
    'mediaDownloadButton': 'ダウンロード',
    'creatorStatusWithScore': '{status} • 評価{score}点',
    'charCountMinimum': '{minimum}文字以上',
    'seeMore': 'もっと見る',
    'error_NETWORK_UNAVAILABLE': 'サーバーに接続できません。',
    'error_CONNECTION_TIMEOUT': '接続がタイムアウトしました。',
    'error_GENERIC_SERVER_ERROR': 'サーバーエラー',
    'error_INSUFFICIENT_GEM': 'ジェムが不足しています。',
    'error_DAILY_EXTRACT_LIMIT_EXCEEDED': '本日の抽出回数を超過しました。',
    'error_EXTRACT_PERMISSION_DENIED': '権限がありません。',
    'error_EXTRACT_FAILED': '抽出に失敗しました。',
    'adErrorDisabled': '広告なしチケットが適用中です。',
    'adErrorWebUnsupported': 'ウェブでは広告視聴がサポートされていません。モバイルアプリをご利用ください。',
    'adErrorNotReady': '広告がまだ準備できていません。しばらくしてからもう一度お試しください。',
    'adErrorPlayback': '広告再生中にエラーが発生しました。',
    'adErrorDailyLimitExceeded': '本日の広告視聴上限(3回)を超過しました。',
    'purchaseStreamError': '購入ストリームでエラーが発生しました。',
    'purchaseStoreUnavailable': 'この環境ではストア決済を利用できません。',
    'purchaseProductNotFound': '商品が見つかりません: {productId}',
    'purchaseStoreConnectFailed': 'ストアに接続できません。',
    'purchaseFailed': '購入に失敗しました。もう一度お試しください。',
    'purchaseProSubscriptionActivated': 'PRO購読が有効になりました！',
    'purchaseGemCharged': '💎 ジェムがチャージされました！(残高: {balance}ジェム)',
    'purchaseVerificationFailed': '購入の確認に失敗しました。領収書を保管してください。',
    'storeGemCount': 'ジェム{count}個',
    'storeCashCost': '{cost}キャッシュ',
    'linkedPhoneRewardGranted': '5ジェムが付与されました！残高: {balance}',
    'linkedPhoneVerifyErrorDuplicate': '認証できない番号です。別の番号をご使用ください。',
    'linkedPhoneVerifyErrorGeneric': '電話番号認証をもう一度お試しください。',
    'authVerificationFailed': '認証に失敗しました: {message}',
    'authVerificationRequestFailed': '認証リクエストに失敗しました。',
    'authInvalidVerificationCode': '認証コードが正しくありません。',
    'authCredentialAlreadyLinked': 'すでに別のアカウントに連携済みの番号です。',
    'authErrorWithMessage': 'エラー: {message}',
    'authVerifyButton': '認証する',
    'authSendCodeButton': '認証コードを取得',
    'authDefaultNickname': 'ニュービー',
    'authSignupServerError': '会員登録中にサーバーエラーが発生しました。',
    'authDefaultUserName': 'ユーザー',
    'authGoogleError': 'Googleエラー: {message}',
    'authSignInFailed': 'ログインに失敗しました: {message}',
    'authAppleError': 'Appleログインエラー: {message}',
    'authAppleSignInFailed': 'Appleログインに失敗しました: {message}',
    'authTermsAgreementTemplate': 'Liv-ayの{terms}および{privacy}に同意します。(必須)',
    'authTermsLabel': '利用規約',
    'profileCategoryPrefTitle': '好みのカテゴリー',
    'profileCategoryAll': '指定なし',
    'profileCategoryFemale': '女性向け',
    'profileCategoryMale': '男性向け',
    'profilePlayModeTitle': 'プレイ方式',
    'profilePlayModeAll': 'すべて',
    'profilePlayModeSingle': 'シングル',
    'profilePlayModeMulti': 'マルチ',
    'profileChangePasswordTitle': 'パスワード変更',
    'profileChangePasswordFillAll': 'すべての項目を入力してください。',
    'profileChangePasswordTooShort': '新しいパスワードは6文字以上必要です。',
    'profileChangePasswordConfirmMismatch': '新しいパスワードと確認用パスワードが一致しません。',
    'profileChangePasswordSuccess': 'パスワードが正常に変更されました。',
    'profileChangePasswordUserNotFound': 'ユーザー情報が見つかりません。',
    'profileChangePasswordWrongCurrent': '現在のパスワードが正しくありません。',
    'profileChangePasswordTooWeak': '新しいパスワードが脆弱すぎます。',
    'profileChangePasswordFailed': 'パスワード変更に失敗しました: {message}',
    'profileChangePasswordRetry': 'エラーが発生しました。もう一度お試しください。',
    'profileChangePasswordCurrentLabel': '現在のパスワード',
    'profileChangePasswordCurrentHint': '現在のパスワードを入力してください。',
    'profileChangePasswordNewLabel': '新しいパスワード',
    'profileChangePasswordNewHint': '新しいパスワードを入力してください。',
    'profileChangePasswordConfirmLabel': '新しいパスワード（確認）',
    'profileChangePasswordConfirmHint': '新しいパスワードをもう一度入力してください。',
    'profileChangePasswordSubmit': '変更',
    'profileSavePreferenceFailed': '設定の保存に失敗しました。',
    'durationHoursLabel': '{hours}時間',
    'durationMinutesLabel': '{minutes}分',
    'multiLobbyRoomAppbarTitle': 'マルチプレイルーム',
    'multiLobbyRoomNameHintOptional': 'ルーム名（任意）',
    'multiLobbyAvailableRooms': '入室可能な部屋',
    'multiLobbyNoWaitingRooms': '待機中の部屋はありません。',
    'multiLobbyPlayersCount': '{players} / {max}人',
    'multiLobbyJoinFailed': '入室失敗',
    'multiLobbyFull': '満室',
    'multiLobbySetRoomName': 'ルーム名を設定',
    'multiLobbyReadyComplete': '準備完了',
    'multiLobbyReady': '準備',
    'multiLobbyRoomNameTitle': 'ルーム名',
    'multiLobbyRoomNameInputHint': 'ルーム名を入力',
    'searchAppbarTitle': '検索',
    'searchHint': 'タイトル、キーワードで検索...',
    'searchTrendingQueries': '人気の検索語',
    'searchTrendingAuthors': '人気の作者',
    'searchRecentSearches': '最近の検索',
    'searchClearAll': 'すべて削除',
    'searchNoData': 'データなし',
    'searchError': '検索中にエラーが発生しました。',
    'searchNoResults': '検索結果がありません。',
    // ── Added: multilingual audit follow-up batch 2 ──
    'dashCashRateLoadError': 'キャッシュレートを読み込めません。',
    'dashCashRateTitle': 'キャッシュレート',
    'dashCashRateDate': '基準日: {date}',
    'dashCashRateGemUnit': 'ジェム',
    'dashCashUnit': 'FAM',
    'unitFam': 'FAM',
    'unitChoFam': 'CHO-FAM',
    'dashFamUsageHint': 'FAMはストアでジェム・コインと交換できます。',
    'dashCashRateRevenueRate': '収益率',
    'dashCashRateExpectedRoyalty': '予想ロイヤリティ',
    'dashCashRateFootnote': '* 1ジェム消費時にクリエイターに帰属する推定金額です。\\n* 毎日午前0時に更新されます。',
    'gameplayDebugSheetError': 'デバッグシートエラー: {message}',
    'gameplayVolumeZero': '音量が0です',
    'multiGameplaySharedToParty': 'パーティーに共有されました。',
    'multiGameplayShareFailed': 'パーティーへの共有に失敗しました。',
    'multiGameplayTurnCount': 'ターン{count}',
    'multiGameplayRealtimeMode': 'リアルタイムモード',
    'multiGameplayTurnBasedMode': 'ターン制モード',
    'multiGameplaySceneGenerationFailed': 'シーン生成に失敗しました。',
    'multiGameplayResubmitAction': '行動を再度送信してください。',
    'multiGameplayExpelVote': '追放投票',
    'multiGameplayJoinRequest': '参加申請',
    'multiGameplayApproved': '承認済み',
    'multiGameplayRejected': '拒否済み',
    'partyChatTabLabel': 'パーティーチャット',
    'partyChatLoadOlderMessages': 'それ以前のメッセージを読み込む',
    'partyChatNoOtherPlayers': '同じルームに他のプレイヤーがいません。',
    'partyChatPartyLabelWithNick': '({nick}のパーティー)',
    'partyChatPartyLabel': '(パーティー)',
    'partyChatMyMedia': 'マイメディア',
    'partyChatNoGeneratedMedia': '生成したメディアがありません。',
    'partyChatNoSharedMedia': '共有されたメディアがありません。',
    'partyChatMessageHint': 'メッセージを入力...',
    // ── Added: multilingual audit follow-up batch 3 ──
    'eventPriorityUrgent': '緊急',
    'eventPriorityMain': 'メイン',
    'eventPrioritySub': 'サブ',
    'eventPriorityDaily': '日常',
    'eventStageNone': '未発生',
    'eventStageIntro': '導入',
    'eventStageDevelop': '展開',
    'eventStageCrisis': '危機',
    'eventStageClimax': '絶頂',
    'eventStageConclusion': '結論',
    'eventStageEnd': '終了',
    'ugcStatStamina': '体力',
    'ugcStatReason': '理性',
    'ugcStatWill': '意志',
    'ugcStatInjury': '負傷',
    'ugcStatStress': 'ストレス',
    'ugcStatFatigue': '疲労',
    'ugcTriggerRelationAffection': '好意',
    'ugcTriggerRelationHostility': '悪意',
    'ugcTriggerRelationTrust': '信頼',
    'ugcTriggerRelationFear': '恐れ',
    'ugcCharUnnamed': '(名前なし)',
    'ugcCharCloseupModTitle': 'クローズアップ画像を変更',
    'ugcCharCloseupModQuestion': '保管庫からこのキャラクターのクローズアップ画像を読み込みますか?',
    'ugcCharCloseupModButton': '変更する',
    'ugcDeleteTitleConfirm': '{name}の呼称「{title}」を削除しますか?',
    'ugcCharDefaultName': 'キャラクター{index}',
    'ugcCharProtagonistLabel': '主人公',
    'ugcEvalNsfwLabel': 'NSFWかどうか',
    'ugcEvalNsfwNormal': '一般',
    'ugcEvalCopyrightLabel': '著作権侵害レビュー',
    'ugcEvalCopyrightClear': '問題なし',
    'ugcEvalCopyrightFlagged': '侵害の疑い',
    'ugcEvalNsfwBlockedWarning': 'NSFWコンテンツと判定されましたが、NSFW設定がオフのため登録できません。\\nコンテンツのNSFW設定をご確認ください。',
    // ── Added: BGM composer follow-up ──
    'ugcFreeExtractLimit': '5000文字以下は無料抽出',
    'ugcBgmAiGenerated': 'AI生成BGM',
    'ugcBgmPlanGenerationFailed': '音楽企画案の生成に失敗しました: {message}',
    'ugcBgmInsufficientGem': 'ジェムが不足しています。(必要コスト: 2ジェム)',
    'ugcBgmCompositionFailed': 'BGM作曲に失敗しました: {message}',
    'ugcBgmMainThemeLabel': 'メインテーマBGM',
    'ugcBgmComposerTitle': 'AI BGM作曲家',
    'ugcBgmPlanningInProgress': 'AIが作品のコンテキストを分析して\\nBGM企画案を作成しています...',
    'ugcBgmComposingInProgress': 'AIが音楽を作曲しています...\\n(最大3分かかります、経過時間: {seconds}秒)',
    'ugcBgmComposingDetail': 'メロディー構成、ビートメイキング、楽器ミキシングをリアルタイムで進行中です。',
    'ugcBgmGenerationComplete': 'AI BGM生成完了！',
    'ugcBgmPlanSongTitle': '曲のタイトル',
    'ugcBgmPlanGenre': 'ジャンル',
    'ugcBgmPlanStyle': 'スタイル',
    'ugcBgmPlanMood': '雰囲気',
    'ugcBgmPlanSongStructure': '曲の構成',
    'ugcBgmStopButton': '停止',
    'ugcBgmListenButton': '生成した音楽を聴く',
    'ugcBgmReplanButton': '再企画',
    'ugcBgmComposeButton': 'BGMを作曲する (ジェム2個)',
    'ugcBgmPreviewTitle': 'BGMプレビュー',
    'ugcBgmSaveRequiredError': '作品の保存に失敗しました。先に保存してください。',
    'ugcBgmCharacterIdNotFound': 'キャラクターIDが見つかりません。もう一度お試しください。',
    // ── Added: game debug panel follow-up ──
    'gameDebugTempCharSuffix': '{hint}（仮）',
    'gameDebugOutcomeLine': '結果: {outcome}',
    'gameDebugTimeArrowLine': '時間→ {time}',
    'gameDebugPlaceArrowLine': '場所→ {place}',
    'gameDebugParenLine': '{label}({content})',
    'gameDebugEmotionLabel': '感情',
    'gameDebugEnergyLabel': 'エネルギー',
    'gameDebugImpairmentLabel': '障害',
    'gameDebugLocationArrowLine': '位置→{location}',
    'gameDebugOutfitLine': '服装:{outfit}',
    'gameDebugHairLine': '髪型:{hair}',
    'gameDebugAppearanceLabel': '外見',
    'gameDebugSecretLine': '秘密:{secret}',
    'gameDebugNoChangeCompact': '変化なし',
    'gameDebugEventActivatedLine': 'イベント発動: {events}',
    'gameDebugNoChanges': '変化なし',
    'gameDebugNoStageChanges': '段階変更なし',
    'gameDebugStageTransition': '{event}: 第{prev}段階 → 第{curr}段階',
    'gameDebugReferencedSceneSection': '参照シーン',
    'gameDebugSceneIdLine': 'シーンID: {id}',
    'gameDebugScenePositionLine': '位置: {pct}%',
    'gameDebugPromptCharsSection': 'プロンプトキャラクター',
    'gameDebugNoActiveEvents': '発動中のイベントなし',
    'gameDebugSimilarityLine': '類似度:{value}',
    'gameDebugNoStateChanges': '状態変化なし',
    'gameDebugLocationLabel': '位置',
    'gameDebugRelationshipsSection': 'キャラクター関係',
    'gameDebugNoRelationshipChanges': '関係変化なし',
    'gameDebugBgmNone': '🎵 BGM: なし',
    'gameDebugBgmLine': '🎵 BGM: [{trackType}] {url} ({action})',
    'gameDebugSfxLine': '🔊 SFX: {sfx}',
    'gameDebugTtsNone': '🗣 TTS: なし',
    'gameDebugTtsDefault': '🗣 TTS: {charId}（デフォルト）',
    'gameDebugRawStateChangesSection': '状態変化 (raw)',
    'gameDebugStageChangesSection': 'ステージ変化',
    'gameDebugTimeLine': '時間: {value}',
    'gameDebugPlaceLine': '場所: {value}',
    // ── Added: match-rate description (frontend) ──
    'gameMatchRateExcellent': '原作をほぼ完璧に再現しました！素晴らしい物語のセンスです。',
    'gameMatchRateGreat': '原作とかなり近い展開でしたね！物語のセンスが優れています。',
    'gameMatchRateHalf': '原作と半分ほど一致しました。あなただけの物語が生まれましたね。',
    'gameMatchRateDifferent': '原作から大きく変わりました。まったく新しい物語を作り上げましたね！',
  };
  static const Map<String, String> _zh = {
    'model3d_title': '角色3D',
    'model3d_description': '在手机上渲染模型，保存为图像和视频AI参考。',
    'model3d_jobId': '任务ID',
    'model3d_load': '加载状态',
    'model3d_admin': '管理员：生成3D模型',
    'model3d_seed': '种子',
    'model3d_create': '请求付费模型生成',
    'model3d_paidNotice': '请使用平台内容和角色ID，而非Studio节点ID。外部API会收费；相同输入复用任务，修改seed会产生新的付费生成。',
    'model3d_advance': '检查生成并继续',
    'model3d_foreground': '渲染时请保持应用可见。后台或锁屏会停止渲染，可用相同任务ID重试。',
    'model3d_render': '在手机上渲染并保存8张视图',
    'model3d_review': '请将8张视图与原角色对照。客户端上传仅验证格式，不会自动批准。',
    'model3d_apply': '应用为AI生成参考',
    'model3d_applied': '参考已应用',
    'model3d_stale': '原图或所有者已变更，无法应用此任务。',
    'model3d_progress': '处理中',
    'model3d_status_pending': '等待提交',
    'model3d_status_submitting': '提交中',
    'model3d_status_generating': '外部API正在生成模型',
    'model3d_status_rendering': '准备模型中',
    'model3d_status_awaiting_client_render': '已可进行设备渲染',
    'model3d_status_ready': '可以审核',
    'model3d_status_failed': '生成失败',
    'model3d_status_render_failed': '渲染失败',
    'model3d_status_stale': '原图已变更',
    'model3d_status_submission_unknown': '提交状态不明：需管理员恢复',
    'model3d_status_deleting': '正在删除',
    'model3d_status_deleted': '已删除',
    'model3d_view_front': '正面候选',
    'model3d_view_left': '左侧候选',
    'model3d_view_back': '背面候选',
    'model3d_view_right': '右侧候选',
    'model3d_view_front_closeup': '正面上半身',
    'model3d_view_left_closeup': '左侧上半身',
    'model3d_view_back_closeup': '背面上半身',
    'model3d_view_right_closeup': '右侧上半身',
    'model3d_error_MODEL3D_TAB_HIDDEN': '标签页隐藏，渲染已停止。显示后请重试。',
    'model3d_error_MODEL3D_API_NOT_CONFIGURED': '尚未配置媒体API地址。',
    'model3d_error_MODEL3D_DISABLED': '服务器尚未启用3D功能。',
    'model3d_error_ACCESS_DENIED': '权限不足。生成仅限管理员，审核和应用限作者或管理员。',
    'model3d_error_MODEL3D_RENDER_PROFILE_MISMATCH': '渲染规范不匹配，请检查前端和服务器版本。',
    'model3d_error_MODEL3D_CONTEXT_LOST': 'GPU上下文已丢失，请关闭其他GPU任务后重试。',
    'model3d_error_MODEL3D_IN_PROGRESS': '此任务正在处理中，请稍后重新加载状态。',
    'model3d_unsupported': '移动渲染支持Android和iOS。',
    'model3d_error_MODEL3D_WRONG_CHARACTER': '此任务不属于所选内容或角色。',
    'model3d_error_MODEL3D_INVALID_SEED': '种子必须是0至2147483647的整数。',
    'model3d_error_MODEL3D_RENDER_FAILED': '渲染失败，请保持应用打开后重试。',
    'model3d_error_MODEL3D_RENDER_CANCELLED': '渲染已停止，请使用相同任务ID重试。',
    // Common
    'cancel': '取消', 'confirm': '确定', 'delete': '删除', 'close': '关闭',
    'homeWorkIntroPlayButton': '开始游玩',
    'reportUserTitle': '举报用户',
    'reportUserConfirm': "举报'{name}'吗？举报的对话内容将被保存。",
    'supportCenterTitle': '客服中心',
    'supportCenterSubtitle': '咨询、举报、条款',
    'supportInquiry': '联系我们',
    'supportReport': '举报',
    'supportTerms': '查看条款',
    'supportInquiryHint': '请输入咨询内容。',
    'supportReportHint': '请输入举报内容。',
    'supportSubmit': '提交',
    'supportSubmitted': '已受理，我们会审核并处理。',
    'supportCategoryLabel': '选择类型',
    'supportCategoryRequired': '请选择类型。',
    'inquiryCategoryPayment': '支付/退款',
    'inquiryCategoryBug': '错误/故障',
    'inquiryCategoryAccount': '账户',
    'inquiryCategoryContent': '内容',
    'inquiryCategoryOther': '其他',
    'reportReasonSpam': '垃圾信息',
    'reportReasonHate': '仇恨言论',
    'reportReasonAdult': '成人内容',
    'reportReasonCopyright': '侵犯版权',
    'reportReasonPrivacy': '泄露个人信息',
    'reportReasonOther': '其他',
    'termsTitle': '服务条款与隐私政策',
    'save': '保存', 'retry': '重试', 'none': '无', 'later': '稍后',
    'complete': '完成', 'allowed': '允许', 'denied': '拒绝',
    'possible': '可以', 'impossible': '不可以',
    'public': '公开', 'private': '私密',
    'moderationBlockedTitle': '已被审核屏蔽',
    'moderationBlockedDesc': '由于以下原因，内容已被屏蔽。请修改内容后重试。',
    'moderationCategoryProfanity': '辱骂',
    'moderationCategoryPersonalInfo': '个人信息',
    'moderationCategoryCopyright': '版权',
    'moderationCategorySexual': '成人内容',
    'moderationCategoryViolence': '暴力',
    'moderationCategoryPolitics': '政治',
    'moderationCategoryHate': '仇恨言论',
    'moderationCategorySelfHarm': '自残/自杀',
    'moderationCategoryCrime': '教唆犯罪',
    // AppBar
    'mediaLibraryTooltip': '媒体库',
    // Home
    'homeAppbarTitle': '立即畅玩',
    'homeJoinSessionTooltip': '加入多人会话',
    'homeSearchPlaceholder': '搜索内容...',
    'homeMultiSessionStartFailed': '创建多人会话失败。',
    'homeMultiSessionJoinTitle': '加入多人会话',
    'homeSessionIdHint': '输入会话ID',
    'homeJoinButton': '加入',
    'homeMultiSessionJoinFailed': '加入会话失败。',
    'homeGameStartFailed': '游戏启动失败，请重试。',
    'homeInitialLoading': '正在加载主页...',
    'gameFirstSceneLoading': 'LIV-AY正在准备第一个场景...',
    'gameResumeLoading': 'LIV-AY正在恢复记忆...',
    'homeNameChoiceTitle': '选择称呼',
    'homeNameChoiceNickname': '昵称',
    'homeNameChoiceCharacter': '角色姓名',
    'homeNameChoiceCustom': '自定义',
    'homeNameChoiceCustomHint': '输入名字',
    'homeNameChoiceCustomGemNotice': '消耗1颗宝石',
    'homeNameChoiceGemInsufficient': '宝石不足，将使用默认名称开始。',
    'homeGameSessionsLoadFailed': '加载游戏列表失败。',
    'homeGameSlotFullTitle': '游戏槽位已满',
    'homeGameSlotFullContent': '请选择要删除的游戏。',
    'homeGameSlotLabel': '槽位',
    'homeGameDeleteTitle': '删除游戏',
    'homeGameDeleteConfirm': '删除「{title}」？\n所有进度将丢失。',
    'homeGameDeleteFailed': '删除失败。',
    'homeContentPlayAlone': '单人游戏',
    'homeContentPlayMulti': '多人游戏',
    'homeContentPlayMultiSubtitle': '实时最多10人',
    'homeContentReport': '举报',
    'blockContentAction': '屏蔽此内容',
    'blockAuthorAction': '屏蔽此作者',
    'blockUserAction': '屏蔽此用户',
    'blockConfirmTitle': '屏蔽',
    'blockContentConfirmDesc': '被屏蔽的内容将从列表中隐藏。要继续吗？',
    'blockUserConfirmDesc': '被屏蔽用户的内容将从列表中隐藏，其聊天消息也会被隐藏。要继续吗？',
    'blockSuccessMessage': '已屏蔽。',
    'blockFailed': '屏蔽失败。',
    'homeFeaturedTitle': '🏆 今日精选',
    'homeTrendingTitle': '🔥 热门内容',
    'homeTrendingPlays': ' 次游玩',
    'homeRecentSearchesTitle': '最近搜索',
    'homeRecentSearchesClearAll': '全部清除',
    'homePopularKeywordsTab': '热门关键词',
    'homeAuthorRankingsTab': '作者排行',
    'homePopularKeywordsNoData': '暂无热门关键词数据。',
    'homeAuthorRankingsNoData': '暂无作者排行数据。',
    'homeAuthorWorksLabel': '作品',
    'homeResumeSectionTitle': '▶ 继续游戏',
    'homeEmptySlotLabel': '空槽位',
    'homeTurnsProgress': '回合',
    'homeSearchResultsError': '搜索时发生错误。',
    'homeSearchResultsEmpty': '未找到相关结果。',
    'homeDailyRewardTitle': '每日登录奖励',
    'homeDailyRewardButton': '领取20金币',
    'homeDailyRewardSuccess': '获得20金币！',
    'homeDailyRewardAlreadyClaimed': '今日奖励已领取。',
    'homeDailyRewardClaimed': '已签到',
    'homeMissionBanner': '今日任务',
    'missionDailySection': '每日任务',
    'missionAchievementSection': '成就任务',
    'missionAttendance': '每日签到',
    'missionPlayTurns': '游玩{target}回合',
    'missionAdWatch': '观看广告',
    'missionFirstContent': '发布首个内容',
    'missionViral90': '达成爆款期待作(90分以上)',
    'missionPhoneVerify': '手机号认证',
    'missionTutorialSection': '新手教程',
    'missionFirstSinglePlay': '首次单人游戏',
    'missionFirstMultiPlay': '首次多人游戏',
    'missionFirstContentCreate': '首次创作作品',
    'missionFirstImageGen': '首次生成图片',
    'missionFirstBgmGen': '首次生成音乐',
    'missionClaim': '领取',
    'missionDone': '完成',
    'missionGo': '前往',
    'homeFirstContentBanner': '发布您的第一个内容获得100金币！',
    'home90ScoreBanner': '达成爆款期待作（90分以上）获得200金币！',
    'homeMyWorksSectionTitle': '✏️ 我的作品',
    'homeFeaturedNoData': '暂无精选内容。',
    'homeFeaturedEvalScore': '★ AI评分:',
    'homeTrendingNoData': '当前暂无热门内容。',
    'homeRecentContentsTitle': '新上架作品',
    'homeRecentNoData': '暂无新上架作品。',
    'homeRecentLoadFailed': '无法加载新作品。',
    'homeFeaturedLoadFailed': '加载数据失败。',
    'homeTrendingLoadFailed': '加载热门内容失败。',
    'homeDetailsBadge': '详情',
    'homeUpdateAvailableTitle': '更新提示',
    'homeUpdateAvailableBody': '有新版本可用，是否更新？',
    'homeUpdateRequiredBody': '当前版本已不再受支持，请更新后继续使用。',
    'homeUpdateLaterButton': '稍后',
    'homeUpdateNowButton': '更新',
    // Auth
    'authTagline': 'AI创作的视觉小说',
    'authGoogleButton': '使用Google继续',
    'authAppleButton': '使用Apple继续',
    'authDividerText': '或',
    'authEmailButton': '邮箱登录',
    'authPhoneButton': '手机号登录',
    'authAutoLoginLabel': '自动登录',
    'authAnonymousButton': '🛠 本地测试（匿名）',
    'authTermsText': '注册即表示您同意服务条款和隐私政策。',
    'authDuplicateAccountTitle': '账户已存在',
    'authDuplicateAccountContent':
        '此社交账户{emailStr}已以其他方式注册。\n\n请使用原始方式登录以关联社交账户。',
    'authDuplicateLinkButton': '邮箱登录',
    'authSocialLinked': '社交账户已关联。',
    'authOnboardingTitle': '账户设置',
    'authOnboardingSubtitle': '您可以随时在个人页面完成此设置。',
    'authOnboardingLater': '稍后',
    'authOnboardingPhoneTitle': '手机验证',
    'authOnboardingPhoneSubtitle': '商店付款必须验证',
    'authPhoneFormat': '+8613012345678（E.164格式）',
    'authOtpLabel': '6位验证码',
    'authOtpSendButton': '发送验证码',
    'authOtpConfirmButton': '验证',
    'authOnboardingAdultTitle': '年龄验证',
    'authOnboardingAdultSubtitle': '成人内容必须验证',
    'authAdultVerifyTitle': '年龄验证',
    'authAdultVerifyContent': '您是否已满18岁并同意访问成人内容？',
    'authAdultVerifyNo': '否',
    'authAdultVerifyYes': '同意',
    'authAdultVerifyFailed': '年龄验证失败，请重试。',
    'authNicknameTitle': '欢迎！🎉',
    'authNicknameContent': '请输入您的昵称。',
    'authNicknamePlaceholder': '昵称（最多12个字符）',
    'authNicknameStartButton': '开始',
    'authBirthDateLabel': '出生日期',
    'authBirthDateHint': '请选择您的出生日期',
    'authBirthDateUnder14': '只有14岁以上的用户才能注册。',
    'authBirthDateRequired': '请输入您的出生日期。',
    'authTermsCheckboxLabel': '我同意服务条款和隐私政策。',
    'authTermsRequiredError': '您必须同意条款才能注册。',
    'authAdultVerifyMethodTitle': '选择年龄验证方式',
    'authAdultVerifyPassButton': '手机实名认证（PASS）',
    'authAdultVerifyCardButton': '信用卡验证',
    'authAdultVerifyConfirmButton': '确认验证完成',
    'authAdultVerifyPendingSubtitle': '完成验证后，请点击下方按钮。',
    'authEmailLoginTitle': '邮箱登录',
    'authEmailSignupTitle': '邮箱注册',
    'authEmailLabel': '邮箱',
    'authPasswordLabel': '密码',
    'authSigninButton': '登录',
    'authSignupButton': '注册',
    'authSwitchToSignup': '没有账户？→ 注册',
    'authSwitchToSignin': '已有账户？→ 登录',
    'authEmailNotFound': '未找到账户。',
    'authWrongPassword': '邮箱或密码错误。',
    'authEmailAlreadyInUse': '该邮箱已被使用。',
    'authInvalidEmail': '邮箱格式不正确。',
    'authWeakPassword': '密码至少需要6个字符。',
    'authTooManyRequests': '尝试次数过多，请稍后再试。',
    'authGenericError': '发生错误。',
    'authEmailCodeSent': '验证码已发送至{email}。',
    'authEmailCodeInvalid': '验证码不正确。',
    'authEmailCodeResend': '重新发送',
    'emailSpamCheckNotice': '如果未收到验证邮件，请检查您的垃圾邮件箱。',
    'authPhoneLoginTitle': '手机号登录',
    'authPhoneFormatNote': '请包含国家代码，例如：+8613012345678',
    'authPhoneOtpSent': '验证码已发送至{phone}。',
    'authPhoneRetry': '重新输入号码',
    'authRegistrationError': '注册时发生服务器错误。',
    'authDefaultUsername': '新用户',
    'authLinkEmailTitle': '同时使用邮箱登录',
    'authLinkEmailSubtitle': '为{email}设置密码后，也可以用邮箱登录。',
    'authLinkEmailSetButton': '设置密码',
    'authPasswordConfirmLabel': '确认密码',
    'authPasswordMismatch': '密码不匹配。',
    // Profile
    'profileAppbarTitle': '个人中心',
    'profileMyPageTitle': '个人',
    'profileMyPageSubtitle': '资料、年龄验证、账户删除',
    'profileLinkedAccountsTitle': '关联账户',
    'profileLinkedAccountsSubtitle': 'Google · Apple · 邮箱 · 手机',
    'profileCreatorStudioTitle': 'PRO创作者工作室',
    'profileCreatorStudioSubtitle': '收益、结算申请',
    'profileCreatorStatusTitle': '创作者状态:',
    'profileCreatorPromotionCondition': '晋升条件',
    'profileNormalGrade': '普通用户',
    'profileCreatorGrade': '创作者',
    'profileProCreatorGrade': 'PRO创作者',
    'profileCreatorQualified': '已达到创作者资格！自动晋升。',
    'profileUsageTitle': '使用情况',
    'playChapter': '原作 第{p}/{c}回',
    'playStartTitle': '要怎么开始？',
    'playAsCanon': '以原作人物',
    'playAsOriginal': '以自创人物',
    'playNameHint': '主角名字',
    'playSearchHint': '搜索人物',
    'playStartChapter': '开始时间点',
    'playTogether': '一起游玩人数',
    'playStartButton': '开始',
    'playFreeActionHint': '自由行动 (10金币)',
    'playSend': '发送',
    'playInviteCode': '邀请码',
    'playCodeCopied': '已复制邀请码',
    'playJoinTitle': '请选择你的主角',
    'playJoinButton': '加入',
    'playConflict': '有人先行动了，请重试',
    'playNotReady': '原作资料库仍在构建中',
    'playFailed': '无法生成场景',
    'playRefresh': '刷新',
    'canonCreateTitle': '用原文创作',
    'canonTitleHint': '标题',
    'canonSynopsisHint': '简介 (可选)',
    'canonTextHint': '请粘贴原文',
    'canonAdult': '成人内容',
    'canonCreateButton': '构建资料库',
    'canonBuilding': '正在构建资料库，根据长度需要几分钟到几十分钟',
    'canonReady': '{chapters}回 · 人物 {characters}人',
    'canonFailed': '资料库构建失败',
    'canonRebuild': '重新构建',
    'canonCards': '人物卡片',
    'canonFaction': '所属',
    'canonDescription': '介绍',
    'canonSave': '保存',
    'canonSaved': '已保存',
    'canonMyWorks': '我的原作',
    'adminSelfModelTitle': '使用自有模型（管理员）',
    'adminSelfModelNotConfigured': '服务器未配置自有模型',
    'adminSelfModelUnreachable': '自有模型的电脑已关机，在此期间使用默认模型',
    'adminSelfModelModelMissing': '电脑已开机，但模型尚未下载',
    'adminSelfModelReady': '{model} 已就绪。开启后你的游戏 AI 将使用此模型',
    'adminSelfModelExtras': '图像 {image} · 语音 {voice}',
    'adminSelfModelStateReady': '已就绪',
    'adminSelfModelStateOff': '已关闭',
    'adminSelfModelStateNotSet': '未设置',
    'profileUsageSubtitle': '每日AI功能使用限额状态',
    'profileTransactionsTitle': '交易记录',
    'profileTransactionsSubtitle': '金币、宝石、购买记录',
    'profileLanguageSettingsTitle': '语言设置',
    'profileLanguageSettingsSubtitle': 'UI语言、AI文本语言',
    'profileSettingsSubtitle': '语言、通知、音量',
    // Store
    'storeAppbarTitle': '商店',
    'storeGemShopTab': '宝石商店',
    'storeUiSetTab': 'UI套装',
    'storeSfxSetTab': '音效套装',
    'storeBgmSetTab': 'BGM套装',
    'storeCharBgmTab': '角色BGM',
    'storeVoiceConceptTab': '语音概念',
    'storePhoneRequiredTitle': '需要手机验证',
    'storePhoneRequiredContent': '付款需要手机验证。\n请在个人资料 > 关联账户中验证。',
    'storePurchaseConfirmTitle': '购买',
    'storePurchaseGemLabel': '{amount}宝石',
    'storePurchaseCoinLabel': '{amount}金币',
    'storePurchaseConfirmContent': '用{cashCost}现金购买{label}吗？',
    'storePurchaseButton': '购买',
    'storePurchaseSuccess': '购买完成！',
    'storePurchaseFailed': '购买失败。',
    'storeAdSectionTitle': '🎥 看广告获得金币',
    'storeGemExchangeTitle': '🔄 宝石 → 金币（1宝石 = 50金币）',
    'storeGemPackagesTitle': '💎 宝石套餐',
    'storeRefundPolicyNotice': '购买后7天内未使用可退款（查看详情）',
    'storeTestModeNotice': '测试支付模式。不会实际扣款，仅支持测试卡。',
    'storeProSubscriptionTitle': '👑 PRO订阅',
    'storeProCashStoreTitle': '💰 PRO创作者FAM商店',
    'storeProCashStoreSubtitle': '使用内容收益现金购买宝石/金币。',
    'storeAdWatchTitle': '每个广告10金币',
    'storeAdWatchRemaining': '今日剩余{count}次（每日最多3次）',
    'storeAdWatchButton': '观看广告',
    'storeAdRewardGranted': '🎉 获得10金币！',
    'storeExchangeGemsOwned': '拥有宝石',
    'storeExchangeGemsHint': '要兑换的宝石数量',
    'storeExchangeGemsSuffix': '宝石',
    'storeExchangeButton': '兑换',
    'storeExchangeInvalidAmount': '请输入有效的宝石数量。',
    'storeExchangeSuccess': '兑换完成！',
    'storeExchangeFailed': '兑换失败。',
    'storeNoProducts': '暂无可用商品。',
    'storeNoShopItems': '暂无可用物品。',
    'storeShopItemOwned': '已拥有',
    'storeProductBestLabel': '最佳',
    'storeProSubscriptionButton': '订阅PRO',
    'storeProSubscribed': 'PRO已激活',
    'storeProSubscribedDetail': '享受包括去广告在内的所有权益',
    'storeProSubscriptionPrice': '¥29/月·无广告及更多',
    'storeShopItemPurchaseConfirm': '💎 花费{gemCost}宝石购买吗？',
    // Creator
    'creatorAppbarTitle': '创作工作室',
    'creatorNewContentButton': '新建',
    'creatorSlotLimitWarning': '内容槽位已用{used}/{max}。删除现有内容以新建。',
    'creatorMyWorksTitle': '我的作品',
    'creatorNoWorksTitle': '还没有作品。',
    'creatorNoWorksSubtitle': '创建您的第一个作品！',
    'creatorFirstContentBonus': '首次发布获得100金币，达到评分90再获+200金币。',
    'creatorSlotFullTitle': '槽位已满',
    'creatorSlotFullContent': '所有槽位已满。\n请删除现有内容后再新建。',
    'creatorDuplicateTitle': '无法复制',
    'creatorDuplicateSlotFull': '槽位已满（{used}/{max}）。\n请先删除内容。',
    'creatorDuplicateSuccess': '已复制「{title}」。',
    'creatorDuplicateFailed': '复制失败。',
    'creatorStatusDraft': '草稿',
    'creatorStatusSaved': '已保存',
    'creatorStatusRegistered': '已注册',
    'creatorStatusPublished': '已发布',
    'creatorStatusCheckNeeded': '需要审核',
    'creatorStatusEvalScore': '评分',
    'creatorStatusExtracting': '提取中',
    'creatorMenuUnpublish': '取消发布',
    'creatorMenuPublish': '发布',
    'creatorMenuCopyLink': '复制链接',
    'creatorMenuDuplicate': '复制',
    'creatorMenuDelete': '删除',
    'creatorDeleteConfirmTitle': '删除作品',
    'creatorDeleteConfirmContent': '删除「{title}」吗？',
    'creatorDeleteWarning': '⚠️ 此内容的封面和角色图片无法重复使用，保存期结束后将自动删除。',
    'creatorDeleteSuccess': '已删除。',
    'creatorDeleteFailed': '删除失败。',
    'creatorPublishConfirmTitle': '发布',
    'creatorPublishConfirmContent': '发布「{title}」吗？',
    'creatorPublishButton': '发布',
    'creatorPublishSuccess': '已发布。',
    'creatorPublishFailed': '发布失败。',
    'creatorUnpublishConfirmTitle': '取消发布',
    'creatorUnpublishConfirmContent': '取消发布「{title}」吗？',
    'creatorUnpublishButton': '取消发布',
    'creatorUnpublishSuccess': '已设为私密。',
    'creatorUnpublishFailed': '取消发布失败。',
    'creatorLinkCopied': '已复制。',
    'creatorWorksLoadFailed': '加载作品失败。',
    // Gameplay
    'gameEndConfirmTitle': '结束游戏',
    'gameEndConfirmContent': '现在结束可以查看正典匹配率。\n确定要结束吗？',
    'gameContinuePlaying': '继续游戏',
    'gameEndButton': '结束',
    'gameGenericError': '发生错误。',
    'gameMatchRateTitle': '正典匹配率',
    'gameHintTitle': '💡 提示',
    'gameHintInsufficientCoin': '金币不足。',
    'gameHintFailed': '无法获取提示。',
    'gameChoiceConservative': '🟢 保持',
    'gameChoiceProgressive': '🔴 变化',
    'gameChoiceMovement': '➡️ 移动',
    'gameChoiceCost': '🪙3',
    'gameHintCost': '🪙2',
    'gameTtsCost': '🪙5',
    'gameCustomInputHint': '自定义输入（🪙10）',
    'gameStylePickerTitle': '选择风格',
    'gameStyleAnime': '动漫',
    'gameStyleWebtoon': '漫画',
    'gameStyleSemiRealistic': '半写实',
    'gameStyleRealistic': '写实',
    'gameStyleComics': '美式漫画',
    'gameStyleDiorama': '绘画',
    'gameStyleGameCg': '游戏CG',
    'gameStylePixelArt': '像素风',
    'gameImageGenTitle': '场景图片生成',
    'gameVideoGenTitle': '场景视频生成',
    'gameMediaGenConfirmContent': '将消耗 {cost} 宝石。\n生成后24小时内可下载和查看。\n是否继续？',
    'gameImageGenFailed': '图片生成失败。',
    'gameVideoGenFailed': '生成失败',
    'gameVideoGenErrorContent': '视频生成失败。\n宝石已自动退还。',
    'gameLoadingText': 'AI正在继续故事...',
    'gameInsufficientGem': '宝石不足。去商店吗？',
    'gameInsufficientCoin': '金币不足。去商店吗？',
    'gameStorePopupTitle': '提示',
    'gameStorePopupCharge': '充值',
    'gameRateLimitError': '请求超出限制，请稍后再试。',
    'gameDailyLimitReached': '今日的游玩次数已用完，请明天继续。',
    'gameFirstPolicyRejected': '其他玩家先行提交。',
    'gamePermissionDenied': '权限被拒绝。',
    'gameNetworkError': '发生网络错误。',
    'gameRatingDialogTitle': '喜欢这个故事吗？',
    'gameRatingLater': '稍后',
    'gameVideoMaxTime': '最多5分钟...',
    'gameMultiWaiting': '等待其他玩家...',
    'gameMultiWaitingCount': '{count}/{total} 已提交',
    'gameClearTitle': '游戏通关！',
    'gameClearContinue': '继续自由游玩',
    'gameFreePlayBadge': '自由游玩',
    'gameFreePlayCost': '5金币',
    'gameDebugTitle': '🛠 调试信息',
    'gameDebugButton': '调试',
    'gameDebugTimePlaceSection': '时间/地点',
    'gameDebugUnset': '未设置',
    'gameDebugEventsSection': '事件状态',
    'gameDebugCharSection': '角色状态',
    'gameDebugAudioSection': '音频',
    'gameConflictHostText': '主机的选择决定结果。',
    'gameConflictMajorityText': '所有人提交后，得票最多的选择确定。',
    'gameConflictFirstText': '第一个提交的选择确定。',
    'gameTtsNotSupported': '没有可播放的语音。',
    'gameMultiExpelVoteTitle': '发起驱逐投票',
    'gameMultiExpelVoteContent': '要将 {nickname} 从队伍驱逐吗？',
    'gameMultiExpelVoteButton': '驱逐投票',
    'gameMultiSceneProcessing': '感知世界变化中...',
    'gameMultiSceneLoading': '正在加载首个画面...',
    'gameMultiSceneGenerating': '场景生成中...',
    'gameMultiModeSolo': '单人模式',
    'gameMultiModeIndividual': '个人行动模式',
    'gameMultiStatusSingle': '单人模式',
    'gameMultiStatusMulti': '多人模式（{count}人）',
    'gameMultiPartySubmit': '队伍提交 {count}/{total}',
    'gameMultiProcessingStart': '处理开始中...',
    'gameMultiActionSubmitted': 'LIV-AY正在准备下一个场景...',
    'gameMultiWaitingFor': '等待中: {members}',
    'gameMultiCustomInputHint': '自定义输入（🪙10）',
    'gameMultiReturnToParty': '返回队伍',
    'gameMultiSwitchToSolo': '切换单人',
    'gameMultiInactiveError': '游戏未处于活动状态，请刷新。',
    'gameMultiPartyPaused': '由于多次无响应，队伍已暂停。提交行动后将恢复。',
    'gameMultiRoomEndedTitle': '游戏结束',
    'gameMultiRoomEndedMessage': '该房间的游戏已结束，将返回主页。',
    'gameMultiExitMenuTitle': '退出',
    'gameMultiChatTitle': '聊天',
    'gameMultiContactsTitle': '通讯录',
    'gameMultiContactsPlayers': '玩家',
    'gameMultiContactsNpcs': '登场人物',
    'gameMultiContactsEmpty': '尚未出现任何人物。',
    'gameMultiExitTemporary': '暂时退出',
    'gameMultiExitTemporaryDesc': '游戏将继续进行，之后可以重新进入。',
    'gameMultiExitEnd': '结束游戏',
    'gameMultiExitEndDesc': '结束游戏并从存档中删除。',
    'gameMultiExitEndConfirmTitle': '要结束游戏吗？',
    'gameMultiExitEndConfirmMessage': '游戏将结束并从存档中删除。',
    'gameMultiExitLeave': '退出游戏',
    'gameMultiExitLeaveDesc': '退出队伍，游戏将继续进行。',
    'gameMultiExitLeaveConfirmTitle': '要退出游戏吗？',
    'gameMultiExitLeaveConfirmMessage': '退出队伍后将无法重新加入。',
    // Media Library
    'mediaAppbarTitle': '媒体库',
    'mediaTabAll': '全部', 'mediaTabImage': '图片',
    'mediaTabVideo': '视频', 'mediaTabCharacter': '角色',
    'mediaTabCover': '封面',
    'mediaLoadFailed': '加载媒体失败。',
    'mediaExpiryExpired': '已过期',
    'mediaExpiryHoursLeft': '小时后',
    'mediaExpiryMinutesLeft': '分钟后',
    'mediaSavedToGallery': '已保存到相册。',
    'mediaDownloadFailed': '下载失败。',
    'mediaStampPreparing': '正在添加 AI 标识，请稍候。',
    'mediaDeleteConfirmTitle': '删除媒体',
    'mediaDeleteConfirmImage': '删除此图片吗？',
    'mediaDeleteConfirmVideo': '删除此视频吗？',
    'mediaDeleteSuccess': '已删除。',
    'mediaDeleteFailed': '删除失败。',
    'mediaApplyCover': '封面',
    'mediaApplyCharacter': '角色图片',
    'mediaApplyConfirm': '将此图片应用为{typeLabel}吗？',
    'mediaApplyButton': '应用',
    'mediaApplySuccess': '已应用为{typeLabel}。',
    'mediaApplyFailed': '应用失败。',
    'mediaDetailOpenVideo': '打开视频',
    'mediaDetailCopyUrl': '复制URL',
    'mediaDetailDownload': '保存',
    'mediaUrlCopied': 'URL已复制。',
    'mediaEmptyStateTitle': '暂无生成的媒体。',
    'mediaEmptyStateSubtitle': '在游戏过程中生成图片/视频。',
    // UGC
    'ugcAppbarTitleNew': '创建新故事',
    'ugcAppbarTitleEdit': '编辑作品',
    'ugcSaveTooltip': '保存草稿',
    'ugcSaving': '保存中...',
    'ugcSavePublishedTooltip': '保存更改',
    'ugcUnlockEditTooltip': '修改作品',
    'ugcDeleteTooltip': '删除作品',
    'ugcTitleLabel': '内容标题',
    'ugcTitleHint': '例：月光下的骑士',
    'ugcSynopsisLabel': '简介',
    'ugcSynopsisHint': '输入一段激发兴趣的简短描述。',
    'ugcContextLabel': '世界观（背景设定）',
    'ugcContextHint': '详细描述世界观和背景。最少{min}个字符。',
    'ugcNsfwLabel': '成人(NSFW)内容',
    'ugcNsfwDesc': '如果作品包含色情或暴力内容，请打开此选项。',
    'ugcEraLabel': '时代/时期',
    'ugcEraHint': '例：中世纪、近未来反乌托邦、现代中国',
    'ugcCoverImageExistingButton': '重新生成（💎1~3）',
    'ugcCoverImageNewButton': '生成封面(💎1~3)',
    'ugcStructureExtractionSubtitle': '从原始故事中提取人物和事件',
    'ugcEpisodeGenerationSubtitle': '撰写新剧集并提取人物和事件',
    'ugcWhatIfSectionTitle': '如果.. (What if) / 续集',
    'ugcWhatIfSectionHint': '更改设定或续写故事。建议先复制内容再进行。',
    'ugcWhatIfButton': '如果..',
    'ugcSequelButton': '撰写续集',
    'ugcWhatIfDuplicateRecommend': '已登记的作品将在副本上进行以保留原作。',
    'ugcWhatIfChangeHint': '输入想更改的设定（例：背景改为现代都市，主角改为警探）',
    'ugcWhatIfEventsAction': '重构事件 💎1',
    'ugcWhatIfStoryAction': '重写故事 💎2',
    'ugcWhatIfEventsDone': '已根据更改设定重构事件。',
    'ugcWhatIfStoryDone': '故事已按新设定重写。',
    'ugcWhatIfError': '处理失败，请稍后重试。',
    'ugcSequelHint': '输入延续或改变的设定（例：10年后，主角已退休）',
    'ugcSequelAction': '撰写续集 💎2',
    'ugcSequelDone': '续集草稿已生成。可通过结构提取补全场景结构。',
    'error_CONTENT_LOCKED_DUPLICATE_FIRST': '已登记的作品无法编辑，请在复制本上进行。',
    'error_WHATIF_DRAFT_REQUIRED': '请先重构事件。',
    'error_WHATIF_AI_PARSE_FAILED': 'AI响应处理失败，请重试。',
    'ugcFreeExtractButton': '免费提取',
    'ugcExtractingButton': '分析中...',
    'ugcPaidExtractButton': '精密提取(💎2)',
    'ugcEpisodeGenerateButton': '生成剧集(💎1)',
    'ugcEpisodeNextButton': '下一集(💎1)',
    'ugcEpisodeDirectionHint': '输入下一集的方向（可选）',
    'ugcEpisodeGenerating': '正在生成剧集...',
    'ugcEpisodeExtracting': '正在提取事件...',
    'ugcEpisodeListTitle': '剧集列表',
    'ugcEpisodeLabel': '剧集',
    'ugcEpisodeConfirmGenerate': '使用1颗宝石生成剧集。',
    'ugcEpisodeGemInsufficient': '宝石不足（需要1颗宝石）',
    'ugcContextHasNoEvents': '需要精密提取后才能继续。',
    'ugcContextAutoFreeExtract': '免费提取后继续。',
    'ugcSynopsisMinError': '请输入至少10个字符的简介。',
    'ugcExtractionFastDesc': '快速分析，无需宝石',
    'ugcExtractionPrecisionDesc': '场景级分析，推荐用于长篇小说',
    'ugcParticipantsHeader': '玩家设置',
    'ugcMaxPlayersLabel': '最大玩家数量',
    'ugcPlayersSuffix': ' 人',
    'ugcGameModeLabel': '游戏模式',
    'ugcGameModeRealtime': '实时',
    'ugcGameModeTurn': '回合制',
    'ugcTurnLimitLabel': '回合时间限制',
    'ugcTimeoutChangeLabel': '超时处理',
    'ugcTimeoutChangeNone': '无',
    'ugcTimeoutChangeMinor': '轻微',
    'ugcTimeoutChangeModerate': '中等',
    'ugcTimeoutChangeDrastic': '剧烈',
    'ugcGameRulesLabel': '游戏规则',
    'ugcGameRulesHint': '输入多人游戏规则、禁止行为、特殊规则等。',
    'ugcLateJoinLabel': '中途加入',
    'ugcPartyLimitLabel': '队伍人数',
    'ugcPartySoloPlay': '单人游戏',
    'ugcPartyMembersSuffix': ' 名',
    'ugcPartyChangeLabel': '游戏中更换队伍',
    'ugcIndividualActivityLabel': '个人行动',
    'ugcIndividualActivityDesc': '每个队伍处理独立事件。',
    'ugcTempSoloLabel': '允许临时单人',
    'ugcTempSoloDesc': '队伍成员可以临时单独行动。',
    'ugcCharacterSelectionLabel': '角色选择',
    'ugcCharacterSelectionPlayer': '玩家选择',
    'ugcCharacterSelectionRandom': '随机',
    'ugcCharacterPublicLabel': '昵称公开',
    'ugcCharactersSection': '角色',
    'ugcCountSuffix': '',
    'ugcRelationshipsSection': '关系',
    'ugcEventsSection': '事件',
    'ugcAudioSection': '🎵 音频设置',
    'ugcEvalButton': '评估作品',
    'ugcFloatingTop': '顶部',
    'ugcFloatingCharacters': '人物',
    'ugcFloatingRelations': '关系',
    'ugcFloatingEvents': '事件',
    'ugcFloatingRegister': '注册',
    'ugcValidationTitleEmpty': '请输入内容标题。',
    'ugcValidationCharName': '请输入角色{index}的名字。',
    'ugcValidationSynopsisShort': '简介至少需要{min}个字符。（当前：{current}）',
    'ugcValidationContextShort': '世界观至少需要{min}个字符。（当前：{current}）',
    'ugcTimeLimitUnlimited': '无限制',
    'ugcTimeLimitMinSuffix': ' 分钟',
    'ugcTimeLimitHourSuffix': ' 小时',
    'ugcTimeReevalNow': '现在可以重新评估',
    'ugcTimeMinutesAfter': '{min}分钟后（{time}）',
    'ugcTimeHoursAfter': '{h}小时{m}分钟后（{time}）',
    'ugcUnownedItemsTitle': '包含未购买物品',
    'ugcUnownedItemsDesc': '部分音频物品未购买。\n排除不可用物品后继续吗？',
    'ugcUnownedItemsExclude': '排除并继续',
    'ugcDraftFoundTitle': '正在编写的作品',
    'ugcDraftFoundDesc': '存在正在编写的作品。是否继续编辑？',
    'ugcDraftFoundResume': '继续编写',
    'ugcDraftFoundNew': '新建',
    'ugcDeleteTitle': '删除作品',
    'ugcDeleteContent': '删除此作品吗？\n此操作无法撤销。',
    'ugcDeleteWarning': '⚠️ 封面和角色图片无法重复使用，保存期结束后将自动删除。',
    'ugcDeleteSuccess': '作品已删除。',
    'ugcCoverPickerTitle': '选择封面图片',
    'ugcCoverPickerEmpty': '暂无封面图片。',
    'ugcCoverGenTitle': '生成封面图片',
    'ugcCoverGenCharacters': '登场角色',
    'ugcCoverGenMaxChars': '（最多4个）',
    'ugcCoverGenStyleLabel': '风格',
    'ugcCoverGenGenerate': '生成',
    'ugcCharImageGenStyleSelect': '选择风格',
    'ugcCharCloseupKeepStyleHint': '将保持原角色和原画风不变。',
    'ugcAdultGenNoRefundNotice':
        '⚠️ 允许成人内容将绕过图片安全准则。若AI模型自身审查拒绝生成，宝石将不予退还。',
    'ugcCharImageGenLoading': '正在生成图片...',
    'ugcCharImageModTitle': '修改角色图片',
    'ugcCharImageModQuestion': '修改角色图片吗？',
    'ugcCharImageModButton': '修改',
    'ugcMediaLibError': '加载媒体库失败。',
    'ugcExtractExistingDisabled': '已注册的作品无法修改。',
    'ugcExtractNoTitle': '请先输入内容标题。',
    'ugcExtractSynopsisShort': '简介至少需要{min}个字符。',
    'ugcExtractContextShort': '世界观至少需要{min}个字符。',
    'ugcExtractOverlapTitle': '覆盖结构',
    'ugcExtractOverlapContent': '用AI提取结果替换当前角色、关系和事件。\n现有剧集将被删除。\n结果将自动保存。',
    'ugcContextEditWarning': '直接修改原文可能导致已提取的结构或已生成剧集的位置信息错位。',
    'ugcExtractButton': '提取',
    'ugcExtractResultSaved': '提取结果已保存。',
    'ugcExtractError': '结构提取失败。',
    'ugcExtractErrorDialogTitle': '提取错误',
    'ugcExtractCancelConfirmTitle': '正在提取',
    'ugcExtractCancelConfirmMessage': '详细提取正在进行中。可以让它在后台继续，或取消提取。',
    'ugcExtractCancelWaitButton': '继续等待',
    'ugcExtractBackgroundButton': '在后台继续',
    'ugcExtractStopButton': '中断提取',
    'ugcExtractNoRefundNotice': '正在执行的AI调用无法取消，中断提取也不会退还宝石。',
    'ugcExtractPaidTitle': '精密提取',
    'ugcExtractPaidConfirmExisting': '当前内容将被AI结果替换。\n现有剧集将被删除。\n结果将自动保存。\n将消耗2宝石。',
    'ugcExtractPaidConfirmNew': '将进行场景级精密分析。\n结果将自动保存。\n将消耗2宝石。继续吗？',
    'ugcExtractPaidButton': '提取(💎2)',
    'ugcExtractProgressAnalyzingScenes': '正在分析场景…',
    'ugcExtractProgressAnalyzingFlow': '正在分析故事流程…',
    'ugcExtractProgressAnalyzingRelations': '正在整理事件关系…',
    'ugcExtractProgressTitle': '精密分析中',
    'ugcExtractProgressCharUnit': ' 字符',
    'ugcExtractProgressSceneUnit': ' 场景',
    'ugcExtractCompleteTitle': '分析完成',
    'ugcExtractCompleteMessage': '已保存{events}个事件、{chars}个角色。',
    'ugcExtractWarningTitle': '提取完成',
    'ugcExtractWarningDesc': 'AI提取结果已应用到表单。',
    'ugcExtractPaidError': '精密提取失败。',
    'ugcGemInsufficient': '宝石不足。（需要1宝石）',
    'ugcExtractPaidGemInsufficient': '宝石不足。（需要2宝石）',
    'ugcEvalErrorScoreTooLow': '评分低于60，请查看重新评估时间。',
    'ugcEvalErrorNetwork': '发生网络错误。',
    'ugcAutoSaveError': '自动保存失败。',
    'ugcSaveError': '保存内容失败。',
    'ugcCharIdError': '获取角色ID失败。',
    'ugcContentLoadError': '加载内容失败。',
    'ugcImageGenError': '图片生成失败。',
    'ugcRegisterSuccess': '已注册为私密。',
    'ugcRegisterError': '注册失败。',
    'ugcAutoSaveSuccess': '自动保存成功。',
    'ugcLeaveConfirmTitle': '离开',
    'ugcLeaveConfirmMessage': '有未保存的修改。\n要保存并离开作品创作界面吗？',
    'ugcLeaveConfirmMessageWithRestore': '有未保存的修改。\n可以恢复到编辑前的状态，或保存当前状态后离开。',
    'ugcRestoreSnapshotButton': '恢复',
    'ugcLeaveWithoutSaveButton': '保存并离开',
    'ugcEpisodeDeleteTooltip': '删除剧集',
    'ugcEpisodeDeleteTitle': '删除',
    'ugcEpisodeDeleteConfirm': '删除剧集将同时从上下文中移除相关内容。\n确定删除吗？',
    'ugcEpisodeDeleteSuccess': '剧集已删除。',
    'ugcEpisodeDeleteError': '删除剧集失败。',
    'ugcEpisodeRegenerateTooltip': '重新生成剧集',
    'ugcEpisodeRegenerateTitle': '重新生成',
    'ugcEpisodeRegenerateConfirm': '使用1颗宝石重新生成此剧集。',
    'ugcEpisodeRegenerateHint': '请输入希望调整的方向（可选）',
    'ugcEpisodeRegenerateSuccess': '剧集已重新生成。',
    'ugcSavePublishedTitle': '保存更改',
    'ugcSavePublishedDesc': '编辑已发布的作品将使其变为已保存并取消发布。继续吗？',
    'ugcSavePublishedButton': '保存',
    'ugcSavePublishedSuccess': '已保存。发布已取消。',
    'ugcUnlockEditTitle': '修改作品',
    'ugcUnlockEditDesc': '选择修改将解除注册。要继续吗？',
    'ugcUnlockEditButton': '修改',
    'ugcCharNameHint': '角色名称',
    'ugcGenderLabel': '性别',
    'ugcGenderUnknown': '未指定',
    'ugcGenderMale': '男',
    'ugcGenderFemale': '女',
    'ugcAgeGroupLabel': '年龄段',
    'ugcAgeGroupUnknown': '未知',
    'ugcAgeGroupChild': '儿童',
    'ugcAgeGroupTeen': '青少年',
    'ugcAgeGroupYoungAdult': '青年',
    'ugcAgeGroupAdult': '成人',
    'ugcAgeGroupMiddle': '中年',
    'ugcAgeGroupOld': '老年',
    'ugcVoiceSettingsTitle': '语音设置（TTS）',
    'ugcVoiceToneLabel': '音调',
    'ugcVoiceToneEnergetic': '活泼',
    'ugcVoiceToneCold': '冷淡',
    'ugcVoiceToneAffectionate': '温暖',
    'ugcVoiceToneSickly': '病弱',
    'ugcVoiceToneCalm': '平静',
    'ugcVoiceToneRough': '粗犷',
    'ugcVoiceToneNoble': '高贵',
    'ugcVoiceToneMysterious': '神秘',
    'ugcVoicePitchLabel': '音高',
    'ugcVoiceSpeedLabel': '语速',
    'ugcVoicePreviewButton': '试听语音',
    'ugcVoicePreviewTitle': '语音试听',
    'ugcVoicePreviewError': '语音试听失败。',
    'ugcVoicePitchUnsupported': '此设备不支持音高（音调）调节试听，将以默认音高播放。',
    'ugcEmotionBgmTitle': '情感BGM',
    'ugcEmotionJoy': '喜悦',
    'ugcEmotionAnger': '愤怒',
    'ugcEmotionSadness': '悲伤',
    'ugcEmotionPleasure': '愉悦',
    'ugcRequiredAppearanceLabel': '必须',
    'ugcPlayableLabel': '可操控',
    'ugcCharImageGenButtonNew': '生成角色图片（💎1）',
    'ugcCharImageGenButtonRegen': '重新生成图片（💎1）',
    'ugcBgmGenButtonNew': '生成主题BGM（💎2）',
    'ugcBgmGenButtonRegen': '重新生成（💎2）',
    'ugcCharBgmGenButtonNew': '生成角色BGM（💎2）',
    'ugcCharBgmGenButtonRegen': '重新生成（💎2）',
    'ugcCharCloseupGenTitle': '生成特写图片',
    'ugcCharCloseupGenButtonNew': '生成特写图片（💎1）',
    'ugcCharCloseupGenButtonRegen': '重新生成特写（💎1）',
    'ugcCharDeleteTooltip': '删除角色',
    'ugcCharMergeAction': '合并到其他角色',
    'ugcCharDeleteAction': '删除',
    'ugcCharMergeSelectTitle': '选择目标角色',
    'ugcCharMergeConfirmTitle': '合并角色',
    'ugcCharMergeConfirmBody':
        '将{a}合并到{b}。\n\n'
        '- {a}的称号、空缺信息和关系将转移到{b}。\n'
        '- 事件中对{a}的引用将替换为{b}。\n'
        '- {a}角色将被删除。\n\n'
        '此操作无法撤销。',
    'ugcCharMergeConfirmButton': '合并',
    'ugcCharMergeSuccess': '合并完成',
    'ugcCharMergeError400': '找不到角色信息。',
    'ugcCharMergeError403': '只能修改自己的作品。',
    'ugcCharMergeErrorNetwork': '发生错误，请重试。',
    'ugcCharMergeCandidatesTitle': '角色合并候选',
    'ugcCharMergeCandidatesDesc': '以下较短的名字被判断为下方全名的一部分。仅勾选的项目会合并为全名。',
    'ugcCharMergeCandidatesSkip': '跳过',
    'ugcCharMergeCandidatesApply': '应用合并',
    'ugcCharProtagonistMarker': '（主角）',
    'ugcBehavioralInfo': '行为信息',
    'ugcAddFieldButton': '添加字段',
    'ugcRelationshipAffection': '好感',
    'ugcRelationshipHostility': '敌意',
    'ugcRelationshipTrust': '信任',
    'ugcRelationshipFear': '恐惧',
    'ugcEventNameLabel': '事件名称',
    'ugcEventNameHint': '例：初次相遇',
    'ugcEventStageRange': '阶段范围',
    'stage_0': '未发生',
    'stage_1': '导入',
    'stage_2': '发展',
    'stage_3': '危机',
    'stage_4': '高潮',
    'stage_5': '结局',
    'stage_6': '结束',
    'ugcEventPriority': '优先级',
    'ugcEventTriggersTitle': '触发条件',
    'ugcEventTriggersEventStages': '事件阶段条件',
    'ugcEventTriggersEventResults': '事件结果条件',
    'ugcEventTriggersCharStates': '角色状态条件',
    'ugcEventTriggersCharRelations': '角色关系条件',
    'ugcEventTriggersCharLocations': '角色位置条件',
    'ugcEventTriggersTime': '时间条件',
    'ugcEventTriggersRequiredChars': '必须角色',
    'ugcEventTriggersForbiddenChars': '禁止角色',
    'ugcEventTriggersNoCondition': '无条件',
    'ugcTriggerCharDropdown': '角色',
    'ugcTriggerEventDropdown': '选择事件',
    'ugcTriggerTimeHint': '例：夜晚、早晨、夏天',
    'ugcTriggerLocationHint': '位置关键词',
    'ugcTriggerResultHint': '结果内容（200字）',
    'ugcTriggerMinLabel': '最小',
    'ugcTriggerMaxLabel': '最大',
    'ugcMainThemeBgm': '主题BGM',
    'ugcBgmNone': '无',
    'ugcBgmShopNote': '在商店购买BGM套装后可选择。',
    'ugcUnownedItemMsg': '「{name}」需要购买。',
    'ugcUnownedItemPriceLabel': '价格: 💎',
    'ugcUnownedItemPurchase': '购买',
    'ugcUnownedItemPurchaseSuccess': '购买完成！',
    'ugcUnownedItemPurchaseError': '购买失败。',
    'ugcMediaPickerTitle': '选择角色图片',
    'ugcIncludeAllMedia': '全部',
    'ugcContextOverLimitConfirm': '字数超出上限（{count}/{limit}），超出部分将被删除。是否继续？',
    'ugcMediaPickerEmpty': '暂无保存的角色图片。',
    'ugcCharNameEmpty': '无名称',
    'ugcEvalScoreTotal': '/ 100',
    'ugcEvalResultMasterpiece': '🏆 达到精选标准！',
    'ugcEvalResultPass': '✅ 符合注册资格',
    'ugcEvalResultFail': '❌ 不符合资格（低于60）',
    'ugcEvalScoreOriginality': '原创性',
    'ugcEvalScoreImmersion': '沉浸感',
    'ugcEvalScoreCharacter': '角色魅力',
    'ugcEvalScoreInteractivity': '互动性',
    'ugcEvalScoreSuffix': '分',
    'ugcEvalRegisterButton': '注册作品',
    'ugcEvalReasonLabel': '评估意见',
    // Character field labels
    'cf_intro': '简介',
    'cf_race': '种族',
    'cf_personality': '性格', 'cf_speechStyle': '说话方式',
    'cf_appearance': '外貌', 'cf_face': '脸部',
    'cf_bodyType': '体型', 'cf_skinTone': '肤色',
    'cf_atmosphere': '氛围', 'cf_job': '职业',
    'cf_secret': '秘密（故事）', 'cf_hidden': '秘密（AI）',
    'cf_forbidden': '绝对禁止', 'cf_talent': '才能',
    'cf_background': '背景', 'cf_goals': '目标',
    'cf_plans': '计划', 'cf_tasks': '任务',
    'cf_values': '价值观', 'cf_restrictions': '限制',
    'cf_desires': '欲望', 'cf_abilities': '能力',
    'cf_trauma': '创伤',
    // Character field hints
    'cfh_intro': '介绍角色的100字以内简介',
    'cfh_race': '例：人类、精灵、龙',
    'cfh_personality': '例：愤世嫉俗、分析型；温暖、热情',
    'cfh_speechStyle': '例：正式、随意、专业术语',
    'cfh_appearance': '例：红发、高个子、黑眼睛',
    'cfh_face': '例：锐利的眼神、温柔的印象',
    'cfh_bodyType': '例：纤细高挑',
    'cfh_skinTone': '例：白皙、小麦色',
    'cfh_atmosphere': '例：冷酷高贵的气质',
    'cfh_job': '例：侦探、医生、学生',
    'cfh_secret': '故事中隐藏的秘密',
    'cfh_hidden': 'AI独知的隐藏事实',
    'cfh_forbidden': 'AI绝对不能执行的行为/言语',
    'cfh_talent': '特殊才能或能力',
    'cfh_background': '角色的过去和出身',
    'cfh_goals': '当前目标',
    'cfh_plans': '进行中的计划',
    'cfh_tasks': '分配的任务',
    'cfh_values': '重视的价值观',
    'cfh_restrictions': '限制行为的因素',
    'cfh_desires': '深层欲望或执念',
    'cfh_abilities': '技能和特殊能力',
    'cfh_trauma': '心理创伤',
    // Event field labels/hints
    'ef_description': '描述', 'ef_summary': '摘要',
    'efh_description': '事件详情',
    'efh_summary': '事件简短摘要（100字以内）',
    // Navigation Bar
    'navHome': '首页', 'navCreator': '创作', 'navStore': '商店', 'navProfile': '我的页面',
    'navDeletionPending': '注销请求处理中',
    'navDeletionPendingDesc': '注销请求已提交。\n最多需要7天完成处理。',
    'navLogout': '退出登录',
    'navCancelDeletion': '取消注销',
    'navCancelDeletionError': '取消注销失败。',
    // Usage Screen
    'usageAppbarTitle': '使用量',
    'usageLoadError': '无法加载使用量数据。',
    'usageLabelGameTurns': '游戏进行',
    'usageLabelImageGen': '图像生成',
    'usageLabelEval': '评分评估',
    'usageLabelExtract': '结构提取',
    'usageDailyLabel': '{date} 每日使用量',
    'usageDailyReset': '* 每天UTC午夜重置。',
    'usageGradeUser': '用户',
    'usageGradeCreator': '创作者',
    'usageGradeProUser': 'Pro用户',
    'usageGradeProCreator': 'Pro创作者',
    // Transactions Screen
    'transAppbarTitle': '交易记录',
    'transEmpty': '暂无交易记录。',
    'transDailyBonus': '每日签到奖励',
    'transPlayMission': '游戏任务奖励',
    'transTutorialMission': '教程奖励',
    'transAdWatch': '观看广告',
    'transGameTurn': '游戏回合消耗',
    'transGemToCoin': '宝石→金币兑换',
    'transPurchase': '宝石购买',
    'transCreatorRevenue': '创作者收益',
    'transCashout': '提现申请',
    // My Page Screen
    'myPageAppbarTitle': '个人资料',
    'myPageNicknameEmpty': '(无昵称)',
    'myPageCoinsGems': '{coins}金币 · {gems}宝石',
    'myPageNicknameTooltip': '修改昵称',
    'myPageAdultVerifTitle': '成人认证',
    'myPageAdultVerifComplete': '已认证',
    'myPageAdultVerifIncomplete': '未认证（成人内容受限）',
    'myPageVerifyButton': '认证',
    'myPageNsfwTitle': '关闭NSFW过滤',
    'myPageNsfwDesc': '在信息流中显示成人内容',
    'myPageLogoutTitle': '退出登录',
    'myPageWithdrawTitle': '注销账户',
    'myPageWithdrawDesc': '提交注销申请后有24小时等待期。',
    'myPageWithdrawCancelTitle': '取消注销\n申请日期: {date}',
    'myPageWithdrawCancelDesc': '24小时内可取消',
    'myPageLogoutConfirm': '确定要退出登录吗？',
    'myPageNicknameDialogTitle': '修改昵称',
    'myPageNicknameHint': '新昵称（2~20个字符）',
    'myPageChangeButton': '修改',
    'myPageNicknameChanged': '昵称已更新。',
    'myPageNicknameChangeFailed': '昵称更新失败。',
    'myPageNsfwChangeFailed': 'NSFW设置更新失败。',
    'myPageAdultDialogTitle': '成人认证',
    'myPageAdultDialogContent': '您是否年满19岁并同意访问成人内容？',
    'myPageAgreeButton': '同意',
    'myPageDisagreeButton': '否',
    // Linked Accounts Screen
    'linkedUnlinkTitle': '解除{label}关联',
    'linkedUnlinkContent': '确定解除{label}账户关联？\n解除后将无法使用该账户登录。',
    'linkedUnlinkButton': '解除',
    'linkedUnlinkSuccess': '{label}账户关联已解除。',
    'linkedGoogleSuccess': 'Google账户已关联。',
    'linkedGoogleError': 'Google错误: {err}',
    'linkedAppleSuccess': 'Apple账户已关联。',
    'linkedAppleError': 'Apple错误: {err}',
    'linkedEmailSuccess': '邮箱账户已关联。',
    'linkedPhoneSuccess': '手机号已关联。',
    'linkedPhoneVerifCodeSent': '验证码已发送至{phone}。',
    'linkedPhoneVerified': '手机号已关联。',
    'linkedInvalidCode': '验证码不正确。',
    'linkedEmailTitle': '关联邮箱/密码',
    'linkedEmailField': '邮箱',
    'linkedPasswordField': '密码（至少6位）',
    'linkedLinkButton': '关联',
    'linkedPhoneTitle': '关联手机号',
    'linkedPhoneField': '+821012345678（E.164格式）',
    'linkedPhoneFormat': '请包含国家代码，例: +821012345678',
    'linkedCodeField': '6位验证码',
    'linkedVerifyButton': '验证',
    'linkedSendCodeButton': '发送验证码',
    'linkedReenterPhone': '重新输入号码',
    'linkedAlreadyLinked': '该账户已被关联。',
    'linkedCredentialTaken': '此凭据已与其他账户关联。',
    'linkedAppbarTitle': '已连接账户',
    'linkedInfoText': '可以使用已连接的账户登录。\n最后一个连接的账户无法断开。',
    'linkedStatusLinked': '已连接',
    'linkedStatusNotLinked': '未连接',
    'linkedLastProviderTooltip': '最后一个连接的账户无法断开',
    'linkedEmailProviderLabel': '邮箱/密码',
    'linkedPhoneProviderLabel': '手机号码',
    // Creator Dashboard
    'dashAppbarTitle': '创作者工作室',
    'dashInitialLoading': '正在加载创作者信息...',
    'dashLoadError': '数据加载失败。\n',
    'dashRevenueInfoTitle': '📝 收益结算说明',
    'dashRevenueRate': '您内容产生的金币消耗量的{rate}%将以现金结算。',
    'dashRevenueRule1': '收益累积14天后可申请结算。',
    'dashRevenueRule2': '申请金额于次月10日统一支付。',
    'dashCurrentRankLabel': '创作者排名',
    'dashTopRank': 'Top {rank}',
    'dashAppliedRate': '适用收益率: {rank}%',
    'dashNextRankSteps': '距下一级别{steps}步',
    'dashCashableLabel': '持有FAM',
    'dashCashableAmount': '{amount} Cash',
    'dashPendingLabel': '待结算',
    'dashPendingAmount': '+{amount} Cash',
    'dashCashoutNeedsPro': '提现申请（需要PRO创作者等级）',
    'dashCashoutMinAmount': '最低需10,000 Cash（当前: {amount}）',
    'dashCashoutButton': '申请提现',
    'dashProBenefit': 'PRO订阅可享提现申请及去广告特权',
    'dashCashoutDialogTitle': '提现申请',
    'dashCashoutAmount': '申请金额: {amount} Cash',
    'dashCashoutAccountInfo': '入账账户: {account}',
    'dashCashoutImmediate': '申请后立即入账至已登记账户。',
    'dashBankCodeLabel': '银行代码',
    'dashBankCodeHint': '例: 004 (KB), 020 (Woori)',
    'dashAccountLabel': '账户号码',
    'dashAccountHint': '仅数字（例: 12345678901234）',
    'dashAccountHolderLabel': '开户人',
    'dashAccountHolderHint': '请输入开户人姓名',
    'dashResidentLabel': '居民登记号后7位',
    'dashResidentHint': '用于代扣税申报',
    'dashPayoutAccountTitle': '收款账户（银行卡）',
    'dashPayoutAccountNone': '尚未登记账户。提现前请先登记银行账户。',
    'dashPayoutAccountLoading': '正在加载账户信息...',
    'dashPayoutAccountLoadError': '账户信息加载失败，请下拉刷新。',
    'dashPayoutAccountRegister': '登记账户',
    'dashPayoutAccountChange': '更改',
    'dashPayoutAccountSaved': '收款账户已登记。',
    'dashPayoutAccountSaveFailed': '账户登记失败，请稍后重试。',
    'dashPayoutAccountRequired': '请先登记银行账户。',
    'dashSubmitButton': '提交',
    'dashValidationError': '请正确填写所有字段。',
    'dashCashoutSuccess': '✅ 结算完成，款项将立即入账至已登记账户。',
    'dashCashoutScheduled': '✅ 结算已预约，款项将于{date}入账至已登记账户。',
    'dashCashoutFailed': '申请失败，请稍后重试。',
    'error_PAYOUT_ACCOUNT_NOT_REGISTERED': '尚未登记收款账户。请先登记银行账户。',
    'error_PAYOUT_NOT_CONFIGURED': '支付服务尚未就绪，请稍后重试。',
    'error_TOSS_PAYOUT_FAILED': '入账请求失败。Cash已退还，请稍后重试。',
    'error_TOSS_SELLER_REGISTRATION_FAILED': '收款账户验证失败，请检查账户信息。',
    // Multi Session Lobby
    'sessionMinPlayers': '至少需要2人。',
    'sessionStartFailed': '游戏启动失败。',
    'sessionIdCopied': '会话ID已复制。',
    'sessionContentLabel': '内容',
    'sessionIdLabel': '会话ID',
    'sessionCopyButton': '复制',
    'sessionConflictLabel': '冲突解决',
    'sessionPlayersCount': '{current} / {max}人',
    'sessionParticipantsLabel': '参与者',
    'sessionStarting': '正在开始...',
    'sessionWaitingForHost': '房主开始游戏后将自动开始。',
    'sessionHostBadge': '房主',
    'sessionMeBadge': '我',
    'sessionWaitingSlot': '等待中...',
    // Report Screen
    'reportAppbarTitle': '举报',
    'reportTargetTypeContent': '内容',
    'reportTargetTypeComment': '评论',
    'reportTargetTypeUser': '用户',
    'reportDetailHint': '请输入详细内容(选填)',
    'reportSubmitButton': '提交举报',
    'reportSuccess': '举报已提交。',
    'reportFailed': '举报失败。',
    'reportTypeLabel': '举报类型',
    'reportReasonLabel': '举报原因',
    'reportDetailLabel': '详细内容',
    // Pro Subscription Screen
    'proAppbarTitle': 'PRO订阅',
    'proCurrentPlan': '当前等级',
    'proUserPlan': '普通用户',
    'proCreatorPlan': '创作者',
    'proProUserPlan': 'PRO用户',
    'proProCreatorPlan': 'PRO创作者',
    'proSubscribeButton': '订阅',
    'proManageButton': '管理订阅',
    'proLoadError': '无法加载订阅信息。',
    'proFeaturesTitle': '特权',
    'proBenefit1': '收益提现(10,000金币以上可申请)',
    'proBenefit2': '无广告体验(订阅期间)',
    'proBenefit3': '高级创作者分析仪表盘',
    'proBenefit4': '个人资料PRO徽章',
    'proBenefit5': '游戏回合享10%折扣(即将推出)',
    'proProPlanLabel': 'PRO订阅中',
    'proFreePlanLabel': '当前免费方案',
    'proEnjoyingLabel': '您正在享受全部PRO特权',
    'proUpgradePrompt': '订阅解锁高级特权',
    'proMonthlyLabel': '月度订阅',
    'proMonthlyPrice': '₩11,000 / 月',
    'proSubscribingLabel': '订阅中',
    'proStartButton': '开始PRO订阅',
    'proRestoreButton': '恢复购买',
    'proLegalText':
        '• 订阅由App Store / Google Play管理。\n• 如未在下次扣款日前24小时取消，将自动续订。\n• 退款遵循各应用商店的政策。',
    'reportSelectReason': '请选择举报原因。',
    'reportMinLength': '请输入至少10个字符的举报内容。',
    'reportDetailTitle': '请输入详细内容。(10字以上)',
    'reportDetailPlaceholder': '请详细说明举报内容。',
    'reportFalseWarning': '虚假举报可能会导致服务使用受限。',
    'reportSubmitLabel': '举报已提交',
    'reportSuccessWithNote': '举报已提交，审核后将采取相应措施。',
    // Profile condition labels
    'conditionAttendanceDays': '出勤天数',
    'conditionEvalScore80': '人气指数80分以上',
    'conditionUniqueUsers10': '独立玩家10人以上',
    'conditionPlayCount100': '游玩次数100次以上',
    'conditionUniqueUsers30': '独立玩家30人以上',
    'conditionRating1535': '评价15条+评分3.5以上',
    // Multi Lobby Screen
    'multiLobbyAppbarTitle': '多人游戏大厅',
    'multiLobbyInviteCopied': '邀请码已复制。',
    'multiLobbyJoinError': '加入失败',
    'multiLobbyContentLoadError': '无法加载内容信息。',
    'multiLobbyAdultBlocked': '此内容需要成人认证。',
    'multiLobbyCreateError': '组队失败',
    'multiLobbyRoomCreateError': '房间创建失败',
    'multiLobbyInviteTooltip': '复制邀请码',
    'multiLobbyInviteShareTooltip': '分享邀请链接',
    'multiLobbyInviteShareText': '一起来Liv_ay玩吧！',
    'multiLobbyNewRoom': '创建新房间',
    'multiLobbyJoinCodeHint': '邀请码（6位）',
    'multiLobbyEnterButton': '进入',
    'multiLobbyInviteCode': '邀请码: ',
    'multiLobbyParticipants': '参与者 {current}/{max}',
    'multiLobbyNewParty': '创建新队伍',
    'multiLobbyGameRules': '游戏规则',
    'multiLobbyIndividualNotice': '本游戏中每个队伍将独立进行事件。即使是相同事件，不同队伍的结果也可能不同。',
    'multiLobbyTempSoloNotice': '队伍成员可以在游戏中临时切换为单人模式并独立行动。',
    'multiLobbyStartGame': '开始游戏',
    'multiLobbyStartingGame': '游戏开始中...',
    'multiLobbyNoParty': '未加入队伍',
    'multiLobbyPartyN': '队伍{id}',
    'multiLobbyJoinParty': '申请加入',
    'multiLobbyMyParty': '我的队伍',
    'multiLobbyRoomSettings': '房间设置',
    'multiLobbyGameMode': '游戏模式',
    'multiLobbySyncMode': '回合制（全员提交）',
    'multiLobbyAsyncMode': '实时（即时进行）',
    'multiLobbyMaxPlayers': '最大人数',
    'multiLobbyMaxPlayersFixed': '内容设置',
    'multiLobbyPartySize': '队伍人数',
    'multiLobbyTurnTimeLimit': '回合时限',
    'multiLobbyNoTimeLimit': '无限制',
    'multiLobbyTimeoutChange': '超时效果',
    'multiLobbyTimeoutNone': '无',
    'multiLobbyTimeoutMinor': '小',
    'multiLobbyTimeoutModerate': '中',
    'multiLobbyTimeoutDrastic': '大',
    'multiLobbyCharacterSelection': '角色选择',
    'multiLobbyCharSelPlayer': '玩家选择',
    'multiLobbyCharSelRandom': '随机分配',
    'multiLobbyRandomCharacter': '随机角色',
    'multiLobbyRandomCharLabel': '随机',
    'multiLobbyCharPublic': '昵称公开',
    'multiLobbyAllowLateJoin': '允许途中加入',
    'multiLobbyAllowPartyChange': '允许换队伍',
    'multiLobbySelectCharacter': '选择角色',
    'multiLobbyCharacterSelectionPending': '所有队伍成员都选择角色后才能开始游戏。',
    'multiLobbyCharacterIdHint': '输入角色ID',
    'multiLobbyJoinVotePending': '加入申请投票中',
    'multiLobbyLeaveParty': '退出',
    'multiLobbyLeaveConfirmTitle': '离开队伍',
    'multiLobbyLeaveConfirmContent': '确定要离开队伍吗？',
    'multiLobbyLeaveConfirmSoloContent': '你是唯一的成员。离开将删除此队伍。确定吗？',
    'multiLobbyPartyNameHint': '输入队伍名称',
    'multiLobbyKickConfirmTitle': '移出成员',
    'multiLobbyKickConfirmContent': '要将 {nickname} 移出队伍吗？',
    'multiLobbyKickConfirmButton': '移出',

    // Language Settings
    'langSettingsTitle': '语言设置',
    'langSettingsUiLanguage': 'UI语言',
    'langSettingsGameLanguage': 'AI生成文本语言',
    'langSettingsGameLanguageSub': 'AI生成的故事和对话语言',
    'langKo': '한국어', 'langEn': 'English', 'langJa': '日本語', 'langZh': '中文',
    'langSettingsSaved': '语言设置已保存。',
    'settingsTitle': '设置',
    'settingsVolumeSection': '音量',
    'settingsSfxLabel': '音效',
    'settingsLanguageSection': '语言',
    'settingsGameplayLabel': '游戏语言',
    'settingsSaveFailed': '保存失败。',
    'settingsNotificationSection': '通知',
    'settingsNotificationLabel': '推送通知',
    'settingsNotificationDesc': '接收多人游戏场景更新等通知。',
    'settingsNotificationConsentTitle': '通知设置',
    'settingsNotificationConsentBody': '是否同意接收推送通知？\n您将收到多人游戏场景更新等通知。',
    'settingsNotificationRevokeTitle': '关闭通知',
    'settingsNotificationRevokeBody': '是否关闭推送通知？\n您将不再收到通知。',
    'authNotificationConsentLabel': '（可选）同意接收推送通知。',
    'notificationPanelTitle': '通知',
    'notificationPanelEmpty': '暂无通知。',
    'settingsThemeSection': '主题',
    'settingsThemeLabel': '显示模式',
    'settingsThemeLight': '浅色',
    'settingsThemeDark': '深色',
    'settingsThemeSystem': '跟随系统',
    // Structured API error codes
    'error_ACCESS_DENIED': '没有访问权限。',
    'error_ACCOUNT_SUSPENDED': '账号已被永久封禁。',
    'error_ACCOUNT_SUSPENDED_MULTIPLAYER': '账号已被永久封禁，无法使用多人游戏。',
    'error_ADULT_VERIFICATION_REQUIRED': '需要成人认证。',
    'error_ADULT_VERIFICATION_UNAVAILABLE': '成人认证服务正在准备中，请稍后再试。',
    'error_ADULT_VERIFICATION_UNDERAGE': '未满19岁无法使用。',
    'error_VERIFICATION_ALREADY_USED': '该验证已被使用，请重新验证。',
    'error_AGE_RESTRICTION': '未满14岁不能注册。',
    'error_ALREADY_JOINED_SESSION': '已经加入该场次。',
    'error_AUTH_METHOD_MISMATCH': '认证方式不匹配。',
    'error_CANNOT_JOIN_SINGLE_SESSION': '无法加入单人场次。',
    'error_CANNOT_REPORT_SELF': '不能举报自己。',
    'error_CASHOUT_BELOW_MINIMUM': '最低提现金额：{min_cash}现金',
    'error_CASHOUT_INSUFFICIENT_CASH': '可提现现金不足。余额：{balance}现金',
    'error_CASH_DEDUCTION_FAILED': '现金扣除失败：{reason}',
    'error_CASH_RATE_NOT_AVAILABLE': '暂无现金汇率信息，请明天再查看。',
    'error_CHARACTER_NOT_FOUND': '未找到角色。',
    'error_CONTENT_ID_MISSING': '缺少content_id。',
    'error_CONTENT_NOT_FOUND': '未找到内容。',
    'error_CONTENT_SUITABILITY_CHECK_FAILED': '内容适宜性检查未通过：登记为非成人作品中包含成人专属内容。',
    'error_COPYRIGHT_HOLD_ACTIVE': '因涉嫌侵犯版权，公开已被暂缓。经运营审核后解除。',
    'error_CREATOR_GRADE_REQUIRED': '仅创作者以上等级可公开发布。',
    'error_DAILY_USAGE_LIMIT_EXCEEDED': '已超过每日使用上限({limit}次)，请明天再试。',
    'error_EVAL_SCORE_INSUFFICIENT': '评分不足(当前{score}分，最低需{min_score}分)',
    'error_EXTRACTION_ALREADY_IN_PROGRESS': '详细提取已在进行中。',
    'error_FIRST_SCENE_NOT_READY': '第一个场景尚未准备好。',
    'error_FULL_BODY_IMAGE_REQUIRED': '需要有全身图片才能生成特写图片。',
    'error_GAME_NOT_STARTED_HOST_MUST_READY': '游戏尚未开始，需要房主开始游戏。',
    'error_GEM_REFILL_NOT_YET_AVAILABLE': '宝石补充时间还未到。',
    'error_HOST_ONLY_CAN_START': '只有房主可以开始游戏。',
    'error_CONTENT_MODERATION_BLOCKED': '检测到不当内容，已被屏蔽。',
    'error_MODERATION_UNAVAILABLE': '内容审核服务暂时不可用，请稍后再试。',
    'error_INSUFFICIENT_CASH': '现金不足。余额：{balance}现金，需要：{required}现金',
    'error_INSUFFICIENT_COINS': '金币不足。',
    'error_INSUFFICIENT_GEMS': '宝石不足。(需要{required}颗宝石)',
    'error_INVALID_EMAIL_FORMAT': '邮箱格式无效。',
    'error_ITEM_ALREADY_OWNED': '已拥有该物品。',
    'error_ITEM_NOT_FOR_SALE': '该物品当前不可购买。',
    'error_ITEM_NOT_FOUND': '未找到物品。',
    'error_LANGUAGE_SETTING_REQUIRED': '没有需要更改的语言设置。',
    'error_MEDIA_CHARACTER_ID_MISSING': '该媒体没有character_id。',
    'error_MEDIA_NOT_FOUND': '未找到媒体。',
    'error_MIN_PLAYERS_REQUIRED': '开始游戏至少需要{min_players}人。',
    'error_NAME_REQUIRED': '请输入名字。',
    'error_NAME_SELECTION_SINGLE_ONLY': '仅单人游戏场次可选择名字。',
    'error_NICKNAME_ALREADY_TAKEN': '该昵称已被使用。',
    'error_NICKNAME_CHANGE_COOLDOWN': '昵称每30天只能更改一次。({days_left}天后可更改)',
    'error_NICKNAME_LENGTH_INVALID': '昵称长度需在{min_length}~{max_length}个字符之间。',
    'error_NICKNAME_SAME_AS_CURRENT': '与当前昵称相同。',
    'error_NOT_MULTI_SESSION': '不是多人场次。',
    'error_PHONE_NUMBER_ALREADY_USED': '该电话号码已被使用。',
    'error_PHONE_NUMBER_MISSING': '没有电话号码信息。',
    'error_PLAYABLE_CHARACTERS_INSUFFICIENT': '可玩角色数({playable_count})少于参与人数({max_players})。',
    'error_PROTAGONIST_NOT_DESIGNATED': '尚未指定主角。',
    'error_PRO_CREATOR_ONLY': '仅限PRO创作者使用。',
    'error_PRO_SUBSCRIBER_ONLY_GEMS': '仅PRO订阅者可领取宝石。',
    'error_RATING_NOT_ENABLED': '该内容未启用评分功能。',
    'error_REPORT_RESTRICTED_MULTIPLAYER': '因举报累积，多人游戏功能已被限制。解除时间：{until}',
    'error_REPORT_ROOM_PARTICIPANTS_ONLY': '仅该房间的参与者可以举报。',
    'error_REPORT_TARGET_NOT_IN_ROOM': '被举报对象不在该房间中。',
    'error_SERVER_DAILY_BUDGET_EXCEEDED': '服务器每日预算({budget_krw}韩元)已超出，请明天再试。',
    'error_SESSION_ALREADY_STARTED': '该场次已经开始。',
    'error_SESSION_FULL': '场次人数已满({max_players}人)。',
    'error_SUBSCRIPTION_EXPIRED': '订阅已过期。',
    'error_SUPPORT_CATEGORY_REQUIRED': '请选择类型。',
    'error_SUPPORT_CONTENT_TOO_SHORT': '请输入至少{min_length}个字符的咨询内容。',
    'error_TOO_MANY_REQUESTS': '请求过多，请稍后再试。',
    'error_TTS_SYNTHESIS_FAILED': 'TTS合成失败。',
    'error_UNKNOWN_TARGET': '未知的目标：{target}',
    'error_UNSUPPORTED_AUTH_METHOD': '不支持的认证方式。',
    'error_UNSUPPORTED_MEDIA_TYPE': '不支持的媒体类型：{media_type}',
    'error_USER_NOT_FOUND': '未找到用户。',
    'error_VERIFICATION_ATTEMPTS_EXCEEDED': '尝试次数过多，请重新发送验证码。',
    'error_VERIFICATION_CODE_EXPIRED': '验证码已过期，请重新发送。',
    'error_VERIFICATION_CODE_INVALID': '验证码不正确。',
    'error_VERIFICATION_NOT_COMPLETE': '验证尚未完成。',
    'error_VERIFICATION_REQUEST_NOT_FOUND': '未找到认证请求。',
    'error_VERIFICATION_REQUEST_NOT_YOURS': '这不是您本人的认证请求。',
    // Multiplayer party/room error codes
    'error_ALREADY_IN_A_PARTY': '已经加入了一个队伍。',
    'error_ALREADY_IN_THIS_PARTY': '已经加入该队伍。',
    'error_CANNOT_TOGGLE_SOLO_STATUS': '当前状态无法切换单人模式。',
    'error_CHARACTER_ALREADY_SELECTED': '该角色已被其他队伍成员选择。',
    'error_CHARACTER_SELECTION_AUTOMATIC': '该房间角色为自动分配。',
    'error_CONTENT_DATA_NOT_FOUND': '未找到内容数据。',
    'error_CONTENT_HIDDEN': '该内容已被隐藏。',
    'error_GAME_ALREADY_STARTED': '游戏已经开始。',
    'error_GAME_NOT_ACTIVE': '游戏未处于活动状态。',
    'error_HOST_ONLY_CAN_END_GAME': '只有房主可以结束游戏。',
    'error_HOST_ONLY_CAN_REMOVE_MEMBERS': '只有房主可以移除成员。',
    'error_HOST_ONLY_CAN_RENAME_ROOM': '只有房主可以修改房间名称。',
    'error_INSUFFICIENT_COIN_BALANCE': '金币不足。',
    'error_KICK_LOBBY_ONLY': '仅可在大厅中踢出成员。',
    'error_NOT_ALL_PLAYERS_READY': '还有玩家未准备就绪。',
    'error_NOT_ELIGIBLE_TO_VOTE': '您不是本次投票的对象。',
    'error_NOT_IN_THIS_PARTY': '未加入该队伍。',
    'error_NOT_IN_THIS_ROOM': '未加入该房间。',
    'error_PARTY_CHANGE_NOT_ALLOWED_DURING_GAME': '游戏进行中无法更改队伍。',
    'error_PARTY_CHANGE_NOT_ALLOWED_IN_ROOM': '该房间不允许更改队伍。',
    'error_PARTY_FULL': '队伍人数已满。',
    'error_PARTY_LEADER_ONLY_CAN_PROPOSE_VOTE': '只有队长可以发起驱逐投票。',
    'error_PARTY_LEADER_ONLY_CAN_RENAME': '只有队长可以修改队伍名称。',
    'error_PARTY_NOT_FOUND': '未找到队伍。',
    'error_ROOM_FULL': '房间人数已满。',
    'error_ROOM_NOT_ACCEPTING_PLAYERS': '该房间当前不接受新玩家加入。',
    'error_ROOM_NOT_FOUND': '未找到房间。',
    'error_SOLO_ACTION_NOT_ALLOWED': '该内容不允许切换单人模式。',
    'error_TARGET_NOT_IN_PARTY': '目标不在该队伍中。',
    'error_VOTE_ALREADY_IN_PROGRESS': '针对该目标的投票已在进行中。',
    'error_VOTE_ALREADY_RESOLVED': '该投票已经结束。',
    'error_VOTE_NOT_FOUND': '未找到该投票。',
    // Additional error codes (full backend sweep)
    'error_AD_WATCH_LIMIT_REACHED': '今日的广告观看次数({limit}次)已用完。',
    'error_ALREADY_RATED_CONTENT': '您已评价过该内容。',
    'error_ALREADY_WITHDRAWN': '该账号已注销。',
    'error_CANNOT_MERGE_CHARACTER_WITH_ITSELF': '不能将角色与自身合并。',
    'error_CHARACTER_ID_REQUIRED': '请选择角色。',
    'error_CHOICE_NOT_FOUND': '未找到选项。',
    'error_CONTENT_SLOT_LIMIT_REACHED': '内容注册数量已达上限({limit}个)，请先删除已有作品。',
    'error_CONTEXT_TOO_LONG': '正文过长。(最多{max_length}字)',
    'error_DAILY_COIN_ALREADY_CLAIMED': '今日已领取签到金币。',
    'error_DUPLICATE_ORDER': '该订单已处理。',
    'error_EPISODE_NOT_FOUND': '未找到剧集。',
    'error_FIRST_CONTENT_REWARD_ALREADY_CLAIMED': '已领取首个内容奖励。',
    'error_GENERATION_FAILED': '生成失败，请稍后重试。',
    'error_INSUFFICIENT_CASH_BALANCE': '现金不足。',
    'error_INSUFFICIENT_GEM_BALANCE': '宝石不足。',
    'error_INVALID_CHANNEL': '无效的频道。',
    'error_INVALID_LANGUAGE_CODE': '不支持的语言代码：{language}',
    'error_INVALID_NAME_CHOICE': '无效的名称选择：{name_choice}',
    'error_INVALID_RECEIPT': '无效的购买凭证。',
    'error_INVALID_STATUS': '无效的状态。',
    'error_NOT_ELIGIBLE_FIRST_ACCOUNT_REWARD': '该奖励仅限每台设备/电话号码的首个账号领取。',
    'error_NOT_SINGLE_SESSION': '不是单人游戏场次。',
    'error_NOT_YOUR_SESSION': '这不是您的场次。',
    'error_NO_WITHDRAW_REQUEST': '没有注销申请记录。',
    'error_PHONE_VERIFY_REWARD_ALREADY_CLAIMED': '已领取电话号码认证奖励。',
    'error_PROVIDER_NOT_CONFIGURED': '该功能当前不可用，请稍后重试。',
    'error_SCENE_DATA_EMPTY': '场景数据为空。',
    'error_SESSION_NOT_FOUND': '未找到场次。',
    'error_SESSION_SLOTS_FULL': '场次名额({limit}个)已满。',
    'error_TARGET_NOT_IN_ROOM': '目标不在该房间中。',
    'error_TOO_MANY_CHARACTERS': '角色数量过多。(最多{max_characters}个)',
    'error_TOO_MANY_EVENTS': '事件数量过多。(最多{max_events}个)',
    'error_UNKNOWN_PRODUCT': '未知商品：{product_id}',
    'error_UNKNOWN_STORE': '未知商店：{store}',
    'error_VIRAL_REWARD_ALREADY_GRANTED': '该内容已获得爆款奖励。',
    'error_WITHDRAWN_USER': '该用户已注销。',
    'error_WITHDRAW_ALREADY_REQUESTED': '已提交注销申请。',
    'error_WITHDRAW_HOLD_EXPIRED': '注销保留期已过期。',
    'error_WITHDRAW_HOLD_NOT_EXPIRED': '注销保留期尚未结束。',
    // ── Added: multilingual audit follow-up ──
    'noticeListTitle': '公告列表',
    'noticeLoadError': '加载公告时发生错误。',
    'noticeEmpty': '暂无公告。',
    'noticeImportantBadge': '重要',
    'noticeTitle': '公告',
    'noticeImportantNotice': '重要公告',
    'noticeNoMorePosts': '没有更多帖子了',
    'privacyPolicyTitle': '隐私政策',
    'privacyFallbackText': 'Liv-ay服务重视并妥善管理用户的个人信息。详细政策请查看官方网站(https://cho-fam.web.app/liv-ay/zh/privacy.html)。',
    'volumeSettingsTitle': '音量设置',
    'volumeBgmSubtitle': '背景音乐音量',
    'volumeSfxLabel': '音效',
    'volumeSfxSubtitle': '音效音量',
    'multiSubmittedCount': '{submitted}/{total}人已提交',
    'notifJustNow': '刚刚',
    'notifMinutesAgo': '{minutes}分钟',
    'notifHoursAgo': '{hours}小时',
    'notifDaysAgo': '{days}天',
    'ratingSubmitSuccess': '评价已提交，谢谢！',
    'ratingAlreadyRated': '您已评价过此内容。',
    'ratingSubmitError': '提交评价时发生错误。',
    'ratingUnknownError': '发生未知错误。',
    'voteExpelTitle': '驱逐投票',
    'voteJoinRequestTitle': '加入队伍申请',
    'voteExpelMessage': '是否将{uid}...驱逐出队伍？',
    'voteJoinMessage': '是否批准{uid}...加入队伍？',
    'voteCompletedLabel': '投票完成：{response}',
    'voteReject': '反对',
    'voteAgree': '同意',
    'voteAbstain': '弃权',
    'votePending': '待定',
    'mediaAvailability24h': '生成后24小时内可下载和查看',
    'mediaPartyShare': '与队伍分享',
    'mediaDownloadButton': '下载',
    'creatorStatusWithScore': '{status} • 评分{score}分',
    'charCountMinimum': '至少{minimum}字符',
    'seeMore': '查看更多',
    'error_NETWORK_UNAVAILABLE': '无法连接到服务器。',
    'error_CONNECTION_TIMEOUT': '连接超时。',
    'error_GENERIC_SERVER_ERROR': '服务器错误',
    'error_INSUFFICIENT_GEM': '宝石不足。',
    'error_DAILY_EXTRACT_LIMIT_EXCEEDED': '已超出今日提取次数。',
    'error_EXTRACT_PERMISSION_DENIED': '没有权限。',
    'error_EXTRACT_FAILED': '提取失败。',
    'adErrorDisabled': '广告免除券正在生效中。',
    'adErrorWebUnsupported': '网页版不支持观看广告，请使用移动应用。',
    'adErrorNotReady': '广告尚未准备好，请稍后再试。',
    'adErrorPlayback': '播放广告时发生错误。',
    'adErrorDailyLimitExceeded': '已超出今日观看广告次数上限（3次）。',
    'purchaseStreamError': '购买流发生错误。',
    'purchaseStoreUnavailable': '当前环境无法使用应用商店购买功能。',
    'purchaseProductNotFound': '找不到商品：{productId}',
    'purchaseStoreConnectFailed': '无法连接到应用商店。',
    'purchaseFailed': '购买失败，请重试。',
    'purchaseProSubscriptionActivated': 'PRO订阅已激活！',
    'purchaseGemCharged': '💎 宝石已充值！（余额：{balance}颗宝石）',
    'purchaseVerificationFailed': '购买验证失败，请保留收据。',
    'storeGemCount': '{count}颗宝石',
    'storeCashCost': '{cost}现金',
    'linkedPhoneRewardGranted': '已获得5颗宝石！余额：{balance}',
    'linkedPhoneVerifyErrorDuplicate': '该号码无法验证，请使用其他号码。',
    'linkedPhoneVerifyErrorGeneric': '请重新尝试手机号验证。',
    'authVerificationFailed': '验证失败：{message}',
    'authVerificationRequestFailed': '验证请求失败。',
    'authInvalidVerificationCode': '验证码不正确。',
    'authCredentialAlreadyLinked': '该号码已关联其他账户。',
    'authErrorWithMessage': '错误：{message}',
    'authVerifyButton': '验证',
    'authSendCodeButton': '获取验证码',
    'authDefaultNickname': '新手',
    'authSignupServerError': '注册过程中发生服务器错误。',
    'authDefaultUserName': '用户',
    'authGoogleError': 'Google错误：{message}',
    'authSignInFailed': '登录失败：{message}',
    'authAppleError': 'Apple登录错误：{message}',
    'authAppleSignInFailed': 'Apple登录失败：{message}',
    'authTermsAgreementTemplate': '我同意Liv-ay的{terms}和{privacy}。(必填)',
    'authTermsLabel': '服务条款',
    'profileCategoryPrefTitle': '偏好分类',
    'profileCategoryAll': '不限',
    'profileCategoryFemale': '女性向',
    'profileCategoryMale': '男性向',
    'profilePlayModeTitle': '游玩方式',
    'profilePlayModeAll': '全部',
    'profilePlayModeSingle': '单人',
    'profilePlayModeMulti': '多人',
    'profileChangePasswordTitle': '修改密码',
    'profileChangePasswordFillAll': '请填写所有字段。',
    'profileChangePasswordTooShort': '新密码至少需要6个字符。',
    'profileChangePasswordConfirmMismatch': '新密码与确认密码不一致。',
    'profileChangePasswordSuccess': '密码修改成功。',
    'profileChangePasswordUserNotFound': '找不到用户信息。',
    'profileChangePasswordWrongCurrent': '当前密码不正确。',
    'profileChangePasswordTooWeak': '新密码强度太弱。',
    'profileChangePasswordFailed': '密码修改失败：{message}',
    'profileChangePasswordRetry': '发生错误，请重试。',
    'profileChangePasswordCurrentLabel': '当前密码',
    'profileChangePasswordCurrentHint': '请输入当前密码。',
    'profileChangePasswordNewLabel': '新密码',
    'profileChangePasswordNewHint': '请输入新密码。',
    'profileChangePasswordConfirmLabel': '确认新密码',
    'profileChangePasswordConfirmHint': '请再次输入新密码。',
    'profileChangePasswordSubmit': '修改',
    'profileSavePreferenceFailed': '保存设置失败。',
    'durationHoursLabel': '{hours}小时',
    'durationMinutesLabel': '{minutes}分钟',
    'multiLobbyRoomAppbarTitle': '多人游戏房间',
    'multiLobbyRoomNameHintOptional': '房间名称（选填）',
    'multiLobbyAvailableRooms': '可加入的房间',
    'multiLobbyNoWaitingRooms': '暂无等待中的房间。',
    'multiLobbyPlayersCount': '{players} / {max}人',
    'multiLobbyJoinFailed': '加入失败',
    'multiLobbyFull': '已满',
    'multiLobbySetRoomName': '设置房间名称',
    'multiLobbyReadyComplete': '准备完成',
    'multiLobbyReady': '准备',
    'multiLobbyRoomNameTitle': '房间名称',
    'multiLobbyRoomNameInputHint': '输入房间名称',
    'searchAppbarTitle': '搜索',
    'searchHint': '按标题、关键词搜索...',
    'searchTrendingQueries': '热门搜索',
    'searchTrendingAuthors': '热门作者',
    'searchRecentSearches': '最近搜索',
    'searchClearAll': '全部删除',
    'searchNoData': '暂无数据',
    'searchError': '搜索时发生错误。',
    'searchNoResults': '没有搜索结果。',
    // ── Added: multilingual audit follow-up batch 2 ──
    'dashCashRateLoadError': '无法加载现金汇率。',
    'dashCashRateTitle': '现金汇率',
    'dashCashRateDate': '基准日：{date}',
    'dashCashRateGemUnit': '宝石',
    'dashCashUnit': 'FAM',
    'unitFam': 'FAM',
    'unitChoFam': 'CHO-FAM',
    'dashFamUsageHint': 'FAM 可在商店兑换宝石和金币。',
    'dashCashRateRevenueRate': '收益率',
    'dashCashRateExpectedRoyalty': '预计版税',
    'dashCashRateFootnote': '* 此为每消耗1颗宝石归属于创作者的预计金额。\\n* 每天凌晨更新。',
    'gameplayDebugSheetError': '调试面板错误：{message}',
    'gameplayVolumeZero': '音量为0',
    'multiGameplaySharedToParty': '已分享至队伍。',
    'multiGameplayShareFailed': '分享至队伍失败。',
    'multiGameplayTurnCount': '回合{count}',
    'multiGameplayRealtimeMode': '实时模式',
    'multiGameplayTurnBasedMode': '回合制模式',
    'multiGameplaySceneGenerationFailed': '场景生成失败。',
    'multiGameplayResubmitAction': '请重新提交行动。',
    'multiGameplayExpelVote': '驱逐投票',
    'multiGameplayJoinRequest': '加入申请',
    'multiGameplayApproved': '已批准',
    'multiGameplayRejected': '已拒绝',
    'partyChatTabLabel': '队伍聊天',
    'partyChatLoadOlderMessages': '加载更早的消息',
    'partyChatNoOtherPlayers': '同一房间内没有其他玩家。',
    'partyChatPartyLabelWithNick': '（{nick}的队伍）',
    'partyChatPartyLabel': '（队伍）',
    'partyChatMyMedia': '我的媒体',
    'partyChatNoGeneratedMedia': '暂无生成的媒体。',
    'partyChatNoSharedMedia': '暂无分享的媒体。',
    'partyChatMessageHint': '输入消息...',
    // ── Added: multilingual audit follow-up batch 3 ──
    'eventPriorityUrgent': '紧急',
    'eventPriorityMain': '主线',
    'eventPrioritySub': '支线',
    'eventPriorityDaily': '日常',
    'eventStageNone': '未发生',
    'eventStageIntro': '导入',
    'eventStageDevelop': '发展',
    'eventStageCrisis': '危机',
    'eventStageClimax': '高潮',
    'eventStageConclusion': '结论',
    'eventStageEnd': '结束',
    'ugcStatStamina': '体力',
    'ugcStatReason': '理智',
    'ugcStatWill': '意志',
    'ugcStatInjury': '受伤',
    'ugcStatStress': '压力',
    'ugcStatFatigue': '疲劳',
    'ugcTriggerRelationAffection': '好感',
    'ugcTriggerRelationHostility': '恶意',
    'ugcTriggerRelationTrust': '信任',
    'ugcTriggerRelationFear': '恐惧',
    'ugcCharUnnamed': '（未命名）',
    'ugcCharCloseupModTitle': '更改特写图片',
    'ugcCharCloseupModQuestion': '要从素材库加载该角色的特写图片吗？',
    'ugcCharCloseupModButton': '更改',
    'ugcDeleteTitleConfirm': '要删除{name}的称呼"{title}"吗？',
    'ugcCharDefaultName': '角色{index}',
    'ugcCharProtagonistLabel': '主角',
    'ugcEvalNsfwLabel': '是否为NSFW',
    'ugcEvalNsfwNormal': '普通',
    'ugcEvalCopyrightLabel': '版权审查',
    'ugcEvalCopyrightClear': '无异常',
    'ugcEvalCopyrightFlagged': '疑似侵权',
    'ugcEvalNsfwBlockedWarning': '已被判定为NSFW内容，但NSFW设置已关闭，无法注册。\\n请检查内容的NSFW设置。',
    // ── Added: BGM composer follow-up ──
    'ugcFreeExtractLimit': '5000字以内免费提取',
    'ugcBgmAiGenerated': 'AI生成BGM',
    'ugcBgmPlanGenerationFailed': '音乐方案生成失败：{message}',
    'ugcBgmInsufficientGem': '宝石不足。（所需费用：2颗宝石）',
    'ugcBgmCompositionFailed': 'BGM作曲失败：{message}',
    'ugcBgmMainThemeLabel': '主题曲BGM',
    'ugcBgmComposerTitle': 'AI BGM作曲家',
    'ugcBgmPlanningInProgress': 'AI正在分析作品背景\\n并撰写BGM方案...',
    'ugcBgmComposingInProgress': 'AI正在作曲...\\n（最长需3分钟，已用时：{seconds}秒）',
    'ugcBgmComposingDetail': '正在实时进行旋律编写、节拍制作和乐器混音。',
    'ugcBgmGenerationComplete': 'AI BGM生成完成！',
    'ugcBgmPlanSongTitle': '歌曲标题',
    'ugcBgmPlanGenre': '流派',
    'ugcBgmPlanStyle': '风格',
    'ugcBgmPlanMood': '氛围',
    'ugcBgmPlanSongStructure': '歌曲结构',
    'ugcBgmStopButton': '停止',
    'ugcBgmListenButton': '试听生成的音乐',
    'ugcBgmReplanButton': '重新策划',
    'ugcBgmComposeButton': '作曲BGM（2颗宝石）',
    'ugcBgmPreviewTitle': 'BGM试听',
    'ugcBgmSaveRequiredError': '作品保存失败，请先保存。',
    'ugcBgmCharacterIdNotFound': '找不到角色ID，请重试。',
    // ── Added: game debug panel follow-up ──
    'gameDebugTempCharSuffix': '{hint}（临时）',
    'gameDebugOutcomeLine': '结果：{outcome}',
    'gameDebugTimeArrowLine': '时间→ {time}',
    'gameDebugPlaceArrowLine': '地点→ {place}',
    'gameDebugParenLine': '{label}({content})',
    'gameDebugEmotionLabel': '情绪',
    'gameDebugEnergyLabel': '能量',
    'gameDebugImpairmentLabel': '障碍',
    'gameDebugLocationArrowLine': '位置→{location}',
    'gameDebugOutfitLine': '服装:{outfit}',
    'gameDebugHairLine': '发型:{hair}',
    'gameDebugAppearanceLabel': '外貌',
    'gameDebugSecretLine': '秘密:{secret}',
    'gameDebugNoChangeCompact': '无变化',
    'gameDebugEventActivatedLine': '事件激活：{events}',
    'gameDebugNoChanges': '无变化',
    'gameDebugNoStageChanges': '无阶段变化',
    'gameDebugStageTransition': '{event}：第{prev}阶段 → 第{curr}阶段',
    'gameDebugReferencedSceneSection': '参考场景',
    'gameDebugSceneIdLine': '场景ID：{id}',
    'gameDebugScenePositionLine': '位置：{pct}%',
    'gameDebugPromptCharsSection': '提示词角色',
    'gameDebugNoActiveEvents': '无激活事件',
    'gameDebugSimilarityLine': '相似度:{value}',
    'gameDebugNoStateChanges': '无状态变化',
    'gameDebugLocationLabel': '位置',
    'gameDebugRelationshipsSection': '角色关系',
    'gameDebugNoRelationshipChanges': '无关系变化',
    'gameDebugBgmNone': '🎵 BGM：无',
    'gameDebugBgmLine': '🎵 BGM：[{trackType}] {url}（{action}）',
    'gameDebugSfxLine': '🔊 SFX：{sfx}',
    'gameDebugTtsNone': '🗣 TTS：无',
    'gameDebugTtsDefault': '🗣 TTS：{charId}（默认）',
    'gameDebugRawStateChangesSection': '状态变化（raw）',
    'gameDebugStageChangesSection': '阶段变化',
    'gameDebugTimeLine': '时间：{value}',
    'gameDebugPlaceLine': '地点：{value}',
    // ── Added: match-rate description (frontend) ──
    'gameMatchRateExcellent': '几乎完美重现了原作！你的故事感真是惊人。',
    'gameMatchRateGreat': '剧情走向与原作相当接近！你的叙事感很出色。',
    'gameMatchRateHalf': '与原作大约一致了一半，你创造出了属于自己的故事。',
    'gameMatchRateDifferent': '与原作大不相同，你创造了一个全新的故事！',
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      const ['ko', 'en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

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
    Locale('ko'), Locale('en'), Locale('ja'), Locale('zh'),
  ];

  String _t(String key) =>
      _l[locale.languageCode]?[key] ?? _l['ko']![key] ?? key;

  String _f(String key, Map<String, String> args) {
    var s = _t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  // ── Common ────────────────────────────────────────────────────────────────
  String get cancel => _t('cancel');
  String get confirm => _t('confirm');
  String get delete => _t('delete');
  String get close => _t('close');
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
  String get homeDailyRewardAlreadyClaimed => _t('homeDailyRewardAlreadyClaimed');
  String get homeFirstContentBanner => _t('homeFirstContentBanner');
  String get homeMyWorksSectionTitle => _t('homeMyWorksSectionTitle');
  String get homeFeaturedNoData => _t('homeFeaturedNoData');
  String get homeFeaturedEvalScore => _t('homeFeaturedEvalScore');
  String get homeTrendingNoData => _t('homeTrendingNoData');
  String get homeFeaturedLoadFailed => _t('homeFeaturedLoadFailed');
  String get homeTrendingLoadFailed => _t('homeTrendingLoadFailed');

  // ── Auth ──────────────────────────────────────────────────────────────────
  String get authTagline => _t('authTagline');
  String get authGoogleButton => _t('authGoogleButton');
  String get authAppleButton => _t('authAppleButton');
  String get authDividerText => _t('authDividerText');
  String get authEmailButton => _t('authEmailButton');
  String get authPhoneButton => _t('authPhoneButton');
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
  String get authPhoneLoginTitle => _t('authPhoneLoginTitle');
  String get authPhoneFormatNote => _t('authPhoneFormatNote');
  String authPhoneOtpSent(String phone) =>
      _f('authPhoneOtpSent', {'phone': phone});
  String get authPhoneRetry => _t('authPhoneRetry');
  String get authRegistrationError => _t('authRegistrationError');
  String get authDefaultUsername => _t('authDefaultUsername');

  // ── Profile ───────────────────────────────────────────────────────────────
  String get profileAppbarTitle => _t('profileAppbarTitle');
  String get profileMyPageTitle => _t('profileMyPageTitle');
  String get profileMyPageSubtitle => _t('profileMyPageSubtitle');
  String get profileLinkedAccountsTitle => _t('profileLinkedAccountsTitle');
  String get profileLinkedAccountsSubtitle => _t('profileLinkedAccountsSubtitle');
  String get profileCreatorStudioTitle => _t('profileCreatorStudioTitle');
  String get profileCreatorStudioSubtitle => _t('profileCreatorStudioSubtitle');
  String get profileCreatorStatusTitle => _t('profileCreatorStatusTitle');
  String get profileCreatorPromotionCondition => _t('profileCreatorPromotionCondition');
  String get profileNormalGrade => _t('profileNormalGrade');
  String get profileCreatorGrade => _t('profileCreatorGrade');
  String get profileProCreatorGrade => _t('profileProCreatorGrade');
  String get profileCreatorQualified => _t('profileCreatorQualified');
  String get profileUsageTitle => _t('profileUsageTitle');
  String get profileUsageSubtitle => _t('profileUsageSubtitle');
  String get profileTransactionsTitle => _t('profileTransactionsTitle');
  String get profileTransactionsSubtitle => _t('profileTransactionsSubtitle');
  String get profileLanguageSettingsTitle => _t('profileLanguageSettingsTitle');
  String get profileLanguageSettingsSubtitle => _t('profileLanguageSettingsSubtitle');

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
  String get gameCustomInputHint => _t('gameCustomInputHint');
  String get gameStylePickerTitle => _t('gameStylePickerTitle');
  String get gameStyleAnime => _t('gameStyleAnime');
  String get gameStyleWebtoon => _t('gameStyleWebtoon');
  String get gameStyleSemiRealistic => _t('gameStyleSemiRealistic');
  String get gameStyleRealistic => _t('gameStyleRealistic');
  String get gameImageGenFailed => _t('gameImageGenFailed');
  String get gameVideoGenFailed => _t('gameVideoGenFailed');
  String get gameVideoGenErrorContent => _t('gameVideoGenErrorContent');
  String get gameLoadingText => _t('gameLoadingText');
  String get gameInsufficientGem => _t('gameInsufficientGem');
  String get gameInsufficientCoin => _t('gameInsufficientCoin');
  String get gameStorePopupTitle => _t('gameStorePopupTitle');
  String get gameStorePopupCharge => _t('gameStorePopupCharge');
  String get gameRateLimitError => _t('gameRateLimitError');
  String get gameFirstPolicyRejected => _t('gameFirstPolicyRejected');
  String get gamePermissionDenied => _t('gamePermissionDenied');
  String get gameNetworkError => _t('gameNetworkError');
  String get gameRatingDialogTitle => _t('gameRatingDialogTitle');
  String get gameMultiWaiting => _t('gameMultiWaiting');
  String gameMultiWaitingCount(String count, String total) =>
      _f('gameMultiWaitingCount', {'count': count, 'total': total});
  String get gameDebugTitle => _t('gameDebugTitle');
  String get gameDebugTimePlaceSection => _t('gameDebugTimePlaceSection');
  String get gameDebugUnset => _t('gameDebugUnset');
  String get gameDebugEventsSection => _t('gameDebugEventsSection');
  String get gameDebugCharSection => _t('gameDebugCharSection');
  String get gameDebugAudioSection => _t('gameDebugAudioSection');
  String get gameConflictHostText => _t('gameConflictHostText');
  String get gameConflictMajorityText => _t('gameConflictMajorityText');
  String get gameConflictFirstText => _t('gameConflictFirstText');
  String get gameTtsNotSupported => _t('gameTtsNotSupported');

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
  String get ugcSavePublishedTooltip => _t('ugcSavePublishedTooltip');
  String get ugcDeleteTooltip => _t('ugcDeleteTooltip');
  String get ugcTitleLabel => _t('ugcTitleLabel');
  String get ugcTitleHint => _t('ugcTitleHint');
  String get ugcSynopsisLabel => _t('ugcSynopsisLabel');
  String get ugcSynopsisHint => _t('ugcSynopsisHint');
  String get ugcContextLabel => _t('ugcContextLabel');
  String ugcContextHint(int min) => _f('ugcContextHint', {'min': '$min'});
  String get ugcEraLabel => _t('ugcEraLabel');
  String get ugcEraHint => _t('ugcEraHint');
  String get ugcCoverImageExistingButton => _t('ugcCoverImageExistingButton');
  String get ugcCoverImageNewButton => _t('ugcCoverImageNewButton');
  String get ugcFreeExtractButton => _t('ugcFreeExtractButton');
  String get ugcExtractingButton => _t('ugcExtractingButton');
  String get ugcPaidExtractButton => _t('ugcPaidExtractButton');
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
  String get ugcExtractButton => _t('ugcExtractButton');
  String get ugcExtractResultSaved => _t('ugcExtractResultSaved');
  String get ugcExtractError => _t('ugcExtractError');
  String get ugcExtractPaidTitle => _t('ugcExtractPaidTitle');
  String get ugcExtractPaidConfirmExisting => _t('ugcExtractPaidConfirmExisting');
  String get ugcExtractPaidConfirmNew => _t('ugcExtractPaidConfirmNew');
  String get ugcExtractPaidButton => _t('ugcExtractPaidButton');
  String get ugcExtractProgressAnalyzingScenes => _t('ugcExtractProgressAnalyzingScenes');
  String get ugcExtractProgressAnalyzingFlow => _t('ugcExtractProgressAnalyzingFlow');
  String get ugcExtractProgressAnalyzingRelations => _t('ugcExtractProgressAnalyzingRelations');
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
  String get ugcSavePublishedTitle => _t('ugcSavePublishedTitle');
  String get ugcSavePublishedDesc => _t('ugcSavePublishedDesc');
  String get ugcSavePublishedButton => _t('ugcSavePublishedButton');
  String get ugcSavePublishedSuccess => _t('ugcSavePublishedSuccess');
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
  String get ugcEmotionBgmTitle => _t('ugcEmotionBgmTitle');
  String get ugcEmotionJoy => _t('ugcEmotionJoy');
  String get ugcEmotionAnger => _t('ugcEmotionAnger');
  String get ugcEmotionSadness => _t('ugcEmotionSadness');
  String get ugcEmotionPleasure => _t('ugcEmotionPleasure');
  String get ugcRequiredAppearanceLabel => _t('ugcRequiredAppearanceLabel');
  String get ugcPlayableLabel => _t('ugcPlayableLabel');
  String get ugcCharImageGenButtonNew => _t('ugcCharImageGenButtonNew');
  String get ugcCharImageGenButtonRegen => _t('ugcCharImageGenButtonRegen');
  String get ugcCharDeleteTooltip => _t('ugcCharDeleteTooltip');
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
  String get ugcEventRequiredChars => _t('ugcEventRequiredChars');
  String get ugcEventTriggersTitle => _t('ugcEventTriggersTitle');
  String get ugcEventTriggersEventStages => _t('ugcEventTriggersEventStages');
  String get ugcEventTriggersEventResults => _t('ugcEventTriggersEventResults');
  String get ugcEventTriggersCharStates => _t('ugcEventTriggersCharStates');
  String get ugcEventTriggersCharRelations => _t('ugcEventTriggersCharRelations');
  String get ugcEventTriggersCharLocations => _t('ugcEventTriggersCharLocations');
  String get ugcEventTriggersTime => _t('ugcEventTriggersTime');
  String get ugcEventTriggersRequiredChars => _t('ugcEventTriggersRequiredChars');
  String get ugcEventTriggersForbiddenChars => _t('ugcEventTriggersForbiddenChars');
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
  String get ugcUnownedItemPurchaseSuccess => _t('ugcUnownedItemPurchaseSuccess');
  String get ugcUnownedItemPurchaseError => _t('ugcUnownedItemPurchaseError');
  String get ugcMediaPickerTitle => _t('ugcMediaPickerTitle');
  String get ugcMediaPickerEmpty => _t('ugcMediaPickerEmpty');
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
  String get ugcEvalReevalTimeLabel => _t('ugcEvalReevalTimeLabel');
  String get ugcEvalReevalLater => _t('ugcEvalReevalLater');

  // Dynamic field labels (used by _kCharStaticFields / _kCharBehavioralFields / _kEventOptionalFields)
  String charFieldLabel(String key) => _t('cf_$key');
  String charFieldHint(String key) => _t('cfh_$key');
  String eventFieldLabel(String key) => _t('ef_$key');
  String eventFieldHint(String key) => _t('efh_$key');

  // ── Language Settings ─────────────────────────────────────────────────────
  String get langSettingsTitle => _t('langSettingsTitle');
  String get langSettingsUiLanguage => _t('langSettingsUiLanguage');
  String get langKo => _t('langKo');
  String get langEn => _t('langEn');
  String get langJa => _t('langJa');
  String get langZh => _t('langZh');
  String get langSettingsSaved => _t('langSettingsSaved');

  // ── String data ───────────────────────────────────────────────────────────
  static const Map<String, Map<String, String>> _l = {
    'ko': _ko,
    'en': _en,
    'ja': _ja,
    'zh': _zh,
  };

  // placeholder — filled in subsequent steps
  static const Map<String, String> _ko = {};
  static const Map<String, String> _en = {};
  static const Map<String, String> _ja = {};
  static const Map<String, String> _zh = {};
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

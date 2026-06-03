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
  static const Map<String, String> _en = {
    // Common
    'cancel': 'Cancel', 'confirm': 'OK', 'delete': 'Delete', 'close': 'Close',
    'save': 'Save', 'retry': 'Retry', 'none': 'None', 'later': 'Later',
    'complete': 'Done', 'allowed': 'Allowed', 'denied': 'Denied',
    'possible': 'Allowed', 'impossible': 'Not Allowed',
    'public': 'Public', 'private': 'Private',
    // AppBar
    'mediaLibraryTooltip': 'Media Library',
    // Home
    'homeAppbarTitle': 'Liv_ay Lobby',
    'homeJoinSessionTooltip': 'Join Multi Session',
    'homeSearchPlaceholder': 'Search content...',
    'homeMultiSessionStartFailed': 'Failed to create multi session.',
    'homeMultiSessionJoinTitle': 'Join Multi Session',
    'homeSessionIdHint': 'Enter Session ID',
    'homeJoinButton': 'Join',
    'homeMultiSessionJoinFailed': 'Failed to join session.',
    'homeGameStartFailed': 'Failed to start game. Please try again.',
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
    'homeDailyRewardButton': 'Claim 50 Coins',
    'homeDailyRewardSuccess': 'You received 50 coins!',
    'homeDailyRewardAlreadyClaimed': 'Already claimed today\'s reward.',
    'homeFirstContentBanner': 'Publish your first content and earn 100 coins!',
    'homeMyWorksSectionTitle': '✏️ My Works',
    'homeFeaturedNoData': 'No featured content yet.',
    'homeFeaturedEvalScore': '★ AI Score:',
    'homeTrendingNoData': 'No trending content right now.',
    'homeFeaturedLoadFailed': 'Failed to load data.',
    'homeTrendingLoadFailed': 'Failed to load trending content.',
    // Auth
    'authTagline': 'Visual Novel Created with AI',
    'authGoogleButton': 'Continue with Google',
    'authAppleButton': 'Continue with Apple',
    'authDividerText': 'or',
    'authEmailButton': 'Sign in with Email',
    'authPhoneButton': 'Sign in with Phone',
    'authAnonymousButton': '🛠 Local Test (Anonymous)',
    'authTermsText': 'By signing up, you agree to the Terms of Service and Privacy Policy.',
    'authDuplicateAccountTitle': 'Account Already Exists',
    'authDuplicateAccountContent': 'This social account{emailStr} is already registered differently.\n\nSign in with the original method to link your social account.',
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
    'authAdultVerifyContent': 'Are you 19 or older and agree to access adult content?',
    'authAdultVerifyNo': 'No',
    'authAdultVerifyYes': 'Agree',
    'authAdultVerifyFailed': 'Age verification failed. Please try again.',
    'authNicknameTitle': 'Welcome! 🎉',
    'authNicknameContent': 'Please enter your nickname.',
    'authNicknamePlaceholder': 'Nickname (max 12 chars)',
    'authNicknameStartButton': 'Get Started',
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
    'authPhoneLoginTitle': 'Phone Sign In',
    'authPhoneFormatNote': 'Include country code, e.g. +821012345678',
    'authPhoneOtpSent': 'Code sent to {phone}.',
    'authPhoneRetry': 'Re-enter number',
    'authRegistrationError': 'Server error during registration.',
    'authDefaultUsername': 'Newbie',
    // Profile
    'profileAppbarTitle': 'Profile',
    'profileMyPageTitle': 'My Page',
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
    'profileUsageSubtitle': 'Daily AI feature limit status',
    'profileTransactionsTitle': 'Transactions',
    'profileTransactionsSubtitle': 'Coins, gems, purchase history',
    'profileLanguageSettingsTitle': 'Language Settings',
    'profileLanguageSettingsSubtitle': 'UI language, AI text language',
    // Store
    'storeAppbarTitle': 'Store',
    'storeGemShopTab': 'Gem Shop',
    'storeUiSetTab': 'UI Set',
    'storeSfxSetTab': 'SFX Set',
    'storeBgmSetTab': 'BGM Set',
    'storeCharBgmTab': 'Character BGM',
    'storeVoiceConceptTab': 'Voice Concept',
    'storePhoneRequiredTitle': 'Phone Verification Required',
    'storePhoneRequiredContent': 'Phone verification is required for payments.\nGo to Profile > Linked Accounts to verify.',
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
    'storeProSubscriptionTitle': '👑 PRO Subscription',
    'storeProCashStoreTitle': '💰 PRO Creator Cash Store',
    'storeProCashStoreSubtitle': 'Use content revenue cash to buy gems/coins.',
    'storeAdWatchTitle': '20 Coins per Ad',
    'storeAdWatchRemaining': '{count} left today (max 3/day)',
    'storeAdWatchButton': 'Watch Ad',
    'storeAdRewardGranted': '🎉 20 coins granted!',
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
    'storeProSubscriptionPrice': '₩29,000/mo · Ad-free & more',
    'storeShopItemPurchaseConfirm': '💎 Purchase for {gemCost} gems?',
    // Creator
    'creatorAppbarTitle': 'Creation Studio',
    'creatorNewContentButton': 'Create New',
    'creatorSlotLimitWarning': '{used}/{max} content slots used. Delete existing content to create more.',
    'creatorMyWorksTitle': 'My Works',
    'creatorNoWorksTitle': 'No works yet.',
    'creatorNoWorksSubtitle': 'Create your first work!',
    'creatorFirstContentBonus': 'Earn 100 coins on first publish,\n+200 coins on reaching score 90.',
    'creatorSlotFullTitle': 'Slot Limit Reached',
    'creatorSlotFullContent': 'All slots are full.\nDelete existing content to create new.',
    'creatorDuplicateTitle': 'Cannot Duplicate',
    'creatorDuplicateSlotFull': 'Slots full ({used}/{max}).\nDelete content first.',
    'creatorDuplicateSuccess': '"{title}" duplicated.',
    'creatorDuplicateFailed': 'Duplication failed.',
    'creatorStatusDraft': 'Draft',
    'creatorStatusSaved': 'Saved',
    'creatorStatusRegistered': 'Registered',
    'creatorStatusPublished': 'Published',
    'creatorStatusCheckNeeded': 'Review Needed',
    'creatorStatusEvalScore': 'Score',
    'creatorMenuUnpublish': 'Unpublish',
    'creatorMenuPublish': 'Publish',
    'creatorMenuCopyLink': 'Copy Link',
    'creatorMenuDuplicate': 'Duplicate',
    'creatorMenuDelete': 'Delete',
    'creatorDeleteConfirmTitle': 'Delete Work',
    'creatorDeleteConfirmContent': 'Delete "{title}"?',
    'creatorDeleteWarning': '⚠️ Cover and character images from this content cannot be reused and will be auto-deleted after retention period.',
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
    'gameEndConfirmContent': 'Ending now lets you see the canon match rate.\nAre you sure?',
    'gameContinuePlaying': 'Keep Playing',
    'gameEndButton': 'End',
    'gameGenericError': 'An error occurred.',
    'gameMatchRateTitle': 'Canon Match Rate',
    'gameHintTitle': '💡 Hint',
    'gameHintInsufficientCoin': 'Not enough coins.',
    'gameHintFailed': 'Could not get hint.',
    'gameChoiceConservative': '🟢 Safe',
    'gameChoiceProgressive': '🔴 Bold',
    'gameChoiceMovement': '➡️ Move',
    'gameChoiceCost': '🪙 2',
    'gameHintCost': '🪙 1',
    'gameCustomInputHint': 'Custom input (🪙 10)',
    'gameStylePickerTitle': 'Select Style',
    'gameStyleAnime': 'Anime',
    'gameStyleWebtoon': 'Webtoon',
    'gameStyleSemiRealistic': 'Semi-Realistic',
    'gameStyleRealistic': 'Realistic',
    'gameImageGenFailed': 'Image generation failed.',
    'gameVideoGenFailed': 'Generation Failed',
    'gameVideoGenErrorContent': 'Video generation failed.\nGems have been automatically refunded.',
    'gameLoadingText': 'AI is continuing the story...',
    'gameInsufficientGem': 'Not enough gems. Go to the store?',
    'gameInsufficientCoin': 'Not enough coins. Go to the store?',
    'gameStorePopupTitle': 'Notice',
    'gameStorePopupCharge': 'Charge',
    'gameRateLimitError': 'Request limit exceeded. Please try again later.',
    'gameFirstPolicyRejected': 'Another player submitted first.',
    'gamePermissionDenied': 'Permission denied.',
    'gameNetworkError': 'A network error occurred.',
    'gameRatingDialogTitle': 'Enjoying this story?',
    'gameMultiWaiting': 'Waiting for other players...',
    'gameMultiWaitingCount': '{count}/{total} submitted',
    'gameDebugTitle': '🛠 Debug Info',
    'gameDebugTimePlaceSection': 'Time / Location',
    'gameDebugUnset': 'Unset',
    'gameDebugEventsSection': 'Event Status',
    'gameDebugCharSection': 'Character Status',
    'gameDebugAudioSection': 'Audio',
    'gameConflictHostText': 'Host\'s choice determines the result.',
    'gameConflictMajorityText': 'Most-voted choice is confirmed after all submit.',
    'gameConflictFirstText': 'First submitted choice is confirmed.',
    'gameTtsNotSupported': 'Voice support coming soon.',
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
    'ugcSavePublishedTooltip': 'Save Changes',
    'ugcDeleteTooltip': 'Delete Work',
    'ugcTitleLabel': 'Content Title',
    'ugcTitleHint': 'e.g. Knight Under the Moonlight',
    'ugcSynopsisLabel': 'Synopsis',
    'ugcSynopsisHint': 'Enter a short description to spark interest.',
    'ugcContextLabel': 'World Setting (Context)',
    'ugcContextHint': 'Describe the world and background in detail. Min {min} characters.',
    'ugcEraLabel': 'Era / Time Period',
    'ugcEraHint': 'e.g. Joseon mid-period, near-future dystopia, modern Korea',
    'ugcCoverImageExistingButton': 'Regenerate Cover (💎 1)',
    'ugcCoverImageNewButton': 'Generate Cover (💎 1)',
    'ugcFreeExtractButton': 'Free Extract',
    'ugcExtractingButton': 'Analyzing...',
    'ugcPaidExtractButton': 'Precision Extract  ◆ 1 Gem',
    'ugcExtractionFastDesc': 'Quick analysis, no gem required',
    'ugcExtractionPrecisionDesc': 'Scene-level analysis, recommended for long novels',
    'ugcParticipantsHeader': 'Player Settings',
    'ugcMaxPlayersLabel': 'Players',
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
    'ugcGameRulesHint': 'Enter multiplayer rules, prohibited actions, special rules, etc.',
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
    'ugcCharacterPublicLabel': 'Character Selection Public',
    'ugcCharactersSection': 'Characters',
    'ugcCountSuffix': '',
    'ugcRelationshipsSection': 'Relationships',
    'ugcEventsSection': 'Events',
    'ugcAudioSection': '🎵 Audio Settings',
    'ugcEvalButton': 'Free Hit Potential Evaluation',
    'ugcValidationTitleEmpty': 'Please enter a content title.',
    'ugcValidationCharName': 'Please enter a name for Character {index}.',
    'ugcValidationSynopsisShort': 'Synopsis must be at least {min} characters. (Current: {current})',
    'ugcValidationContextShort': 'World setting must be at least {min} characters. (Current: {current})',
    'ugcTimeLimitUnlimited': 'No Limit',
    'ugcTimeLimitMinSuffix': ' min',
    'ugcTimeLimitHourSuffix': ' hr',
    'ugcTimeReevalNow': 'Re-evaluation available now',
    'ugcTimeMinutesAfter': '{min} min later ({time})',
    'ugcTimeHoursAfter': '{h}h {m}m later ({time})',
    'ugcUnownedItemsTitle': 'Unowned Items Included',
    'ugcUnownedItemsDesc': 'Some audio items are not purchased.\nProceed excluding unavailable items?',
    'ugcUnownedItemsExclude': 'Exclude & Continue',
    'ugcDeleteTitle': 'Delete Work',
    'ugcDeleteContent': 'Delete this work?\nThis cannot be undone.',
    'ugcDeleteWarning': '⚠️ Cover and character images cannot be reused and will be auto-deleted after the retention period.',
    'ugcDeleteSuccess': 'Work deleted.',
    'ugcCoverPickerTitle': 'Select Cover Image',
    'ugcCoverPickerEmpty': 'No cover images generated.',
    'ugcCoverGenTitle': 'Generate Cover Image',
    'ugcCoverGenCharacters': 'Featured Characters',
    'ugcCoverGenMaxChars': '(max 3)',
    'ugcCoverGenStyleLabel': 'Style',
    'ugcCoverGenGenerate': 'Generate',
    'ugcCharImageGenStyleSelect': 'Select a style',
    'ugcCharImageGenLoading': 'Generating image...',
    'ugcCharImageModTitle': 'Modify Character Image',
    'ugcCharImageModQuestion': 'Modify the character image?',
    'ugcCharImageModButton': 'Modify',
    'ugcMediaLibError': 'Failed to load media library.',
    'ugcExtractExistingDisabled': 'Re-extraction for existing content will be supported after character edit API.',
    'ugcExtractNoTitle': 'Please enter a content title first.',
    'ugcExtractSynopsisShort': 'Synopsis must be at least {min} characters.',
    'ugcExtractContextShort': 'World setting must be at least {min} characters.',
    'ugcExtractOverlapTitle': 'Overwrite Structure',
    'ugcExtractOverlapContent': 'Replace current characters, relationships, and events with AI extraction results.',
    'ugcExtractButton': 'Extract',
    'ugcExtractResultSaved': 'Extraction results saved.',
    'ugcExtractError': 'Structure extraction failed.',
    'ugcExtractPaidTitle': 'Precision Extract',
    'ugcExtractPaidConfirmExisting': 'Current content will be replaced with AI results.\n1 gem will be consumed.',
    'ugcExtractPaidConfirmNew': 'Scene-level precision analysis will run.\n1 gem will be consumed. Continue?',
    'ugcExtractPaidButton': 'Extract (◆ 1 Gem)',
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
    'ugcEvalErrorScoreTooLow': 'Score below 60. Check re-evaluation time.',
    'ugcEvalErrorNetwork': 'A network error occurred.',
    'ugcAutoSaveError': 'Auto-save failed.',
    'ugcSaveError': 'Failed to save content.',
    'ugcCharIdError': 'Failed to get character ID.',
    'ugcContentLoadError': 'Failed to load content.',
    'ugcImageGenError': 'Image generation failed.',
    'ugcRegisterSuccess': 'Registered as private.',
    'ugcRegisterError': 'Registration failed.',
    'ugcAutoSaveSuccess': 'Draft saved.',
    'ugcSavePublishedTitle': 'Save Changes',
    'ugcSavePublishedDesc': 'Editing a published work sets it to saved and unpublishes it. Continue?',
    'ugcSavePublishedButton': 'Save',
    'ugcSavePublishedSuccess': 'Saved. Publication cancelled.',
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
    'ugcEmotionBgmTitle': 'Emotion BGM',
    'ugcEmotionJoy': 'Joy',
    'ugcEmotionAnger': 'Anger',
    'ugcEmotionSadness': 'Sadness',
    'ugcEmotionPleasure': 'Pleasure',
    'ugcRequiredAppearanceLabel': 'Required',
    'ugcPlayableLabel': 'Playable',
    'ugcCharImageGenButtonNew': 'Generate Character Image (💎 1)',
    'ugcCharImageGenButtonRegen': 'Regenerate Image (💎 1)',
    'ugcCharDeleteTooltip': 'Delete Character',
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
    'ugcEventPriority': 'Priority',
    'ugcEventRequiredChars': 'Required Characters',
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
    'ugcEvalReevalTimeLabel': 'Re-evaluation available at',
    'ugcEvalReevalLater': 'Re-evaluation available after 1 hour.',
    // Character field labels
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
    // Language Settings
    'langSettingsTitle': 'Language Settings',
    'langSettingsUiLanguage': 'UI Language',
    'langKo': '한국어', 'langEn': 'English', 'langJa': '日本語', 'langZh': '中文',
    'langSettingsSaved': 'Language settings saved.',
  };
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

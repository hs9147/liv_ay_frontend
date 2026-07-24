import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/auth_guard.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../services/ad_manager.dart';
import '../services/purchase_manager.dart';
import '../services/toss_payment_service.dart';
import '../widgets/common_app_bar_actions.dart';
import 'pro_subscription_screen.dart';
import '../core/app_colors.dart';

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key});

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen>
    with SingleTickerProviderStateMixin {
  // 카테고리 탭(UI세트/효과음세트/BGM세트/캐릭터BGM/음성컨셉) 노출 여부
  static const bool _showCategoryTabs = false;

  List<Map<String, dynamic>> _products = [];
  bool _isLoadingProducts = true;
  bool _isAdProcessing = false;
  final _gemExchangeCtrl = TextEditingController();

  late final TabController _tabController;

  // shop item tabs: category → (label, items, isLoading)
  static const _shopTabs = [
    ('ui_set', 'UI 세트'),
    ('sfx_set', '효과음 세트'),
    ('bgm_set', 'BGM 세트'),
    ('character_bgm_set', '캐릭터 BGM'),
    ('voice_concept', '음성 컨셉'),
  ];
  final Map<String, List<dynamic>> _shopItems = {};
  final Map<String, bool> _shopLoading = {};
  final Map<String, bool> _shopOwned = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) _onTabChanged(_tabController.index);
    });
    adManager.loadAd();
    _loadProducts();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _gemExchangeCtrl.dispose();
    super.dispose();
  }

  void _onTabChanged(int index) {
    if (index == 0) return;
    final category = _shopTabs[index - 1].$1;
    if (!_shopItems.containsKey(category)) _loadShopItems(category);
  }

  Future<void> _loadShopItems(String category) async {
    setState(() => _shopLoading[category] = true);
    try {
      final items = await apiClient.getShopItems(category: category);
      if (!mounted) return;
      setState(() {
        _shopItems[category] = items;
        _shopLoading[category] = false;
      });
    } catch (_) {
      if (mounted) setState(() => _shopLoading[category] = false);
    }
  }

  void _showPhoneRequiredDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).storePhoneRequiredTitle,
          style: TextStyle(color: ctx.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).storePhoneRequiredContent,
          style: TextStyle(color: ctx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).confirm,
              style: TextStyle(color: ctx.colors.accent),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _purchaseShopItem(Map<String, dynamic> item) async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    final itemId = item['item_id'] as String? ?? '';
    final name = item['name'] as String? ?? '';
    final gemCost = item['gem_cost'] as int? ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(name, style: TextStyle(color: ctx.colors.textPrimary)),
        content: Text(
          AppLocalizations.of(context).storeShopItemPurchaseConfirm('$gemCost'),
          style: TextStyle(color: ctx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: ctx.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.info),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).storePurchaseButton,
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final res = await apiClient.purchaseShopItem(itemId);
      if (!mounted) return;
      ref.invalidate(userProvider);
      setState(() => _shopOwned[itemId] = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message'] as String? ??
                AppLocalizations.of(context).storePurchaseSuccess,
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).storePurchaseFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _loadProducts() async {
    try {
      final res = await apiClient.getProducts();
      setState(() {
        _products = List<Map<String, dynamic>>.from(
          (res['products'] as List?) ?? [],
        );
        _isLoadingProducts = false;
      });
    } catch (_) {
      setState(() => _isLoadingProducts = false);
    }
  }

  Future<void> _watchAd() async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    setState(() => _isAdProcessing = true);
    // 시청 시작 시 남은 횟수를 UI에 먼저 반영(선차감)한다. 실제 DB 반영은 시청
    // 완료 시 백엔드 호출로 처리되며, 실패 시 아래 onError에서 되돌린다.
    ref.read(userProvider.notifier).adjustAdWatchCount(1);
    adManager.showAd(
      onRewardGranted: (coinBalance) {
        if (!mounted) return;
        ref.read(userProvider.notifier).syncBalance(coinBalance);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).storeAdRewardGranted),
          ),
        );
        setState(() => _isAdProcessing = false);
      },
      onError: (code) {
        ref.read(userProvider.notifier).adjustAdWatchCount(-1);
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        final msg = switch (code) {
          AdErrorCode.adDisabled => l10n.adErrorDisabled,
          AdErrorCode.webUnsupported => l10n.adErrorWebUnsupported,
          AdErrorCode.notReady => l10n.adErrorNotReady,
          AdErrorCode.playbackError => l10n.adErrorPlayback,
          AdErrorCode.dailyLimitExceeded => l10n.adErrorDailyLimitExceeded,
        };
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
        setState(() => _isAdProcessing = false);
        adManager.loadAd();
      },
    );
  }

  Future<void> _exchangeGems() async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    final amount = int.tryParse(_gemExchangeCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).storeExchangeInvalidAmount,
          ),
        ),
      );
      return;
    }
    try {
      final res = await apiClient.convertGemToCoin(amount);
      _gemExchangeCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message'] as String? ??
                  AppLocalizations.of(context).storeExchangeSuccess,
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).storeExchangeFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _buyCashProduct(String type, int amount, int cashCost) async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    final label = type.startsWith('gem')
        ? AppLocalizations.of(context).storePurchaseGemLabel('$amount')
        : AppLocalizations.of(context).storePurchaseCoinLabel('$amount');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).storePurchaseConfirmTitle,
          style: TextStyle(color: ctx.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(
            context,
          ).storePurchaseConfirmContent('$cashCost', label),
          style: TextStyle(color: ctx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: ctx.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.warning),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).storePurchaseButton,
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final res = await apiClient.cashPurchase(type, 1);
      if (!mounted) return;
      ref.invalidate(userProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message'] as String? ??
                AppLocalizations.of(context).storePurchaseSuccess,
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).storePurchaseFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final isTestMode = kIsWeb &&
        TossPaymentService.clientKey.startsWith('test_');

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(AppLocalizations.of(context).storeAppbarTitle),
            if (isTestMode) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: context.colors.warning.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: context.colors.warning, width: 1),
                ),
                child: Text(
                  'TEST',
                  style: TextStyle(
                    color: context.colors.warning,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: const [CommonAppBarActions()],
        bottom: _showCategoryTabs
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: context.colors.accent,
                labelColor: context.colors.textPrimary,
                unselectedLabelColor: context.colors.textDisabled,
                tabs: [
                  Tab(text: AppLocalizations.of(context).storeGemShopTab),
                  Tab(text: AppLocalizations.of(context).storeUiSetTab),
                  Tab(text: AppLocalizations.of(context).storeSfxSetTab),
                  Tab(text: AppLocalizations.of(context).storeBgmSetTab),
                  Tab(text: AppLocalizations.of(context).storeCharBgmTab),
                  Tab(text: AppLocalizations.of(context).storeVoiceConceptTab),
                ],
              )
            : null,
      ),
      body: _showCategoryTabs
          ? TabBarView(
              controller: _tabController,
              children: [
                // Tab 0: 보석상 (기존 내용)
                _buildGemShopTab(user),
                // Tabs 1-5: 커스텀 아이템 탭
                for (final (category, _) in _shopTabs)
                  _buildShopItemTab(category, user.gems),
              ],
            )
          : _buildGemShopTab(user),
    );
  }

  Widget _buildGemShopTab(UserState user) {
    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.dialogBg,
      onRefresh: () async => _loadProducts(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!user.isAdDisabled) ...[
              _buildSectionTitle(
                AppLocalizations.of(context).storeAdSectionTitle,
              ),
              const SizedBox(height: 12),
              _buildAdCard(user),
              const SizedBox(height: 28),
            ],
            _buildSectionTitle(
              AppLocalizations.of(context).storeGemExchangeTitle,
            ),
            const SizedBox(height: 12),
            _buildExchangeCard(user),
            const SizedBox(height: 28),
            _buildSectionTitle(
              AppLocalizations.of(context).storeGemPackagesTitle,
            ),
            const SizedBox(height: 12),
            if (kIsWeb && TossPaymentService.clientKey.startsWith('test_'))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.colors.warning.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: context.colors.warning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: context.colors.warning,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppLocalizations.of(context).storeTestModeNotice,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            _buildProductsSection(),
            const SizedBox(height: 12),
            _buildRefundPolicyNotice(),
            const SizedBox(height: 28),
            _buildSectionTitle(
              AppLocalizations.of(context).storeProSubscriptionTitle,
            ),
            const SizedBox(height: 12),
            _buildProSubscriptionCard(user),
            if (user.isProCreator) ...[
              const SizedBox(height: 28),
              _buildSectionTitle(
                AppLocalizations.of(context).storeProCashStoreTitle,
              ),
              const SizedBox(height: 4),
              Text(
                AppLocalizations.of(context).storeProCashStoreSubtitle,
                style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
              ),
              const SizedBox(height: 12),
              _buildProCashStore(),
            ],
            const SizedBox(height: 28),
            _buildRefundPolicyLink(),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildRefundPolicyNotice() {
    return GestureDetector(
      onTap: () async {
        final url = Uri.parse('https://cho-fam.web.app/liv-ay/refund-policy.html');
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.cardBg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: context.colors.textTertiary, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.of(context).storeRefundPolicyNotice,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: context.colors.textDisabled, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildRefundPolicyLink() {
    return GestureDetector(
      onTap: () async {
        final url = Uri.parse('https://cho-fam.web.app/liv-ay/refund-policy.html');
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.colors.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.policy, color: context.colors.textSecondary, size: 20),
                const SizedBox(width: 12),
                Text(
                  AppLocalizations.of(context).storeRefundPolicyTitle,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            Icon(Icons.open_in_new, color: context.colors.textTertiary, size: 18),
          ],
        ),
      ),
    );
  }


  Widget _buildShopItemTab(String category, int userGems) {
    final isLoading = _shopLoading[category] == true;
    final items = _shopItems[category] ?? [];

    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(color: context.colors.accent),
      );
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        color: context.colors.accent,
        backgroundColor: context.colors.dialogBg,
        onRefresh: () => _loadShopItems(category),
        child: SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: 300,
            child: Center(
              child: Text(
                AppLocalizations.of(context).storeNoShopItems,
                style: TextStyle(color: context.colors.textDisabled),
              ),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: context.colors.accent,
      backgroundColor: context.colors.dialogBg,
      onRefresh: () => _loadShopItems(category),
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) =>
            _buildShopItemCard(items[i] as Map<String, dynamic>, userGems),
      ),
    );
  }

  Widget _buildShopItemCard(Map<String, dynamic> item, int userGems) {
    final itemId = item['item_id'] as String? ?? '';
    final name = item['name'] as String? ?? '';
    final description = item['description'] as String? ?? '';
    final gemCost = item['gem_cost'] as int? ?? 0;
    final isOwned = _shopOwned[itemId] == true || (item['owned'] == true);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOwned ? Colors.green.withValues(alpha: 0.6) : context.colors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              description,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isOwned
                    ? Colors.grey.shade800
                    : (userGems >= gemCost
                          ? context.colors.info
                          : Colors.grey.shade700),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: isOwned ? null : () => _purchaseShopItem(item),
              child: Text(
                isOwned
                    ? AppLocalizations.of(context).storeShopItemOwned
                    : '💎 $gemCost',
                style: TextStyle(
                  color: isOwned ? context.colors.textDisabled : Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.bold,
        color: context.colors.textPrimary,
      ),
    );
  }

  Widget _buildAdCard(UserState user) {
    final adViewsLeft = 3 - user.adWatchCount;
    final canWatch = adViewsLeft > 0 && !_isAdProcessing;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purple.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).storeAdWatchTitle,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppLocalizations.of(
                  context,
                ).storeAdWatchRemaining('$adViewsLeft'),
                style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
              ),
            ],
          ),
          ElevatedButton(
            onPressed: canWatch ? _watchAd : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.accent,
              disabledBackgroundColor: Colors.grey.shade800,
            ),
            child: _isAdProcessing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: context.colors.textPrimary,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    AppLocalizations.of(context).storeAdWatchButton,
                    style: const TextStyle(color: Colors.white),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildExchangeCard(UserState user) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.info.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).storeExchangeGemsOwned,
                style: TextStyle(color: context.colors.textSecondary),
              ),
              Text(
                '💎 ${user.gems}',
                style: TextStyle(
                  color: context.colors.info,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _gemExchangeCtrl,
                  keyboardType: TextInputType.number,
                  enabled: user.gems > 0,
                  style: TextStyle(color: context.colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(
                      context,
                    ).storeExchangeGemsHint,
                    hintStyle: TextStyle(color: context.colors.textDisabled),
                    suffixText: AppLocalizations.of(
                      context,
                    ).storeExchangeGemsSuffix,
                    suffixStyle: TextStyle(color: context.colors.info),
                    filled: true,
                    fillColor: context.colors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: user.gems > 0 ? _exchangeGems : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.info,
                  disabledBackgroundColor: Colors.grey.shade800,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                ),
                child: Text(
                  AppLocalizations.of(context).storeExchangeButton,
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.black
                        : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductsSection() {
    if (_isLoadingProducts) {
      return Center(
        child: CircularProgressIndicator(color: context.colors.accent),
      );
    }
    if (_products.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).storeNoProducts,
          style: const TextStyle(color: Colors.grey),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.05,
      ),
      itemCount: _products.length,
      itemBuilder: (context, i) => _buildProductCard(_products[i]),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final productId = product['product_id'] as String? ?? '';
    final gemAmount = product['gem_amount'] as int? ?? 0;
    final priceKrw = product['price_krw'] as int? ?? 0;
    final label = product['label'] as String? ?? '';
    final isPopular = product['is_popular'] == true;

    return GestureDetector(
      onTap: () async {
        // 웹: 토스 결제 (비회원 접근 가능, confirm 시 로그인 필요)
        // 모바일: IAP (로그인 필요)
        purchaseManager.buyProduct(productId);
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPopular ? context.colors.info : context.colors.divider,
            width: isPopular ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isPopular)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: context.colors.info,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  AppLocalizations.of(context).storeProductBestLabel,
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Text(
              '💎 $gemAmount',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: context.colors.info,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              '₩${_fmtPrice(priceKrw)}',
              style: TextStyle(
                color: context.colors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProSubscriptionCard(UserState user) {
    return GestureDetector(
      onTap: () async {
        if (!await ensureLoggedIn()) return;
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProSubscriptionScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple.shade900, Colors.indigo.shade900],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.colors.accent.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Icon(
              Icons.workspace_premium,
              color: context.colors.accent,
              size: 32,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.isPro
                        ? AppLocalizations.of(context).storeProSubscribed
                        : AppLocalizations.of(
                            context,
                          ).storeProSubscriptionButton,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    user.isPro
                        ? AppLocalizations.of(context).storeProSubscribedDetail
                        : AppLocalizations.of(
                            context,
                          ).storeProSubscriptionPrice,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.colors.textDisabled),
          ],
        ),
      ),
    );
  }

  Widget _buildProCashStore() {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: _buildCashProductCard(
            icon: '💎',
            title: l10n.storeGemCount('10'),
            cost: l10n.storeCashCost('1000'),
            onTap: () => _buyCashProduct('gem_small', 10, 1000),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildCashProductCard(
            icon: '💎',
            title: l10n.storeGemCount('60'),
            cost: l10n.storeCashCost('5000'),
            onTap: () => _buyCashProduct('gem_large', 60, 5000),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildCashProductCard(
            icon: '💎',
            title: l10n.storeGemCount('300'),
            cost: l10n.storeCashCost('20,000'),
            onTap: () => _buyCashProduct('gem_mega', 300, 20000),
          ),
        ),
      ],
    );
  }

  Widget _buildCashProductCard({
    required String icon,
    required String title,
    required String cost,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.colors.warning.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              cost,
              style: TextStyle(
                color: context.colors.warning,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtPrice(int price) => price.toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
}

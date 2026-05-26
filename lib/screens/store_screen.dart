import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../services/ad_manager.dart';
import '../services/purchase_manager.dart';
import '../widgets/common_app_bar_actions.dart';
import 'transactions_screen.dart';
import 'pro_subscription_screen.dart';

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key});

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _products = [];
  bool _isLoadingProducts = true;
  bool _isAdProcessing = false;
  bool _dailyClaimed = false;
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

  Future<void> _purchaseShopItem(Map<String, dynamic> item) async {
    final itemId = item['item_id'] as String? ?? '';
    final name = item['name'] as String? ?? '';
    final gemCost = item['gem_cost'] as int? ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(name, style: const TextStyle(color: Colors.white)),
        content: Text('💎 $gemCost 보석으로 구매하시겠습니까?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('구매', style: TextStyle(color: Colors.black)),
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(res['message'] as String? ?? '구매 완료!'),
        backgroundColor: Colors.green.shade700,
      ));
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '구매에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _loadProducts() async {
    try {
      final res = await apiClient.getProducts();
      setState(() {
        _products = List<Map<String, dynamic>>.from(
            (res['products'] as List?) ?? []);
        _isLoadingProducts = false;
      });
    } catch (_) {
      setState(() => _isLoadingProducts = false);
    }
  }

  Future<void> _watchAd() async {
    setState(() => _isAdProcessing = true);
    adManager.showAd(
      onRewardGranted: () {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🎉 20코인이 지급되었습니다!')),
        );
        setState(() => _isAdProcessing = false);
      },
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
        setState(() => _isAdProcessing = false);
        adManager.loadAd();
      },
    );
  }

  Future<void> _exchangeGems() async {
    final amount = int.tryParse(_gemExchangeCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('올바른 보석 수량을 입력해 주세요.')),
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
                  res['message'] as String? ?? '교환 완료!')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '교환에 실패했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _buyCashProduct(
      String type, int amount, int cashCost) async {
    final label =
        type.startsWith('gem') ? '보석 ${amount}개' : '코인 ${amount}개';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('캐시 상품 구매',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '$cashCost 캐시로 $label를 구매하시겠습니까?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('구매',
                style: TextStyle(color: Colors.black)),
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
          content: Text(res['message'] as String? ?? '구매 완료!'),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '구매에 실패했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('상점'),
        actions: const [CommonAppBarActions()],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: Colors.purpleAccent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white38,
          tabs: const [
            Tab(text: '보석상'),
            Tab(text: 'UI 세트'),
            Tab(text: '효과음 세트'),
            Tab(text: 'BGM 세트'),
            Tab(text: '캐릭터 BGM'),
            Tab(text: '음성 컨셉'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 0: 보석상 (기존 내용)
          RefreshIndicator(
            color: Colors.purpleAccent,
            backgroundColor: const Color(0xFF1E1E1E),
            onRefresh: () async => _loadProducts(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!_dailyClaimed) ...[
                    _buildAttendanceBanner(),
                    const SizedBox(height: 20),
                  ],
                  if (!user.isAdDisabled) ...[
                    _buildSectionTitle('🎥 광고 보고 무료 코인'),
                    const SizedBox(height: 12),
                    _buildAdCard(user),
                    const SizedBox(height: 28),
                  ],
                  _buildSectionTitle('🔄 보석 → 코인 교환 (1보석 = 50코인)'),
                  const SizedBox(height: 12),
                  _buildExchangeCard(user),
                  const SizedBox(height: 28),
                  _buildSectionTitle('💎 보석 패키지 구매'),
                  const SizedBox(height: 12),
                  _buildProductsSection(),
                  const SizedBox(height: 28),
                  _buildSectionTitle('👑 PRO 구독'),
                  const SizedBox(height: 12),
                  _buildProSubscriptionCard(user),
                  if (user.isProCreator) ...[
                    const SizedBox(height: 28),
                    _buildSectionTitle('💰 PRO 크리에이터 전용 캐시 상점'),
                    const SizedBox(height: 4),
                    const Text(
                      '콘텐츠 수익으로 받은 캐시로 보석/코인을 구매할 수 있습니다.',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    _buildProCashStore(),
                  ],
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
          // Tabs 1-5: 커스텀 아이템 탭
          for (final (category, _) in _shopTabs)
            _buildShopItemTab(category, user.gems),
        ],
      ),
    );
  }

  Widget _buildShopItemTab(String category, int userGems) {
    final isLoading = _shopLoading[category] == true;
    final items = _shopItems[category] ?? [];

    if (isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.purpleAccent));
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        color: Colors.purpleAccent,
        backgroundColor: const Color(0xFF1E1E1E),
        onRefresh: () => _loadShopItems(category),
        child: const SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: 300,
            child: Center(
              child: Text('상품이 없습니다.',
                  style: TextStyle(color: Colors.white38)),
            ),
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: Colors.purpleAccent,
      backgroundColor: const Color(0xFF1E1E1E),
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
    final isOwned = _shopOwned[itemId] == true ||
        (item['owned'] == true);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOwned
              ? Colors.green.withValues(alpha: 0.6)
              : Colors.white12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Expanded(
            child: Text(description,
                style:
                    const TextStyle(color: Colors.white54, fontSize: 12),
                maxLines: 3,
                overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isOwned
                    ? Colors.grey.shade800
                    : (userGems >= gemCost
                        ? Colors.cyanAccent
                        : Colors.grey.shade700),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed:
                  isOwned ? null : () => _purchaseShopItem(item),
              child: Text(
                isOwned ? '보유 중' : '💎 $gemCost',
                style: TextStyle(
                  color: isOwned ? Colors.white38 : Colors.black,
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

  Widget _buildAttendanceBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.purple.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.purpleAccent),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('오늘의 출석 보상',
              style: TextStyle(fontSize: 16, color: Colors.white)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () async {
              try {
                final res = await apiClient.getDailyCoin();
                if (res['coin_balance'] != null) {
                  ref
                      .read(userProvider.notifier)
                      .syncBalance(res['coin_balance'] as int);
                }
                if (mounted) {
                  setState(() => _dailyClaimed = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content:
                            Text(res['message'] ?? '50 코인을 받았습니다!')),
                  );
                }
              } on DioException catch (e) {
                if (e.error is ApiException &&
                    (e.error as ApiException).statusCode == 429) {
                  if (mounted) {
                    setState(() => _dailyClaimed = true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('이미 오늘 출석 보상을 수령하셨습니다.')),
                    );
                  }
                }
              }
            },
            child: const Text('50 코인 받기',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title,
        style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white));
  }

  Widget _buildAdCard(UserState user) {
    final adViewsLeft = 3 - user.adWatchCount;
    final canWatch = adViewsLeft > 0 && !_isAdProcessing;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2C),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: Colors.purple.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('광고 시청 시 20코인',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15)),
              const SizedBox(height: 4),
              Text('오늘 $adViewsLeft회 남음 (최대 3회/일)',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12)),
            ],
          ),
          ElevatedButton(
            onPressed: canWatch ? _watchAd : null,
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                disabledBackgroundColor: Colors.grey.shade800),
            child: _isAdProcessing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Text('광고 보기',
                    style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildExchangeCard(UserState user) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2C),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: Colors.cyan.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('보유 보석',
                  style: TextStyle(color: Colors.white70)),
              Text('💎 ${user.gems}',
                  style: const TextStyle(
                      color: Colors.cyanAccent,
                      fontWeight: FontWeight.bold)),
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
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '교환할 보석 수량',
                    hintStyle:
                        const TextStyle(color: Colors.white38),
                    suffixText: '보석',
                    suffixStyle: const TextStyle(
                        color: Colors.cyanAccent),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: user.gems > 0 ? _exchangeGems : null,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.cyanAccent,
                    disabledBackgroundColor: Colors.grey.shade800,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14)),
                child: const Text('교환',
                    style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductsSection() {
    if (_isLoadingProducts) {
      return const Center(
          child: CircularProgressIndicator(
              color: Colors.purpleAccent));
    }
    if (_products.isEmpty) {
      return const Center(
          child: Text('현재 구매 가능한 상품이 없습니다.',
              style: TextStyle(color: Colors.grey)));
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
      onTap: () => purchaseManager.buyProduct(productId),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isPopular ? Colors.cyanAccent : Colors.white12,
            width: isPopular ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isPopular)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.cyanAccent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text('BEST',
                    style: TextStyle(
                        color: Colors.black,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
            Text('💎 $gemAmount',
                style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.cyanAccent)),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            Text(
              '₩${_fmtPrice(priceKrw)}',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProSubscriptionCard(UserState user) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => const ProSubscriptionScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple.shade900, Colors.indigo.shade900],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: Colors.purpleAccent.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            const Icon(Icons.workspace_premium,
                color: Colors.purpleAccent, size: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.isPro ? 'PRO 구독 중' : 'PRO 구독하기',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  Text(
                    user.isPro
                        ? '광고 제거 등 모든 혜택 이용 중'
                        : '₩29,000/월 · 광고 제거 외 다수 혜택',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38),
          ],
        ),
      ),
    );
  }

  Widget _buildProCashStore() {
    return Row(
      children: [
        Expanded(
          child: _buildCashProductCard(
            icon: '💎',
            title: '보석 11개',
            cost: '500 캐시',
            onTap: () => _buyCashProduct('gem_small', 11, 500),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildCashProductCard(
            icon: '💎',
            title: '보석 120개',
            cost: '5000 캐시',
            onTap: () => _buyCashProduct('gem_large', 120, 5000),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildCashProductCard(
            icon: '🪙',
            title: '코인 1200개',
            cost: '500 캐시',
            onTap: () => _buyCashProduct('coin_small', 1200, 500),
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
          color: const Color(0xFF1A1A2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: Colors.amber.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 28)),
            const SizedBox(height: 6),
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            const SizedBox(height: 4),
            Text(cost,
                style: const TextStyle(
                    color: Colors.amber,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  String _fmtPrice(int price) => price.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},');
}

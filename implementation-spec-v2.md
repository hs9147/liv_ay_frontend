# Liv-ay 프론트엔드 구체적 구현 명세서 (v2.0)

> **작성:** 프로젝트 책임자 코드 리뷰 + 실제 코드 검증 기반 (2026-05-05)
> **대상:** `hs9147/liv_ay_frontend`
> **개발 브랜치:** `claude/implementation-guidelines-3MFiw`
> **이전 문서:** `work-order-v1.md` → 본 문서(v2.0)로 대체
> **연계 문서:** `liv_ay_backend` 레포의 `documents/implementation-spec-v2.md`

---

## 0. 현황 확인 (2026-05-05 실제 코드 검증)

v1.0 업무지시서에서 지목한 결함 중 일부는 **이미 현재 브랜치에 수정 완료**되어 있다.

### 이미 해결된 항목 (재작업 불필요)

| # | 항목 | 상태 |
|---|------|------|
| F2 | iOS 결제 `apple_store` 오기 | ✅ `purchase_manager.dart` 이미 `'app_store'` 사용 |
| F-P1-4 | 슬롯 409 UX | ✅ `home_screen.dart._startGame` 이미 다이얼로그 처리 |

### 신규 발견 결함 + 미구현 화면 (이번 Sprint 대상)

| # | Severity | 증상 |
|---|----------|------|
| FE-FIX-1 | P0 | `user_provider.dart` 필드 매핑 일부 오류 → `adViewsToday` 필드 미존재, `adNoExpiry` BE에서 미반환 |
| FE-FIX-2 | P0 | `api_client.dart` baseUrl 하드코딩 플레이스홀더 (`https://api.liv-ay.com`) |
| FE-FIX-3 | P1 | `purchase_manager.dart` 결제 결과 `print`만 출력 → 사용자 피드백 부재 |
| FE-NEW-1 | P1 | 광고 off 구독 반영 (`ad_no_expiry` → 광고 숨김) |
| FE-NEW-2 | P1 | 마이페이지 화면 (닉네임 변경, 성인 인증, 탈퇴 UI) |
| FE-NEW-3 | P2 | UGC 캐릭터 추가 폼 (현재 1캐릭터 하드코딩, 최대 5명까지) |

---

## 1. FE-FIX-1: user_provider.dart 필드 매핑 수정 [P0]

**배경:** `/auth/me` 응답이 백엔드 `UserService.get_user_public()`에서 반환되는 구조에 맞춰 매핑되어야 함. 백엔드 `BE-FIX-5`로 응답이 보강되면 다음 필드를 모두 사용 가능:
- `coin`, `gem`, `subscription_plan`, `is_adult_verified`, `is_reward_eligible`
- `ad_no_expiry`, `ad_watch_count`, `withdraw_requested_at`, `nickname_changed_at`

### 파일: `lib/providers/user_provider.dart`

`UserState` 클래스에 누락 필드 추가:

```dart
class UserState {
  final int coins;
  final int gems;
  final bool isPro;
  final DateTime? subscriptionExpiresAt;
  final bool isRewardEligible;
  final bool isAdultVerified;          // ⬅ 신규
  final int adWatchCount;              // ⬅ 신규 (기존 adViewsToday 대체)
  final DateTime? adNoExpiry;
  final DateTime? withdrawRequestedAt; // ⬅ 신규
  final DateTime? nicknameChangedAt;   // ⬅ 신규
  final String nickname;

  const UserState({
    required this.coins,
    required this.gems,
    required this.isPro,
    this.subscriptionExpiresAt,
    required this.isRewardEligible,
    required this.isAdultVerified,
    required this.adWatchCount,
    this.adNoExpiry,
    this.withdrawRequestedAt,
    this.nicknameChangedAt,
    required this.nickname,
  });

  UserState.empty()
      : coins = 0,
        gems = 0,
        isPro = false,
        subscriptionExpiresAt = null,
        isRewardEligible = false,
        isAdultVerified = false,
        adWatchCount = 0,
        adNoExpiry = null,
        withdrawRequestedAt = null,
        nicknameChangedAt = null,
        nickname = '';

  // 광고 off 여부 (구독 중이거나 ad_no_expiry가 미래)
  bool get adsDisabled {
    if (isPro) return true;
    if (adNoExpiry == null) return false;
    return adNoExpiry!.isAfter(DateTime.now());
  }

  bool get hasPendingWithdraw => withdrawRequestedAt != null;

  UserState copyWith({
    int? coins,
    int? gems,
    bool? isPro,
    DateTime? subscriptionExpiresAt,
    bool? isRewardEligible,
    bool? isAdultVerified,
    int? adWatchCount,
    DateTime? adNoExpiry,
    DateTime? withdrawRequestedAt,
    DateTime? nicknameChangedAt,
    String? nickname,
  }) =>
      UserState(
        coins: coins ?? this.coins,
        gems: gems ?? this.gems,
        isPro: isPro ?? this.isPro,
        subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
        isRewardEligible: isRewardEligible ?? this.isRewardEligible,
        isAdultVerified: isAdultVerified ?? this.isAdultVerified,
        adWatchCount: adWatchCount ?? this.adWatchCount,
        adNoExpiry: adNoExpiry ?? this.adNoExpiry,
        withdrawRequestedAt: withdrawRequestedAt ?? this.withdrawRequestedAt,
        nicknameChangedAt: nicknameChangedAt ?? this.nicknameChangedAt,
        nickname: nickname ?? this.nickname,
      );
}
```

`fetchMe()` 내부 매핑:

```dart
Future<void> fetchMe() async {
  try {
    final data = await apiClient.getMe();
    DateTime? parseDt(dynamic v) =>
        v is String ? DateTime.tryParse(v) : null;
    state = UserState(
      coins: data['coin'] as int? ?? 0,
      gems: data['gem'] as int? ?? 0,
      isPro: (data['subscription_plan'] as String?) == 'pro',
      subscriptionExpiresAt: parseDt(data['subscription_expires_at']),
      isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
      isAdultVerified: data['is_adult_verified'] as bool? ?? false,
      adWatchCount: data['ad_watch_count'] as int? ?? 0,
      adNoExpiry: parseDt(data['ad_no_expiry']),
      withdrawRequestedAt: parseDt(data['withdraw_requested_at']),
      nicknameChangedAt: parseDt(data['nickname_changed_at']),
      nickname: data['nickname'] as String? ?? '',
    );
  } catch (e) {
    // 인터셉터의 ApiException은 호출부에서 처리
    rethrow;
  }
}
```

### 검증
- 로그인 후 홈 화면 → 코인/보석 잔액이 0이 아닌 실제 값 표시
- pro 구독자 → `userState.isPro == true`, `adsDisabled == true`
- 탈퇴 요청한 계정 로그인 → `hasPendingWithdraw == true`

---

## 2. FE-FIX-2: API baseUrl 환경변수화 [P0]

### 파일: `lib/core/api_client.dart`

**Before (line ~20-25):**
```dart
static const String _baseUrl = 'https://api.liv-ay.com/api/v1';
```

**After:**
```dart
static const String _baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api.liv-ay.com/api/v1',
);
```

### 빌드 명령어 (개발/릴리즈 분리)

```bash
# 로컬 백엔드 연동
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1   # Android 에뮬레이터
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1   # iOS 시뮬레이터

# 스테이징 / 프로덕션
flutter build apk --dart-define=API_BASE_URL=https://liv-ay-backend-xxx-an.a.run.app/api/v1
flutter build ipa --dart-define=API_BASE_URL=https://liv-ay-backend-xxx-an.a.run.app/api/v1
```

### CI/CD 권장 (`.github/workflows/build.yml` 등)
```yaml
env:
  API_BASE_URL: ${{ secrets.API_BASE_URL }}
- run: flutter build apk --dart-define=API_BASE_URL=${{ env.API_BASE_URL }}
```

### 검증
`flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1` → 로컬 FastAPI 서버 정상 호출.

---

## 3. FE-FIX-3: 결제 피드백 SnackBar 추가 [P1]

### 파일 1: `lib/main.dart`

최상단 또는 별도 파일에 글로벌 navigator key 정의:

```dart
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// MaterialApp에 적용
return MaterialApp(
  navigatorKey: navigatorKey,
  // ...
);

// PurchaseManager 초기화
purchaseManager.initialize(
  navigatorKey: navigatorKey,
  container: ProviderScope.containerOf(context, listen: false),
);
```

### 파일 2: `lib/services/purchase_manager.dart`

`PurchaseManager`에 navigator key + ProviderContainer 주입:

```dart
class PurchaseManager {
  GlobalKey<NavigatorState>? _navigatorKey;
  ProviderContainer? _container;

  void initialize({
    required GlobalKey<NavigatorState> navigatorKey,
    required ProviderContainer container,
  }) {
    _navigatorKey = navigatorKey;
    _container = container;
    // 기존 stream subscription 등 초기화 로직
  }

  // 결제 성공 처리
  void _onPurchaseSuccess(String productId) {
    final ctx = _navigatorKey?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final gems = _gemAmountOf(productId);
    final msg = gems > 0
        ? '$gems보석이 충전되었습니다!'
        : '결제가 완료되었습니다.';
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green),
    );
    _container?.read(userProvider.notifier).fetchMe();
  }

  // 결제 실패 처리
  void _onPurchaseFailure(String reason) {
    final ctx = _navigatorKey?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text('결제 검증에 실패했습니다. 영수증을 보관해 주세요.\n($reason)'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 6),
      ),
    );
  }

  int _gemAmountOf(String productId) {
    const map = {
      'gem_1_1100': 1,
      'gem_6_5500': 6,
      'gem_30_22000': 30,
    };
    return map[productId] ?? 0;
  }
}
```

기존 `print('Purchase verified: ...')` / `print('Purchase verification failed: ...')` 호출을 모두 위 메서드로 교체.

### 검증
- sandbox 계정으로 `gem_6_5500` 구매 → "6보석이 충전되었습니다!" SnackBar + 잔액 갱신
- 백엔드 모킹 검증 실패 → "결제 검증에 실패했습니다..." SnackBar

---

## 4. FE-NEW-1: 광고 off 구독 반영 [P1]

**의존:** FE-FIX-1로 `UserState.adsDisabled` 게터가 추가되어 있음.

### 파일: `lib/services/ad_manager.dart`

광고 표시 진입점들에서 `adsDisabled` 체크:

```dart
class AdManager {
  Future<void> showRewardedAd({
    required BuildContext context,
    required VoidCallback onReward,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final userState = container.read(userProvider);

    if (userState.adsDisabled) {
      // 광고 비활성 사용자: 광고 시청 흐름 자체를 차단
      // (의도적으로 보상 지급 X — 광고 시청 코인은 광고 노출 대가)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('광고 제거 구독 사용자는 광고 시청이 제한됩니다.')),
      );
      return;
    }
    // 기존 광고 표시 로직
  }

  // 배너 광고 위젯
  Widget? bannerWidget(BuildContext context) {
    final userState = ProviderScope.containerOf(context, listen: false)
        .read(userProvider);
    if (userState.adsDisabled) return null;
    // 기존 배너 위젯 반환
  }
}
```

배너를 배치하는 화면들 (`home_screen.dart` 등)에서:
```dart
final banner = adManager.bannerWidget(context);
if (banner != null) banner,
```

### 검증
- pro 구독자: 보상 광고 시청 버튼 탭 → SnackBar "광고 제거 구독 사용자는..."
- pro 구독자: 홈 화면 배너 영역 미렌더링
- 일반 사용자: 광고 정상 노출

---

## 5. FE-NEW-2: 마이페이지 화면 [P1]

**의존:** 백엔드 `BE-FIX-2` (닉네임 변경), `BE-FIX-3` (성인 인증) 완료.

### 파일 1: `lib/core/api_client.dart`

신규 메서드 추가:

```dart
Future<Map<String, dynamic>> updateNickname(String nickname) async {
  final response = await _dio.patch(
    '/auth/nickname',
    data: {'nickname': nickname},
  );
  return response.data as Map<String, dynamic>;
}

Future<Map<String, dynamic>> adultVerify() async {
  final response = await _dio.post('/auth/adult-verify');
  return response.data as Map<String, dynamic>;
}

Future<Map<String, dynamic>> requestWithdraw() async {
  final response = await _dio.post('/auth/withdraw');
  return response.data as Map<String, dynamic>;
}

Future<void> cancelWithdraw() async {
  await _dio.delete('/auth/withdraw');
}
```

### 파일 2: `lib/screens/my_page_screen.dart` (신규)

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';

class MyPageScreen extends ConsumerWidget {
  const MyPageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('마이페이지')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 프로필 카드
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(user.nickname),
              subtitle: Text(
                '${user.coins}코인 · ${user.gems}보석'
                '${user.isPro ? " · PRO" : ""}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => _showNicknameDialog(context, ref, user.nickname),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 성인 인증
          ListTile(
            leading: const Icon(Icons.verified_user),
            title: const Text('성인 인증'),
            subtitle: Text(user.isAdultVerified ? '완료' : '미완료 (성인 콘텐츠 접근 제한)'),
            trailing: user.isAdultVerified
                ? const Icon(Icons.check_circle, color: Colors.green)
                : ElevatedButton(
                    onPressed: () => _doAdultVerify(context, ref),
                    child: const Text('인증하기'),
                  ),
          ),

          const Divider(),

          // 탈퇴
          if (!user.hasPendingWithdraw)
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.red),
              title: const Text('탈퇴', style: TextStyle(color: Colors.red)),
              subtitle: const Text('탈퇴 요청 후 24시간 보류 기간이 있습니다.'),
              onTap: () => _confirmWithdraw(context, ref),
            )
          else
            ListTile(
              leading: const Icon(Icons.cancel, color: Colors.orange),
              title: const Text('탈퇴 취소'),
              subtitle: Text(
                '탈퇴 요청됨: ${user.withdrawRequestedAt?.toLocal()}\n24시간 이내 취소 가능',
              ),
              onTap: () => _cancelWithdraw(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _showNicknameDialog(
    BuildContext context, WidgetRef ref, String current,
  ) async {
    final controller = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('닉네임 변경'),
        content: TextField(
          controller: controller,
          maxLength: 20,
          decoration: const InputDecoration(hintText: '새 닉네임 (2~20자)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('변경')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.updateNickname(controller.text.trim());
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('닉네임이 변경되었습니다.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _doAdultVerify(BuildContext context, WidgetRef ref) async {
    // TODO P2: 외부 PASS/NICE SDK 연동
    // 지금은 사용자 동의만 받고 백엔드 플래그 변경
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('성인 인증'),
        content: const Text('만 19세 이상이며 성인 콘텐츠 이용에 동의합니까?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('아니오')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('예')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.adultVerify();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('성인 인증이 완료되었습니다.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _confirmWithdraw(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('탈퇴 요청'),
        content: const Text(
          '탈퇴 요청 시 24시간 후 계정이 영구 삭제되며,\n'
          '보유 코인/보석/콘텐츠가 모두 사라집니다.\n\n'
          '24시간 이내에는 취소할 수 있습니다.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('탈퇴 요청', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.requestWithdraw();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('탈퇴 요청이 접수되었습니다. 24시간 이내 취소 가능합니다.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _cancelWithdraw(BuildContext context, WidgetRef ref) async {
    try {
      await apiClient.cancelWithdraw();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('탈퇴 요청이 취소되었습니다.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    }
  }
}
```

### 파일 3: `lib/screens/main_navigation.dart`

탭 구성에 마이페이지 진입 경로 추가 (CreatorDashboard 내 메뉴로 추가하거나 별도 탭으로 분리):

```dart
// CreatorDashboard 내 ListTile로 추가하는 안:
ListTile(
  leading: const Icon(Icons.person_outline),
  title: const Text('마이페이지'),
  onTap: () => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const MyPageScreen()),
  ),
),
```

### 검증 (E2E)
1. 마이페이지 진입 → 닉네임/잔액 표시
2. 닉네임 변경 → 200 → SnackBar "닉네임이 변경되었습니다." → 마이페이지 갱신
3. 30일 이내 재변경 → 429 → SnackBar "30일에 1회만 변경 가능..."
4. 성인 인증 버튼 → 동의 다이얼로그 → 200 → 버튼이 "완료" 체크 아이콘으로 변경
5. 탈퇴 요청 → 200 → 마이페이지에 "탈퇴 취소" 버튼 노출
6. 탈퇴 취소 → 200 → "탈퇴 취소되었습니다."
7. **(백엔드 검증)** 24시간 경과 후 어드민 `/admin/execute-withdrawals` 호출 → 해당 계정 비활성화
8. **(백엔드 검증)** 24시간 미경과 시 어드민 트리거에 처리되지 않음

---

## 6. FE-NEW-3: UGC 캐릭터 폼 확장 [P2]

### 파일: `lib/screens/ugc_creation_screen.dart`

캐릭터 데이터 모델 + 동적 폼:

```dart
class _CharacterInput {
  String name;
  String personality;
  String speechStyle;
  String? imageDescription;
  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.imageDescription,
  });
}

// State
final List<_CharacterInput> _characters = [_CharacterInput()];

// 추가 버튼
if (_characters.length < 5)
  TextButton.icon(
    icon: const Icon(Icons.add),
    label: Text('캐릭터 추가 (${_characters.length}/5)'),
    onPressed: () => setState(() => _characters.add(_CharacterInput())),
  ),

// 캐릭터 카드 (인덱스별)
ListView.builder(
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  itemCount: _characters.length,
  itemBuilder: (ctx, i) {
    final c = _characters[i];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Text('캐릭터 ${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                if (_characters.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _characters.removeAt(i)),
                  ),
              ],
            ),
            TextFormField(
              initialValue: c.name,
              decoration: const InputDecoration(labelText: '이름'),
              onChanged: (v) => c.name = v,
              validator: (v) => (v == null || v.trim().isEmpty) ? '필수' : null,
            ),
            TextFormField(
              initialValue: c.personality,
              decoration: const InputDecoration(labelText: '성격'),
              onChanged: (v) => c.personality = v,
            ),
            TextFormField(
              initialValue: c.speechStyle,
              decoration: const InputDecoration(labelText: '말투'),
              onChanged: (v) => c.speechStyle = v,
            ),
            TextFormField(
              initialValue: c.imageDescription,
              decoration: const InputDecoration(labelText: '외형 묘사 (선택)'),
              onChanged: (v) => c.imageDescription = v.isEmpty ? null : v,
            ),
          ],
        ),
      ),
    );
  },
),
```

API 전송 시:

```dart
final characters = _characters.map((c) => {
  'name': c.name,
  'personality': c.personality,
  'speech_style': c.speechStyle,
  if (c.imageDescription != null) 'image_description': c.imageDescription,
}).toList();

await apiClient.createContent({
  'title': _titleController.text,
  'description': _descController.text,
  'genre': _selectedGenre,
  'characters': characters,
  // ...
});
```

### 검증
- 캐릭터 1명 입력 → 콘텐츠 생성 정상
- 캐릭터 3명 입력 → Firestore `characters` 배열 길이 3 확인
- 캐릭터 5명 입력 후 추가 버튼 비활성화
- 캐릭터 1명만 남은 상태에서 삭제 아이콘 미표시 (최소 1명 보장)

---

## 7. P2 백로그 (이번 Sprint 제외)

- 현금화 화면 (`/credit/cashout`): 프로 등급 + 10,000 크레딧 이상 진입 가능
- 거래 내역 화면 (`/credit/transactions`)
- 신고 화면 (`/content/{id}/report`)
- 캐릭터 채팅 화면 (`/game/chat/{character_id}`)
- 게임 세션 목록/이어하기 화면 (`/game/sessions`)
- 이미지 생성 UI (`/image/generate` — 캐릭터 카드 일러스트)
- AdMob 광고 단위 ID 운영값 교체 (`ad_manager.dart`)
- IAP 상품 ID 양 스토어 등록 + sandbox e2e
- Firebase 운영 키 파일 반영 (`flutterfire configure`)
- 위젯/통합 테스트: gameplay_screen Optimistic UI, lifecycle pause 동작

---

## 8. 변경하지 말 것 (헌법 조항)

- `lib/screens/gameplay_screen.dart` — `WidgetsBindingObserver` + `_sessionSub.pause()/resume()` 패턴 (DB 비용 방어)
- `lib/widgets/rating_stars.dart` — `should_show_rating` 서버 플래그 의존
- `lib/core/api_client.dart` 인터셉터 — `getIdToken()` 캐시 우선, 401 시에만 force refresh (Firebase 할당량 보호)
- 클라이언트 코인/턴 직접 계산 금지 (어뷰징 방어)

---

## 9. 작업 실행 순서 (프론트엔드 단독 기준)

### Day 1 — P0 즉시 수정
1. **FE-FIX-1**: user_provider.dart 필드 매핑 보강 (백엔드 BE-FIX-5 배포 후)
2. **FE-FIX-2**: api_client.dart baseUrl 환경변수화
3. 커밋: `fix: expand user state mapping, env-based API URL`

### Day 2 — P1 기능 추가
4. **FE-FIX-3**: purchase_manager.dart SnackBar 피드백 + navigatorKey
5. **FE-NEW-1**: ad_manager.dart 광고 off 체크
6. **FE-NEW-2**: my_page_screen.dart 마이페이지 (BE-FIX-2/3 배포 후)
7. 커밋: `feat: my page, purchase feedback, ad-off subscription`

### Day 3 — P2 UX 보강
8. **FE-NEW-3**: ugc_creation_screen.dart 멀티 캐릭터 폼
9. 커밋: `feat: multi-character UGC form`

### Day 4 — 검증
10. `flutter analyze` 무경고
11. 본 문서의 검증 시나리오 E2E 통과
12. iOS / Android 빌드 양쪽 동일 통과

---

## 10. 핵심 파일 인덱스 (수정 대상)

| 파일 | 변경 내용 |
|------|----------|
| `lib/providers/user_provider.dart` | UserState 필드 추가, fetchMe 매핑 수정 |
| `lib/core/api_client.dart` | baseUrl env-var, updateNickname/adultVerify/withdraw 메서드 추가 |
| `lib/services/purchase_manager.dart` | SnackBar 피드백 + navigatorKey/container 주입 |
| `lib/services/ad_manager.dart` | adsDisabled 체크 로직 |
| `lib/main.dart` | navigatorKey 정의 + PurchaseManager 초기화 |
| `lib/screens/my_page_screen.dart` | 신규 생성 (닉네임, 성인 인증, 탈퇴) |
| `lib/screens/main_navigation.dart` | 마이페이지 진입 경로 추가 |
| `lib/screens/ugc_creation_screen.dart` | 멀티 캐릭터 폼 |

---

## 11. 백엔드 연계 (참조)

본 문서의 변경은 다음 백엔드 작업과 짝을 이룬다 (`liv_ay_backend` 레포 `documents/implementation-spec-v2.md` 참조):

- FE-FIX-1 ⇄ BE-FIX-5 (`get_user_public()` 응답 보강)
- FE-NEW-2 (마이페이지 닉네임 변경) ⇄ BE-FIX-2 (`PATCH /auth/nickname`)
- FE-NEW-2 (마이페이지 성인 인증) ⇄ BE-FIX-3 (`POST /auth/adult-verify`)
- FE-NEW-2 (탈퇴) ⇄ BE-FIX-4 (`/admin/execute-withdrawals` Cloud Scheduler)
- 기존 UGC 퍼블리시 호출 ⇄ BE-FIX-1 (`POST /content/{id}/publish`)

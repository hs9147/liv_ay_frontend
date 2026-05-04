class UserProfile {
  final String uid;
  final String nickname;
  final String subscriptionPlan; // "free", "pro"
  final int coin;
  final int gem;
  final bool isAdultVerified;
  final DateTime? adNoExpiry; // 광고 끄기 만료 시간

  UserProfile({
    required this.uid,
    required this.nickname,
    required this.subscriptionPlan,
    required this.coin,
    required this.gem,
    required this.isAdultVerified,
    this.adNoExpiry,
  });

  // 백엔드의 JSON을 Flutter 객체로 변환
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      uid: json['uid'] ?? '',
      nickname: json['nickname'] ?? '무명',
      subscriptionPlan: json['subscription_plan'] ?? 'free',
      coin: json['coin'] ?? 0,
      gem: json['gem'] ?? 0,
      isAdultVerified: json['is_adult_verified'] ?? false,
      adNoExpiry: json['ad_no_expiry'] != null 
          ? DateTime.parse(json['ad_no_expiry']) 
          : null,
    );
  }
}
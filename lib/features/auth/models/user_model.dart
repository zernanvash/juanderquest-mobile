class ExplorerLevel {
  final int level;
  final String title;
  final int xp;
  final int nextLevelXp;
  final int currentTierBaseXp;

  const ExplorerLevel({
    required this.level,
    required this.title,
    required this.xp,
    required this.nextLevelXp,
    required this.currentTierBaseXp,
  });

  factory ExplorerLevel.fromJson(Map<String, dynamic> json) {
    return ExplorerLevel(
      level: (json['level'] as num?)?.toInt() ?? 1,
      title: json['title']?.toString() ?? '',
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      nextLevelXp: (json['next_level_xp'] as num?)?.toInt() ?? 100,
      currentTierBaseXp: (json['current_tier_base_xp'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'level': level,
        'title': title,
        'xp': xp,
        'next_level_xp': nextLevelXp,
        'current_tier_base_xp': currentTierBaseXp,
      };
}

class UserModel {
  final String id;
  final String seedId;
  final String displayName;
  final String email;
  final String avatarUrl;
  final String role;
  final int demoPoints;
  final String? walletAddress;
  final int mjdqBalance;
  final int jdqGovernanceBalance;
  final int scoutReputation;
  final Map<String, dynamic>? cosmetics;
  final ExplorerLevel? explorer;

  UserModel({
    required this.id,
    required this.seedId,
    required this.displayName,
    required this.email,
    required this.avatarUrl,
    required this.role,
    required this.demoPoints,
    this.walletAddress,
    this.mjdqBalance = 0,
    this.jdqGovernanceBalance = 0,
    this.scoutReputation = 0,
    this.cosmetics,
    this.explorer,
  });

  int get points => demoPoints;
  String get handle => seedId.isNotEmpty
      ? '@$seedId'
      : '@${id.substring(0, id.length > 8 ? 8 : id.length)}';

  /// The handle to show travelers, or null when it is only an auto-generated
  /// account id (`usr-…`). Owner 2026-11-05 (Plan 75n): hide those. Always
  /// exactly one leading "@".
  String? get publicHandle {
    final raw = seedId.trim().replaceFirst(RegExp(r'^@+'), '');
    if (raw.isEmpty ||
        RegExp(r'^usr-[0-9a-f-]+$', caseSensitive: false).hasMatch(raw)) {
      return null;
    }
    // Plan 93b WP-1.3: wallet-derived ids show as @0xFAdD…9671 (display only).
    final wallet = RegExp(r'^(?:wallet:)?(0x[0-9a-f]{40})$', caseSensitive: false)
        .firstMatch(raw);
    if (wallet != null) {
      final address = wallet.group(1)!;
      return '@${address.substring(0, 6)}…${address.substring(address.length - 4)}';
    }
    return '@$raw';
  }

  bool get hasBoundWallet =>
      walletAddress != null && walletAddress!.trim().isNotEmpty;
  String? get formattedWalletAddress {
    if (walletAddress == null || walletAddress!.trim().isEmpty) return null;
    final clean = walletAddress!.trim();
    if (clean.length < 10) return clean;
    return '${clean.substring(0, 6)}...${clean.substring(clean.length - 4)}';
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final demoPointsVal = (json['demo_points'] as num?)?.toInt() ?? 0;
    return UserModel(
      id: json['id'] ?? '',
      seedId: json['seed_id'] ?? '',
      displayName: json['display_name'] ?? 'Traveler',
      email: json['email'] ?? '',
      avatarUrl: json['avatar_url'] ?? '',
      role: json['role'] ?? 'user',
      demoPoints: demoPointsVal,
      walletAddress: json['wallet_address'] as String?,
      mjdqBalance:
          (json['mjdq_balance'] as num?)?.toInt() ?? (demoPointsVal * 1000),
      jdqGovernanceBalance:
          (json['jdq_governance_balance'] as num?)?.toInt() ?? 0,
      scoutReputation: (json['scout_reputation'] as num?)?.toInt() ?? 0,
      cosmetics: json['cosmetics'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['cosmetics'])
          : null,
      explorer: json['explorer'] is Map<String, dynamic>
          ? ExplorerLevel.fromJson(
              Map<String, dynamic>.from(json['explorer']),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seed_id': seedId,
        'display_name': displayName,
        'email': email,
        'avatar_url': avatarUrl,
        'role': role,
        'demo_points': demoPoints,
        'wallet_address': walletAddress,
        'mjdq_balance': mjdqBalance,
        'jdq_governance_balance': jdqGovernanceBalance,
        'scout_reputation': scoutReputation,
        'cosmetics': cosmetics,
        'explorer': explorer?.toJson(),
      };

  UserModel copyWith({
    int? demoPoints,
    String? walletAddress,
    int? mjdqBalance,
    int? jdqGovernanceBalance,
    int? scoutReputation,
    Map<String, dynamic>? cosmeticsData,
    ExplorerLevel? explorer,
  }) {
    return UserModel(
      id: id,
      seedId: seedId,
      displayName: displayName,
      email: email,
      avatarUrl: avatarUrl,
      role: role,
      demoPoints: demoPoints ?? this.demoPoints,
      walletAddress: walletAddress ?? this.walletAddress,
      mjdqBalance: mjdqBalance ?? this.mjdqBalance,
      jdqGovernanceBalance: jdqGovernanceBalance ?? this.jdqGovernanceBalance,
      scoutReputation: scoutReputation ?? this.scoutReputation,
      cosmetics: cosmeticsData ?? cosmetics,
      explorer: explorer ?? this.explorer,
    );
  }
}

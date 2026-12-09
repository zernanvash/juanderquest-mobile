import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';

class ChainInfoModel {
  const ChainInfoModel({
    required this.chainId,
    required this.name,
    required this.currency,
    required this.isTestnet,
    required this.explorer,
    required this.confirmations,
    required this.mintingEnabled,
    required this.tokenContract,
    required this.distributorContract,
    required this.badgeContract,
  });

  final int chainId;
  final String name;
  final String currency;
  final bool isTestnet;
  final String explorer;
  final int confirmations;
  final bool mintingEnabled;
  final String tokenContract;
  final String distributorContract;
  final String badgeContract;

  static const ChainInfoModel amoyFallback = ChainInfoModel(
    chainId: 80002,
    name: 'Polygon Amoy',
    currency: 'POL',
    isTestnet: true,
    explorer: 'https://amoy.polygonscan.com',
    confirmations: 64,
    mintingEnabled: false,
    tokenContract: '0x575c4B5b2E046AcCb003ba852dF185126d6197b9',
    distributorContract: '0x3542402bcB93e142437779EEEa9e16D7163854ce',
    badgeContract: '0xC9b1Cc4f980edf71daCa182944ECb67E494B3E9b',
  );

  String addressUrl(String address) =>
      '${explorer.replaceAll(RegExp(r'/+$'), '')}/address/$address';

  factory ChainInfoModel.fromJson(Map<String, dynamic> json) {
    final contracts = json['contracts'] is Map
        ? Map<String, dynamic>.from(json['contracts'] as Map)
        : const <String, dynamic>{};
    return ChainInfoModel(
      chainId: (json['chainId'] as num?)?.toInt() ?? amoyFallback.chainId,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : amoyFallback.name,
      currency: (json['currency'] as String?)?.trim().isNotEmpty == true
          ? json['currency'] as String
          : amoyFallback.currency,
      isTestnet: json['isTestnet'] is bool ? json['isTestnet'] as bool : true,
      explorer: (json['explorer'] as String?)?.trim().isNotEmpty == true
          ? json['explorer'] as String
          : amoyFallback.explorer,
      confirmations: (json['confirmations'] as num?)?.toInt() ??
          amoyFallback.confirmations,
      mintingEnabled: json['mintingEnabled'] is bool
          ? json['mintingEnabled'] as bool
          : false,
      tokenContract: (contracts['token'] as String?)?.trim().isNotEmpty == true
          ? contracts['token'] as String
          : amoyFallback.tokenContract,
      distributorContract:
          (contracts['distributor'] as String?)?.trim().isNotEmpty == true
              ? contracts['distributor'] as String
              : amoyFallback.distributorContract,
      badgeContract: (contracts['badge'] as String?)?.trim().isNotEmpty == true
          ? contracts['badge'] as String
          : amoyFallback.badgeContract,
    );
  }
}

class OnChainBadgeItem {
  const OnChainBadgeItem({
    required this.awardId,
    required this.title,
    required this.description,
    required this.state,
    this.tokenId,
    this.txUrl,
    this.tokenUrl,
  });

  final String awardId;
  final String title;
  final String description;
  final String state;
  final String? tokenId;
  final String? txUrl;
  final String? tokenUrl;

  String get stateLabel => switch (state) {
        'on_chain' => 'On-Chain',
        'minting' => 'Minting…',
        'queued' => 'Queued',
        'pending_wallet' => 'Link Wallet',
        'failed' => 'Delayed',
        'revoked' => 'Revoked',
        'test_only' => 'Test Only',
        _ => 'Recorded',
      };
}

class OnChainBadgesBundle {
  const OnChainBadgesBundle({
    required this.walletAddress,
    required this.mintingEnabled,
    required this.badges,
  });

  final String? walletAddress;
  final bool mintingEnabled;
  final List<OnChainBadgeItem> badges;

  static const OnChainBadgesBundle empty = OnChainBadgesBundle(
    walletAddress: null,
    mintingEnabled: false,
    badges: [],
  );
}

class WalletAccountMeta {
  const WalletAccountMeta({
    this.authMode,
    this.emailChangeEligible,
    this.emailChangeReason,
  });

  final String? authMode;
  final bool? emailChangeEligible;
  final String? emailChangeReason;

  /// Plain-language status for the server's reason code (never show the code).
  String? get emailChangeBadge => switch (emailChangeReason) {
        'WALLET_REQUIRED_FOR_EMAIL_CHANGE' => 'NEEDS WALLET',
        'EMAIL_CHANGE_COOLDOWN' => 'PLEASE WAIT',
        _ => null,
      };

  String? get emailChangeText => switch (emailChangeReason) {
        'WALLET_REQUIRED_FOR_EMAIL_CHANGE' =>
          'Link a wallet first. Changing your login email needs a wallet signature plus an email code.',
        'EMAIL_CHANGE_COOLDOWN' =>
          'You changed your email recently. Please wait before changing it again.',
        _ => null,
      };

  static const WalletAccountMeta empty = WalletAccountMeta();
}

final chainInfoProvider =
    FutureProvider.autoDispose<ChainInfoModel>((ref) async {
  try {
    final dio = ref.read(apiClientProvider).dio;
    final res = await dio.get('/chain/info');
    if (res.statusCode == 200 &&
        res.data is Map &&
        res.data['success'] == true &&
        res.data['data'] is Map) {
      return ChainInfoModel.fromJson(
        Map<String, dynamic>.from(res.data['data'] as Map),
      );
    }
  } catch (_) {}
  return ChainInfoModel.amoyFallback;
});

/// How often the badge list re-checks while a badge is queued or minting.
final onChainBadgesPollIntervalProvider =
    Provider<Duration>((ref) => const Duration(seconds: 20));

final onChainBadgesProvider =
    FutureProvider.autoDispose<OnChainBadgesBundle>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return OnChainBadgesBundle.empty;
  try {
    final dio = ref.read(apiClientProvider).dio;
    final res = await dio.get('/me/chain/badges');
    if (res.statusCode == 200 &&
        res.data is Map &&
        res.data['success'] == true &&
        res.data['data'] is Map) {
      final data = Map<String, dynamic>.from(res.data['data'] as Map);
      final rawBadges = data['badges'] is List ? data['badges'] as List : [];
      final badges = <OnChainBadgeItem>[];
      for (final raw in rawBadges) {
        if (raw is! Map) continue;
        badges.add(
          OnChainBadgeItem(
            awardId: '${raw['awardId'] ?? raw['achievementId'] ?? ''}',
            title: '${raw['title'] ?? 'Soulbound Badge'}',
            description: '${raw['description'] ?? ''}',
            state: '${raw['state'] ?? 'queued'}',
            tokenId: raw['tokenId']?.toString(),
            txUrl: raw['txUrl']?.toString(),
            tokenUrl: raw['tokenUrl']?.toString(),
          ),
        );
      }
      // Check again every 20 s while a badge is still being minted. The
      // provider is autoDispose, so this stops when the tab closes.
      if (badges.any((b) => b.state == 'queued' || b.state == 'minting')) {
        final timer = Timer(
          ref.read(onChainBadgesPollIntervalProvider),
          ref.invalidateSelf,
        );
        ref.onDispose(timer.cancel);
      }
      return OnChainBadgesBundle(
        walletAddress: data['walletAddress']?.toString(),
        mintingEnabled: data['mintingEnabled'] == true,
        badges: badges,
      );
    }
  } catch (_) {}
  return OnChainBadgesBundle.empty;
});

final walletAccountMetaProvider =
    FutureProvider.autoDispose<WalletAccountMeta>((ref) async {
  final authState = ref.watch(authProvider);
  if (!authState.isAuthenticated) return WalletAccountMeta.empty;
  final dio = ref.read(apiClientProvider).dio;
  String? authMode;
  bool? eligible;
  String? reason;
  try {
    final cfgRes = await dio.get('/auth/wallet/config');
    if (cfgRes.statusCode == 200 && cfgRes.data is Map) {
      authMode = cfgRes.data['data']?['mode']?.toString();
    }
  } catch (_) {}
  try {
    final eligRes = await dio.get('/auth/email/change/eligibility');
    if (eligRes.statusCode == 200 &&
        eligRes.data is Map &&
        eligRes.data['success'] == true &&
        eligRes.data['data'] is Map) {
      final data = eligRes.data['data'] as Map;
      if (data['eligible'] is bool) eligible = data['eligible'] as bool;
      if (data['reason'] is String) reason = data['reason'] as String;
    }
  } catch (_) {}
  return WalletAccountMeta(
    authMode: authMode,
    emailChangeEligible: eligible,
    emailChangeReason: reason,
  );
});

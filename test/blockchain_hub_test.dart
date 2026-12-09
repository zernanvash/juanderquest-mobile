import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/models/user_model.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/wallet/models/wallet_model.dart';
import 'package:juanderquest_app/features/wallet/providers/chain_info_provider.dart';
import 'package:juanderquest_app/features/wallet/providers/transactions_provider.dart';
import 'package:juanderquest_app/features/wallet/providers/wallet_provider.dart';
import 'package:juanderquest_app/features/wallet/screens/transactions_screen.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier(UserModel? user)
      : super(ApiClient(enableRetries: false), AuthRefreshNotifier()) {
    state = AuthState(
      user: user,
      token: user != null ? 'test-token' : null,
    );
  }
}

class _FakeWalletNotifier extends WalletNotifier {
  _FakeWalletNotifier(super.ref, WalletModel wallet) {
    state = AsyncValue.data(wallet);
  }

  @override
  Future<void> fetchWallet() async {}
}

final _testUser = UserModel(
  id: 'u-1',
  seedId: 'juan',
  displayName: 'Juan Explorer',
  email: 'juan@example.com',
  avatarUrl: '',
  role: 'traveler',
  demoPoints: 900,
  walletAddress: '0x1234567890abcdef1234567890abcdef12345678',
);

final _testWallet = WalletModel(
  settlement: 'off-chain prototype',
  unit: 'mJDQ',
  balanceMjdq: 900000,
  balanceJdq: 900,
  demoPoints: 900,
  governanceBalance: 25,
  scoutReputation: 60,
);

Widget _wrapHub(Widget child) {
  return ProviderScope(
    overrides: [
      authProvider.overrideWith((ref) => _FakeAuthNotifier(_testUser)),
      walletProvider
          .overrideWith((ref) => _FakeWalletNotifier(ref, _testWallet)),
      transactionsProvider.overrideWith((ref) async => const []),
      chainInfoProvider
          .overrideWith((ref) async => ChainInfoModel.amoyFallback),
      onChainBadgesProvider.overrideWith(
        (ref) async => const OnChainBadgesBundle(
          walletAddress: '0x1234567890abcdef1234567890abcdef12345678',
          mintingEnabled: true,
          badges: [
            OnChainBadgeItem(
              awardId: 'aw-1',
              title: 'Bolinao Scout',
              description: 'Completed Bolinao lighthouse quest',
              state: 'on_chain',
              tokenId: '12',
              txUrl: 'https://amoy.polygonscan.com/tx/0xabc',
              tokenUrl: 'https://amoy.polygonscan.com/nft/0xC9b1/12',
            ),
          ],
        ),
      ),
      walletAccountMetaProvider.overrideWith(
        (ref) async => const WalletAccountMeta(
          authMode: 'signature',
          emailChangeEligible: true,
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.pixel,
      home: child,
    ),
  );
}

void main() {
  test('ChainInfoModel parses valid payload and falls back safely', () {
    final parsed = ChainInfoModel.fromJson({
      'chainId': 80002,
      'name': 'Polygon Amoy',
      'currency': 'POL',
      'isTestnet': true,
      'explorer': 'https://amoy.polygonscan.com',
      'confirmations': 64,
      'mintingEnabled': true,
      'contracts': {
        'token': '0x575c4b5b2e046accb003ba852df185126d6197b9',
        'distributor': '0x3542402bcb93e142437779eeea9e16d7163854ce',
        'badge': '0xc9b1cc4f980edf71daca182944ecb67e494b3e9b',
      },
    });
    expect(parsed.chainId, 80002);
    expect(parsed.mintingEnabled, isTrue);
    expect(parsed.addressUrl('0xabc'),
        'https://amoy.polygonscan.com/address/0xabc');

    final fallback = ChainInfoModel.fromJson(const {});
    expect(fallback.chainId, 80002);
    expect(fallback.name, 'Polygon Amoy');
  });

  group('TransactionsScreen 3-tab hub overflow & interaction (Plan 134)', () {
    const viewports = [
      ('320x568 portrait', Size(320, 568)),
      ('568x320 landscape', Size(568, 320)),
    ];

    for (final (label, size) in viewports) {
      testWidgets('Account & Blockchain tabs render with 0 overflow ($label)',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(2.0),
            ),
            child: _wrapHub(const TransactionsScreen(initialTab: 'account')),
          ),
        );
        await tester.pumpAndSettle();

        final accountTabFinder =
            find.byKey(const ValueKey('transactions_account_tab'));
        await tester.scrollUntilVisible(
          accountTabFinder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(accountTabFinder, findsOneWidget);

        final unlinkFinder =
            find.byKey(const ValueKey('account_unlink_wallet'));
        await tester.scrollUntilVisible(
          unlinkFinder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(unlinkFinder, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch to Blockchain tab
        final blockchainTab =
            find.byKey(const ValueKey('tx_hub_tab_blockchain'));
        await tester.scrollUntilVisible(
          blockchainTab,
          -120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(blockchainTab);
        await tester.pumpAndSettle();

        final blockchainContent =
            find.byKey(const ValueKey('transactions_blockchain_tab'));
        await tester.scrollUntilVisible(
          blockchainContent,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(blockchainContent, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('email-change reason codes become plain words', () {
    const cooldown = WalletAccountMeta(
      emailChangeEligible: false,
      emailChangeReason: 'EMAIL_CHANGE_COOLDOWN',
    );
    expect(cooldown.emailChangeBadge, 'PLEASE WAIT');
    expect(cooldown.emailChangeText, contains('Please wait'));
    const noWallet = WalletAccountMeta(
      emailChangeEligible: false,
      emailChangeReason: 'WALLET_REQUIRED_FOR_EMAIL_CHANGE',
    );
    expect(noWallet.emailChangeBadge, 'NEEDS WALLET');
    expect(noWallet.emailChangeText, contains('Link a wallet first'));
    expect(WalletAccountMeta.empty.emailChangeText, isNull);
  });

  test('badge list re-checks while minting and stops once on-chain', () async {
    var calls = 0;
    var state = 'minting';
    final api = ApiClient(enableRetries: false);
    api.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      if (o.path == '/me/chain/badges') calls++;
      h.resolve(Response(requestOptions: o, statusCode: 200, data: {
        'success': true,
        'data': {
          'walletAddress': null,
          'mintingEnabled': true,
          'badges': [
            {'awardId': 'a1', 'title': 'Scout', 'state': state},
          ],
        },
      }));
    }));
    final container = ProviderContainer(overrides: [
      apiClientProvider.overrideWithValue(api),
      authProvider.overrideWith((ref) => _FakeAuthNotifier(_testUser)),
      onChainBadgesPollIntervalProvider
          .overrideWithValue(const Duration(milliseconds: 30)),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(onChainBadgesProvider, (_, __) {});
    addTearDown(sub.close);

    await container.read(onChainBadgesProvider.future);
    expect(calls, 1);
    state = 'on_chain';
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final bundle = await container.read(onChainBadgesProvider.future);
    expect(calls, 2);
    expect(bundle.badges.single.state, 'on_chain');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(calls, 2);
  });
}

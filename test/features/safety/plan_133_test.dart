import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/config/distribution.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_controls.dart';
import 'package:juanderquest_app/core/services/push_routing.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/core/utils/safe_url_launcher.dart';
import 'package:juanderquest_app/features/auth/data/auth_session_store.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/safety/blocked_users_screen.dart';
import 'package:juanderquest_app/features/safety/user_blocks.dart';
import 'package:juanderquest_app/features/settings/widgets/delete_account_dialog.dart';

/// Plan 133: Play Store compliance and security hardening (mobile).
void main() {
  group('safeWebUri', () {
    test('accepts https links with a host', () {
      expect(safeWebUri('https://juanderquest.app/privacy')?.host,
          'juanderquest.app');
      expect(safeWebUri('  https://amoy.polygonscan.com/tx/0x1  '), isNotNull);
    });

    test('refuses other schemes, hostless and empty values', () {
      for (final raw in [
        null,
        '',
        'javascript:alert(1)',
        'intent://scan/#Intent;scheme=zxing;end',
        'file:///data/data/x',
        'content://media/1',
        'market://details?id=x',
        'https:///no-host',
        'mailto:a@b.c',
      ]) {
        expect(safeWebUri(raw), isNull, reason: '$raw');
      }
    });

    test('http only when allowed', () {
      expect(safeWebUri('http://example.com'), isNull);
      expect(safeWebUri('http://example.com', allowHttp: true), isNotNull);
    });
  });

  group('push routing keeps developer pages closed', () {
    test('settings user pages open, developer tools and labs do not', () {
      expect(appRouteForPushHref('/settings'), '/settings');
      expect(appRouteForPushHref('/settings/notifications'),
          '/settings/notifications');
      expect(appRouteForPushHref('/settings/blocked'), '/settings/blocked');
      expect(appRouteForPushHref('/settings/developer'), '/notifications');
      expect(appRouteForPushHref('/settings/pixel-lab'), '/notifications');
    });
  });

  test('tests run the sideload build with developer tools on', () {
    expect(kPlayDistribution, isFalse);
    expect(kDevToolsEnabled, isTrue);
  });

  group('BlockedUser.fromJson', () {
    test('reads flat and nested shapes', () {
      final flat = BlockedUser.fromJson(
          {'blocked_id': 'u1', 'display_name': 'Ana', 'handle': 'ana'});
      expect(flat?.id, 'u1');
      expect(flat?.displayName, 'Ana');
      expect(flat?.handle, 'ana');
      final nested = BlockedUser.fromJson({
        'blocked_id': 'u2',
        'user': {'display_name': 'Ben', 'username': 'ben'},
      });
      expect(nested?.id, 'u2');
      expect(nested?.handle, 'ben');
      expect(BlockedUser.fromJson({'display_name': 'x'}), isNull);
    });
  });

  group('UserBlocksNotifier', () {
    test('loads, blocks and unblocks against the API', () async {
      final calls = <String>[];
      final api = ApiClient();
      api.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        calls.add('${o.method} ${o.path}');
        h.resolve(Response(
          requestOptions: o,
          statusCode: 200,
          data: {
            'success': true,
            'data': o.method == 'GET'
                ? {
                    'items': [
                      {'blocked_id': 'u1', 'display_name': 'Ana'},
                    ],
                  }
                : {},
          },
        ));
      }));
      final n = UserBlocksNotifier(api, signedIn: false);
      await n.load();
      expect(n.state.value?.map((b) => b.id), ['u1']);

      expect(await n.block(const BlockedUser(id: 'u2', displayName: 'Ben')),
          isNull);
      expect(n.state.value?.map((b) => b.id), ['u1', 'u2']);
      expect(await n.unblock('u1'), isTrue);
      expect(n.state.value?.map((b) => b.id), ['u2']);
      expect(calls,
          ['GET /me/blocks', 'POST /users/u2/block', 'DELETE /users/u1/block']);
    });
  });

  group('deleteAccount', () {
    test('sends DELETE /me with the confirmation and signs out', () async {
      final store = _MemoryStore(const StoredAuthSession(token: 'jwt', user: {
        'id': 'traveler-1',
        'display_name': 'Scout',
        'email': 'scout@example.test',
        'role': 'user',
      }));
      final api = ApiClient();
      Object? sentBody;
      String? sentPath;
      api.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        if (o.method == 'DELETE') {
          sentPath = o.path;
          sentBody = o.data;
          h.resolve(Response(requestOptions: o, statusCode: 200, data: {
            'success': true,
            'data': {'deleted': true},
          }));
          return;
        }
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {
          'success': true,
          'data': store.session?.user,
        }));
      }));
      final auth = AuthNotifier(api, AuthRefreshNotifier(), null, store);
      await auth.restoreSession();
      expect(auth.state.isAuthenticated, isTrue);

      expect(await auth.deleteAccount(), isNull);
      expect(sentPath, '/me');
      expect(sentBody, {'confirm': 'DELETE'});
      expect(auth.state.isAuthenticated, isFalse);
      expect(store.session, isNull);
    });
  });

  testWidgets('Delete account stays disabled until DELETE is typed',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: SingleChildScrollView(child: DeleteAccountBody()),
        ),
      ),
    ));
    PixelButton button() => tester.widget<PixelButton>(
        find.byKey(const ValueKey('delete_account_confirm')));
    expect(button().onPressed, isNull);
    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('delete_account_input')),
            matching: find.byType(EditableText)),
        'delete');
    await tester.pump();
    expect(button().onPressed, isNull);
    await tester.enterText(
        find.descendant(
            of: find.byKey(const ValueKey('delete_account_input')),
            matching: find.byType(EditableText)),
        'DELETE');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('Blocked explorers lists blocks and unblocks', (tester) async {
    final api = ApiClient();
    api.dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      h.resolve(Response(
          requestOptions: o, statusCode: 200, data: {'success': true}));
    }));
    final fake = _FakeBlocks(api, const [
      BlockedUser(id: 'u1', displayName: 'Ana Explorer', handle: 'ana'),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [userBlocksProvider.overrideWith((ref) => fake)],
      child: MaterialApp(
          theme: AppTheme.lightTheme, home: const BlockedUsersScreen()),
    ));
    await tester.pump();
    expect(find.text('Ana Explorer'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('unblock_u1')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('blocked_users_empty')), findsOneWidget);
  });
}

class _FakeBlocks extends UserBlocksNotifier {
  _FakeBlocks(super.api, List<BlockedUser> list) : super(signedIn: false) {
    state = AsyncValue.data(list);
  }
}

class _MemoryStore implements AuthSessionStore {
  _MemoryStore([this.session]);
  StoredAuthSession? session;

  @override
  Future<StoredAuthSession?> read() async => session;

  @override
  Future<void> write(StoredAuthSession value) async => session = value;

  @override
  Future<void> clear() async => session = null;
}

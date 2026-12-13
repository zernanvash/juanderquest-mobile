import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/auth/providers/auth_provider.dart';
import 'package:juanderquest_app/features/plaza/plaza_comments_sheet.dart';

/// Beta #38: a private profile's comment used to fail silently (the toast
/// drew behind the sheet). The sheet now says why and offers the fix.
void main() {
  testWidgets('private profile: comment shows the reason and one-tap public',
      (tester) async {
    final calls = <String>[];
    var isPublic = false;
    final client = ApiClient(enableRetries: false);
    client.dio.interceptors.insert(
      0,
      InterceptorsWrapper(onRequest: (options, handler) {
        calls.add('${options.method} ${options.path}');
        if (options.method == 'GET') {
          return handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: {
            'success': true,
            'data': {'items': []}
          }));
        }
        if (options.method == 'PATCH') {
          isPublic = options.data['is_public'] == true;
          return handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: {
            'success': true,
            'data': {'is_public': isPublic}
          }));
        }
        if (!isPublic) {
          return handler.reject(DioException(
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: 403,
              data: {
                'success': false,
                'error': {
                  'code': 'PUBLIC_PROFILE_REQUIRED',
                  'message': 'Make your profile public to comment.'
                }
              },
            ),
          ));
        }
        return handler
            .resolve(Response(requestOptions: options, statusCode: 201, data: {
          'success': true,
          'data': {
            'id': 'cmt-1',
            'body': options.data['body'],
            'author': {'id': 'me', 'display_name': 'Me'},
          }
        }));
      }),
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(client)],
      child: MaterialApp(
        theme: AppTheme.pixel,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPlazaComments(context,
                  activityId: 'act-1', onCountChanged: (_) {}),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey('plaza_comment_input')), 'Nice trip!');
    await tester.tap(find.byKey(const ValueKey('plaza_comment_send')));
    await tester.pumpAndSettle();

    expect(find.text('Make your profile public to comment.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('plaza_comment_make_public')));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c.startsWith('POST')).length, 2);
    expect(calls, contains('PATCH /users/me/profile'));
    expect(find.byKey(const ValueKey('plaza_comment_notice')), findsNothing);
    expect(find.text('Nice trip!'), findsOneWidget);
  });
}

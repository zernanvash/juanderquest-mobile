import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/pixel_box.dart';
import 'package:juanderquest_app/core/pixel/pixel_feedback.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';

Future<void> _pumpHost(
  WidgetTester tester,
  Size size,
  void Function(BuildContext) open, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('dialog is at least 320 dp wide on a 360 dp phone',
      (tester) async {
    await _pumpHost(tester, const Size(360, 800), (context) {
      showPixelDialog<void>(
        context: context,
        title: 'Wide dialog',
        message: 'Body',
      );
    });
    final panel = find.ancestor(
      of: find.text('Wide dialog'),
      matching: find.byType(PixelPanel),
    );
    expect(tester.getSize(panel.first).width, greaterThanOrEqualTo(320));
    expect(find.text('OK'), findsOneWidget);
  });

  testWidgets('dialog with empty actions has no footer OK', (tester) async {
    await _pumpHost(tester, const Size(360, 800), (context) {
      showPixelDialog<void>(
        context: context,
        title: 'No buttons',
        content: const Text('content'),
        actions: const [],
      );
    });
    expect(find.text('content'), findsOneWidget);
    expect(find.text('OK'), findsNothing);
  });

  testWidgets('dialog stays above the keyboard', (tester) async {
    await _pumpHost(tester, const Size(360, 800), (context) {
      showPixelDialog<void>(
        context: context,
        title: 'Typing',
        content: const SizedBox(height: 900, child: Text('tall')),
      );
    });
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final panel = find.ancestor(
      of: find.text('Typing'),
      matching: find.byType(PixelPanel),
    );
    expect(tester.getRect(panel.first).bottom, lessThanOrEqualTo(800 - 300));
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets('sheet has no overflow at ${size.width}x${size.height} @2x text',
        (tester) async {
      await _pumpHost(
        tester,
        size,
        (context) {
          showPixelSheet<void>(
            context: context,
            title: 'A long sheet title that needs to wrap on tiny phones',
            subtitle: 'Subtitle line',
            size: PixelSheetSize.tall,
            footer: const Text('footer'),
            builder: (_) => Column(
              children: [
                for (var i = 0; i < 30; i++) Text('Row $i'),
              ],
            ),
          );
        },
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('footer'), findsOneWidget);
      expect(find.bySemanticsLabel('Close'), findsWidgets);
    });
  }

  testWidgets('sheet close button pops the sheet', (tester) async {
    await _pumpHost(tester, const Size(360, 800), (context) {
      showPixelSheet<void>(
        context: context,
        title: 'Closable',
        builder: (_) => const Text('body'),
      );
    });
    expect(find.text('body'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Close').last);
    await tester.pumpAndSettle();
    expect(find.text('body'), findsNothing);
  });
}

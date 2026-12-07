import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/network/api_client.dart';
import 'package:juanderquest_app/core/pixel/pixel_art.dart';
import 'package:juanderquest_app/core/pixel/pixel_text_3d.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';
import 'package:juanderquest_app/core/theme/app_theme.dart';
import 'package:juanderquest_app/features/cultural_quizzes/models/cultural_quiz_model.dart';
import 'package:juanderquest_app/features/cultural_quizzes/providers/cultural_quiz_provider.dart';
import 'package:juanderquest_app/features/cultural_quizzes/screens/cultural_quiz_play_screen.dart';

class _FakeQuizController extends CulturalQuizController {
  _FakeQuizController(this._answers) : super(ApiClient());

  final Map<
          String,
          ({
            bool correct,
            String correctOptionId,
            String? explanation,
          })>
      _answers;

  @override
  Future<({
    bool correct,
    String? correctOptionId,
    List<String>? correctOptionIds,
    String? explanation,
  })> recordQuestionAnswer({
    required String attemptId,
    required String questionId,
    String? selectedOptionId,
    List<String>? orderedOptionIds,
    bool? skipped,
  }) async {
    final stub = _answers[questionId]!;
    return (
      correct: stub.correct,
      correctOptionId: stub.correctOptionId,
      correctOptionIds: null,
      explanation: stub.explanation,
    );
  }
}

void main() {
  testWidgets('Quiz reveals right/wrong with icons and shows streak counter',
      (tester) async {
    final now = DateTime.now();
    final attempt = CulturalQuizAttemptModel(
      id: 'att-1',
      quizId: 'quiz-1',
      versionId: 'ver-1',
      userId: 'user-1',
      rewardScopeId: 'scope-1',
      status: 'in_progress',
      totalQuestions: 2,
      xpAwarded: 0,
      startedAt: now,
      expiresAt: now.add(const Duration(minutes: 10)),
    );
    const questions = [
      CulturalQuizQuestionModel(
        id: 'q1',
        versionId: 'ver-1',
        ordinal: 1,
        questionText: 'Where is Hundred Islands?',
        explanation: 'Alaminos City hosts Hundred Islands.',
        options: [
          CulturalQuizOptionModel(
              id: 'q1-a', questionId: 'q1', ordinal: 1, optionText: 'Alaminos'),
          CulturalQuizOptionModel(
              id: 'q1-b', questionId: 'q1', ordinal: 2, optionText: 'Baguio'),
        ],
      ),
      CulturalQuizQuestionModel(
        id: 'q2',
        versionId: 'ver-1',
        ordinal: 2,
        questionText: 'Capital of Pangasinan?',
        explanation: 'Lingayen is the provincial capital.',
        options: [
          CulturalQuizOptionModel(
              id: 'q2-a', questionId: 'q2', ordinal: 1, optionText: 'Lingayen'),
          CulturalQuizOptionModel(
              id: 'q2-b', questionId: 'q2', ordinal: 2, optionText: 'Dagupan'),
        ],
      ),
    ];

    final controller = _FakeQuizController({
      'q1': (
        correct: true,
        correctOptionId: 'q1-a',
        explanation: 'Alaminos City hosts Hundred Islands.',
      ),
      'q2': (
        correct: false,
        correctOptionId: 'q2-a',
        explanation: 'Lingayen is the provincial capital.',
      ),
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          culturalQuizControllerProvider.overrideWith((_) => controller),
        ],
        child: MaterialApp(
          theme: AppTheme.pixel,
          home: PixelScope(
            settings: const PixelSettings(),
            child: CulturalQuizPlayScreen(
              quizId: 'quiz-1',
              session: (attempt: attempt, questions: questions),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('quiz_option_q1-a')));
    await tester.pump();

    expect(_mark(QuizMarkArt.check, QuizMarkArt.checkLight), findsWidgets);
    expect(find.text('1 in a row'), findsOneWidget);
    expect(find.text('Alaminos City hosts Hundred Islands.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('quiz_next')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('quiz_option_q2-b')));
    await tester.pump();

    expect(_mark(QuizMarkArt.cross, QuizMarkArt.crossLight), findsWidgets);
    expect(_mark(QuizMarkArt.check, QuizMarkArt.checkLight), findsWidgets);
    // Plan 131 D.3: pixel marks only, no Material check/cancel icons.
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.byIcon(Icons.cancel), findsNothing);
    expect(find.byKey(const ValueKey('quiz_streak_chip')), findsNothing);
    expect(find.text('Lingayen is the provincial capital.'), findsOneWidget);
  });
}

Finder _mark(PixelArt a, PixelArt b) => find.byWidgetPredicate(
    (w) => w is PixelIconFit && (identical(w.art, a) || identical(w.art, b)));

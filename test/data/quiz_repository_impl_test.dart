import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hontudy/data/repositoriesImpl/quiz_repository_impl.dart';
import 'package:hontudy/domain/exceptions.dart';
import 'package:hontudy/domain/models/quiz.dart';
import 'package:hontudy/domain/models/quiz_feedback.dart';
import 'package:hontudy/domain/repositories/quiz_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:result_dart/result_dart.dart';

import '../fixtures/diagnosis_fixtures.dart';
import '../fixtures/quiz_fixtures.dart';
import '../mock/mock_ai_functions_service.dart';

void main() {
  late MockAiFunctionsService aiService;
  late QuizRepository quizRepository;

  const imageUrl = 'https://example.com/quiz.png';

  setUp(() {
    aiService = MockAiFunctionsService();
    quizRepository = QuizRepositoryImpl(ai: aiService);
  });

  void stubPrompt(Map<String, dynamic> json) {
    when(
      () => aiService.sendPrompt(messages: any(named: 'messages')),
    ).thenAnswer((_) async => json);
  }

  void stubImage({Object? error}) {
    final stub = when(
      () => aiService.generateImage(prompt: any(named: 'prompt')),
    );
    if (error == null) {
      stub.thenAnswer((_) async => imageUrl);
    } else {
      stub.thenThrow(error);
    }
  }

  AsyncResult<Quiz> requestQuiz() {
    return quizRepository.requestQuiz(
      profile: testProfile(),
      excludeKeywords: const [],
      format: QuizFormat.shortAnswer,
      targetMain: '네트워크',
    );
  }

  AsyncResult<QuizFeedback> submitAnswer() {
    return quizRepository.submitAnswer(
      quiz: testQuiz(),
      userAnswer: 'SYN, SYN-ACK, ACK',
    );
  }

  Future<Quiz> requestQuizWith(Map<String, dynamic> json) async {
    stubPrompt(json);
    return (await requestQuiz()).getOrThrow();
  }

  Future<Exception?> requestQuizErrorWith(Map<String, dynamic> json) async {
    stubPrompt(json);
    return (await requestQuiz()).exceptionOrNull();
  }

  group('requestQuiz', () {
    group('정상 응답', () {
      test('주관식 응답이면 Quiz를 반환한다', () async {
        final quiz = await requestQuizWith(quizJson());

        expect(quiz.questionText, 'TCP 연결을 맺을 때 주고받는 패킷 순서를 설명해 주세요.');
        expect(
          quiz.category,
          const Category(
            main: '네트워크',
            topic: 'TCP',
            subTopic: '3-way handshake',
          ),
        );
        expect(quiz.difficulty, '중');
        expect(quiz.referenceAnswer, 'SYN, SYN-ACK, ACK 순서로 주고받아요.');
        expect(quiz.quizContent, const QuizContent.shortAnswer());
        expect(quiz.imageUrl, isNull);
        expect(quiz.codeSnippet, isNull);
      });

      test('문제 텍스트의 마크다운 기호를 걷어낸다', () async {
        final quiz = await requestQuizWith(
          quizJson(questionText: '**TCP** 연결에서 `SYN` 다음은?'),
        );

        expect(quiz.questionText, 'TCP 연결에서 SYN 다음은?');
      });

      test('매 호출마다 다른 qid를 만든다', () async {
        final first = await requestQuizWith(quizJson());
        final second = await requestQuizWith(quizJson());

        expect(first.qid, isNotEmpty);
        expect(first.qid, isNot(second.qid));
      });
    });

    group('is_exhausted', () {
      test('true면 QuizDomainExhaustedException을 반환한다', () async {
        final error = await requestQuizErrorWith(
          quizJson(isExhausted: true, widgetType: null),
        );

        expect(error, isA<QuizDomainExhaustedException>());
      });

      test('false면 문제를 만든다', () async {
        final quiz = await requestQuizWith(quizJson(isExhausted: false));

        expect(quiz.questionText, isNotEmpty);
      });
    });

    group('widget_type', () {
      for (final widgetType in [
        'short_answer_input',
        'code_block',
        'math_formula',
      ]) {
        test('$widgetType은 주관식이다', () async {
          final quiz = await requestQuizWith(quizJson(widgetType: widgetType));

          expect(quiz.quizContent, const QuizContent.shortAnswer());
        });
      }

      test('single_choice_question은 객관식이다', () async {
        final quiz = await requestQuizWith(singleChoiceJson());

        expect(quiz.quizContent, isA<SingleChoiceContent>());
      });

      test('알 수 없는 값이면 실패한다', () async {
        final error = await requestQuizErrorWith(
          quizJson(widgetType: 'drag_and_drop'),
        );

        expect(error, isA<AiResponseFormatException>());
      });

      test('값이 없으면 실패한다', () async {
        final error = await requestQuizErrorWith(quizJson(widgetType: null));

        expect(error, isA<AiResponseFormatException>());
      });

      test('주관식에 reference_answer가 없으면 빈 문자열이다', () async {
        final quiz = await requestQuizWith(quizJson(referenceAnswer: null));

        expect(quiz.referenceAnswer, '');
      });
    });

    group('객관식', () {
      test('보기와 정답 번호를 그대로 담는다', () async {
        final quiz = await requestQuizWith(singleChoiceJson());

        expect(
          quiz.quizContent,
          const QuizContent.singleChoice(options: testChoices, correctIndex: 1),
        );
      });

      test('참고 답안은 정답 보기 문자열이다', () async {
        final quiz = await requestQuizWith(singleChoiceJson(correctIndex: 2));

        expect(quiz.referenceAnswer, testChoices[2]);
      });

      test('choices가 없으면 widget_content의 options를 읽는다', () async {
        final quiz = await requestQuizWith(
          singleChoiceJson(
            choices: null,
            correctIndex: null,
            widgetContent: {'options': testChoices, 'correctIndex': 3},
          ),
        );

        expect(
          quiz.quizContent,
          const QuizContent.singleChoice(options: testChoices, correctIndex: 3),
        );
      });

      test('정답 번호가 2.0이면 2로 읽는다', () async {
        final quiz = await requestQuizWith(singleChoiceJson(correctIndex: 2.0));

        expect((quiz.quizContent as SingleChoiceContent).correctIndex, 2);
      });

      for (final (label, choices) in [
        ('1개', ['하나']),
        ('6개', ['1', '2', '3', '4', '5', '6']),
      ]) {
        test('보기가 $label면 실패한다', () async {
          final error = await requestQuizErrorWith(
            singleChoiceJson(choices: choices, correctIndex: 0),
          );

          expect(error, isA<AiResponseFormatException>());
        });
      }

      for (final correctIndex in [-1, testChoices.length, null]) {
        test('정답 번호가 $correctIndex면 실패한다', () async {
          final error = await requestQuizErrorWith(
            singleChoiceJson(correctIndex: correctIndex),
          );

          expect(error, isA<AiResponseFormatException>());
        });
      }
    });

    group('카테고리', () {
      for (final (raw, expected) in [
        ('네트워크', '네트워크'),
        ('컴퓨터네트워크', '네트워크'),
        ('컴퓨터구조', '컴퓨터 구조'),
        ('DB', '데이터베이스'),
      ]) {
        test('"$raw"는 "$expected"로 읽는다', () async {
          final quiz = await requestQuizWith(quizJson(main: raw));

          expect(quiz.category.main, expected);
        });
      }

      test('목록 밖 주제면 실패한다', () async {
        final error = await requestQuizErrorWith(quizJson(main: '요리'));

        expect(error, isA<AiResponseFormatException>());
      });
    });

    group('코드 블록', () {
      const snippet = {'language': 'dart', 'code': 'void main() {}'};
      const widgetSnippet = {'language': 'python', 'code': 'print(1)'};

      test('code_snippet을 읽는다', () async {
        final quiz = await requestQuizWith(quizJson(codeSnippet: snippet));

        expect(
          quiz.codeSnippet,
          CodeSnippet(language: 'dart', code: 'void main() {}'),
        );
      });

      test('code_snippet이 없고 code_block이면 widget_content에서 읽는다', () async {
        final quiz = await requestQuizWith(
          quizJson(widgetType: 'code_block', widgetContent: widgetSnippet),
        );

        expect(
          quiz.codeSnippet,
          CodeSnippet(language: 'python', code: 'print(1)'),
        );
      });

      test('둘 다 있으면 code_snippet을 우선한다', () async {
        final quiz = await requestQuizWith(
          quizJson(
            widgetType: 'code_block',
            codeSnippet: snippet,
            widgetContent: widgetSnippet,
          ),
        );

        expect(quiz.codeSnippet?.language, 'dart');
      });

      test('code가 비어 있으면 null이다', () async {
        final quiz = await requestQuizWith(
          quizJson(codeSnippet: {'language': 'dart', 'code': '  '}),
        );

        expect(quiz.codeSnippet, isNull);
      });

      test('language가 없으면 text다', () async {
        final quiz = await requestQuizWith(
          quizJson(codeSnippet: {'code': 'SELECT 1;'}),
        );

        expect(quiz.codeSnippet?.language, 'text');
      });
    });

    group('이미지 문제', () {
      Map<String, dynamic> imageQuizJson({Object? imagePrompt = 'TCP 흐름도'}) {
        return quizJson(
          widgetType: 'image_diagram',
          widgetContent: {'image_prompt': imagePrompt},
        );
      }

      test('생성한 URL을 imageUrl에 담는다', () async {
        stubImage();

        final quiz = await requestQuizWith(imageQuizJson());

        expect(quiz.imageUrl, imageUrl);
        expect(quiz.quizContent, const QuizContent.shortAnswer());
      });

      for (final imagePrompt in [null, '   ']) {
        test(
          'image_prompt가 "$imagePrompt"면 QuizImageUnavailableException',
          () async {
            final error = await requestQuizErrorWith(
              imageQuizJson(imagePrompt: imagePrompt),
            );

            expect(error, isA<QuizImageUnavailableException>());
            verifyNever(
              () => aiService.generateImage(prompt: any(named: 'prompt')),
            );
          },
        );
      }

      test('이미지 생성이 실패하면 QuizImageUnavailableException', () async {
        stubImage(error: Exception('생성 실패'));

        final error = await requestQuizErrorWith(imageQuizJson());

        expect(error, isA<QuizImageUnavailableException>());
      });

      test('이미지 생성 중 다른 서버 오류도 QuizImageUnavailableException', () async {
        stubImage(
          error: FirebaseException(plugin: 'cloud_functions', code: 'internal'),
        );

        final error = await requestQuizErrorWith(imageQuizJson());

        expect(error, isA<QuizImageUnavailableException>());
      });

      test('하루 한도를 넘으면 AiUsageLimitExceededException', () async {
        stubImage(
          error: FirebaseException(
            plugin: 'cloud_functions',
            code: 'resource-exhausted',
          ),
        );

        final error = await requestQuizErrorWith(imageQuizJson());

        expect(error, isA<AiUsageLimitExceededException>());
      });

      test('이미지 문제가 아니면 이미지를 만들지 않는다', () async {
        await requestQuizWith(quizJson());

        verifyNever(
          () => aiService.generateImage(prompt: any(named: 'prompt')),
        );
      });
    });
  });

  group('submitAnswer', () {
    Future<QuizFeedback> submitAnswerWith(Map<String, dynamic> json) async {
      stubPrompt(json);
      return (await submitAnswer()).getOrThrow();
    }

    group('정상 응답', () {
      test('정답이면 isCorrect가 true다', () async {
        final feedback = await submitAnswerWith(feedbackJson());

        expect(feedback.isCorrect, isTrue);
        expect(feedback.isOffTopic, isFalse);
        expect(feedback.feedbackText, '맞아요. 세 번 주고받으며 양쪽의 시퀀스 번호를 확인해요.');
        expect(feedback.keyPoint, 'SYN → SYN-ACK → ACK');
      });

      test('오답이면 isCorrect가 false다', () async {
        final feedback = await submitAnswerWith(feedbackJson(isCorrect: false));

        expect(feedback.isCorrect, isFalse);
      });

      test('key_point가 없으면 null이다', () async {
        final feedback = await submitAnswerWith(feedbackJson(keyPoint: null));

        expect(feedback.keyPoint, isNull);
      });

      test('code_block이 있으면 codeSnippet으로 읽는다', () async {
        final feedback = await submitAnswerWith(
          feedbackJson(codeBlock: {'language': 'sql', 'code': 'SELECT 1;'}),
        );

        expect(
          feedback.codeSnippet,
          CodeSnippet(language: 'sql', code: 'SELECT 1;'),
        );
      });
    });

    group('is_off_topic', () {
      test('true면 is_correct가 true여도 isCorrect는 false다', () async {
        final feedback = await submitAnswerWith(
          feedbackJson(isCorrect: true, isOffTopic: true),
        );

        expect(feedback.isCorrect, isFalse);
        expect(feedback.isOffTopic, isTrue);
      });

      test('false면 is_correct를 그대로 쓴다', () async {
        final feedback = await submitAnswerWith(
          feedbackJson(isOffTopic: false),
        );

        expect(feedback.isCorrect, isTrue);
        expect(feedback.isOffTopic, isFalse);
      });
    });

    group('해설 이미지', () {
      test('image_prompt가 있으면 생성한 URL을 담는다', () async {
        stubImage();

        final feedback = await submitAnswerWith(
          feedbackJson(imagePrompt: '3-way handshake 흐름'),
        );

        expect(feedback.imageUrl, imageUrl);
      });

      test('이미지 생성이 실패해도 해설은 반환하고 imageUrl만 null이다', () async {
        stubImage(error: Exception('생성 실패'));

        final feedback = await submitAnswerWith(
          feedbackJson(imagePrompt: '3-way handshake 흐름'),
        );

        expect(feedback.imageUrl, isNull);
        expect(feedback.feedbackText, isNotEmpty);
      });

      test('image_prompt가 없으면 이미지를 만들지 않는다', () async {
        final feedback = await submitAnswerWith(feedbackJson());

        expect(feedback.imageUrl, isNull);
        verifyNever(
          () => aiService.generateImage(prompt: any(named: 'prompt')),
        );
      });
    });
  });

  group('서비스 실패', () {
    for (final (code, matcher) in [
      ('unavailable', isA<NetworkException>()),
      ('resource-exhausted', isA<AiUsageLimitExceededException>()),
    ]) {
      test('sendPrompt가 $code를 던지면 해당 예외로 분류한다', () async {
        when(
          () => aiService.sendPrompt(messages: any(named: 'messages')),
        ).thenThrow(FirebaseException(plugin: 'cloud_functions', code: code));

        expect((await requestQuiz()).exceptionOrNull(), matcher);
        expect((await submitAnswer()).exceptionOrNull(), matcher);
      });
    }
  });
}

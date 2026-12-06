import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hontudy/domain/exceptions.dart';
import 'package:hontudy/domain/models/category_scheme.dart';
import 'package:hontudy/domain/models/diagnosis_profile.dart';
import 'package:hontudy/domain/models/quiz.dart';
import 'package:hontudy/domain/models/quiz_feedback.dart';
import 'package:hontudy/domain/models/solved_record.dart';
import 'package:hontudy/domain/use_cases/request_quiz_use_case.dart';
import 'package:mocktail/mocktail.dart';
import 'package:result_dart/result_dart.dart';

import '../../fixtures/diagnosis_fixtures.dart';
import '../../fixtures/quiz_fixtures.dart';
import '../../mock/mock_diagnosis_repository.dart';
import '../../mock/mock_note_repository.dart';
import '../../mock/mock_quiz_repository.dart';

class FakeRandom implements Random {
  final List<double> _doubles;
  final int _intValue;

  FakeRandom({List<double> doubles = const [0.9, 0.9], this._intValue = 0})
    : _doubles = List.of(doubles);

  @override
  double nextDouble() => _doubles.removeAt(0);

  @override
  int nextInt(int max) => _intValue % max;

  @override
  bool nextBool() => false;
}

class QuizRequest {
  final List<String> excludeKeywords;
  final QuizFormat format;
  final String targetMain;

  QuizRequest(this.excludeKeywords, this.format, this.targetMain);
}

SolvedRecord solvedRecord(String subTopic) {
  final quiz = testQuiz();
  return SolvedRecord(
    quiz: quiz.copyWith(category: quiz.category.copyWith(subTopic: subTopic)),
    userAnswer: '답',
    quizFeedback: const QuizFeedback(isCorrect: true, feedbackText: '맞아요'),
    timestamp: testDateTime,
  );
}

void main() {
  late MockQuizRepository quizRepository;
  late MockNoteRepository noteRepository;
  late MockDiagnosisRepository diagnosisRepository;
  late List<QuizRequest> requests;

  setUpAll(() {
    registerFallbackValue(testProfile());
    registerFallbackValue(QuizFormat.shortAnswer);
  });

  setUp(() {
    quizRepository = MockQuizRepository();
    noteRepository = MockNoteRepository();
    diagnosisRepository = MockDiagnosisRepository();
    requests = [];
  });

  RequestQuizUseCase useCase([FakeRandom? random]) {
    return RequestQuizUseCase(
      quizRepository: quizRepository,
      noteRepository: noteRepository,
      diagnosisRepository: diagnosisRepository,
      random: random ?? FakeRandom(),
    );
  }

  void stubRecentSubTopics(List<String> subTopics) {
    when(() => noteRepository.fetchRecentSolvedRecords(7)).thenAnswer(
      (_) async => Success(subTopics.map(solvedRecord).toList()),
    );
  }

  void stubQuizResponses(List<ResultDart<Quiz, Exception>> responses) {
    final queue = List.of(responses);
    when(
      () => quizRepository.requestQuiz(
        profile: any(named: 'profile'),
        excludeKeywords: any(named: 'excludeKeywords'),
        format: any(named: 'format'),
        targetMain: any(named: 'targetMain'),
      ),
    ).thenAnswer((invocation) async {
      final args = invocation.namedArguments;
      requests.add(
        QuizRequest(
          List.of(args[#excludeKeywords] as List<String>),
          args[#format] as QuizFormat,
          args[#targetMain] as String,
        ),
      );
      return queue.removeAt(0);
    });
  }

  Future<RequestQuizResult> request({
    FakeRandom? random,
    DiagnosisProfile? profile,
  }) {
    return useCase(random).call(diagnosisProfile: profile ?? testProfile());
  }

  group('정상 출제', () {
    test('문제를 받으면 QuizReady로 돌려준다', () async {
      final quiz = testQuiz();
      stubRecentSubTopics([]);
      stubQuizResponses([Success(quiz)]);

      final result = await request();

      expect(result, isA<QuizReady>());
      expect((result as QuizReady).quiz, quiz);
      expect(requests, hasLength(1));
    });

    test('최근 서브주제를 중복 없이 최대 10개 제외 키워드로 보낸다', () async {
      stubRecentSubTopics([
        'TCP',
        'TCP',
        for (var i = 1; i <= 12; i++) '주제$i',
      ]);
      stubQuizResponses([Success(testQuiz())]);

      await request();

      expect(requests.single.excludeKeywords, [
        'TCP',
        for (var i = 1; i <= 9; i++) '주제$i',
      ]);
    });

    test('프로필을 넘기지 않으면 저장된 프로필로 출제한다', () async {
      stubRecentSubTopics([]);
      when(
        () => diagnosisRepository.fetchDiagnosisProfile(),
      ).thenAnswer((_) async => Success((testProfile(),)));
      stubQuizResponses([Success(testQuiz())]);

      final result = await useCase().call();

      expect(result, isA<QuizReady>());
      verify(() => diagnosisRepository.fetchDiagnosisProfile()).called(1);
    });

    test('저장된 프로필이 없으면 DiagnosisProfileEmptyException', () async {
      stubRecentSubTopics([]);
      when(
        () => diagnosisRepository.fetchDiagnosisProfile(),
      ).thenAnswer((_) async => const Success((null,)));

      await expectLater(
        useCase().call(),
        throwsA(isA<DiagnosisProfileEmptyException>()),
      );
      verifyNever(
        () => quizRepository.requestQuiz(
          profile: any(named: 'profile'),
          excludeKeywords: any(named: 'excludeKeywords'),
          format: any(named: 'format'),
          targetMain: any(named: 'targetMain'),
        ),
      );
    });

    test('풀이 기록 조회가 실패하면 그 예외를 던진다', () async {
      final error = NetworkException('오프라인');
      when(
        () => noteRepository.fetchRecentSolvedRecords(7),
      ).thenAnswer((_) async => Failure(error));

      await expectLater(request(), throwsA(same(error)));
    });

    test('출제 요청이 실패하면 재시도 없이 그 예외를 던진다', () async {
      final error = AiUsageLimitExceededException();
      stubRecentSubTopics([]);
      stubQuizResponses([Failure(error)]);

      await expectLater(request(), throwsA(same(error)));
      expect(requests, hasLength(1));
    });
  });

  group('is_exhausted 재시도', () {
    test('출제할 개념이 없으면 제외 키워드를 하나씩 줄여 다시 요청한다', () async {
      stubRecentSubTopics(['A', 'B', 'C']);
      stubQuizResponses([
        Failure(QuizDomainExhaustedException()),
        Failure(QuizDomainExhaustedException()),
        Success(testQuiz()),
      ]);

      final result = await request();

      expect(result, isA<QuizReady>());
      expect(requests.map((r) => r.excludeKeywords), [
        ['A', 'B', 'C'],
        ['A', 'B'],
        ['A'],
      ]);
    });

    test('재시도해도 같은 형식과 주제로 요청한다', () async {
      stubRecentSubTopics(['A']);
      stubQuizResponses([
        Failure(QuizDomainExhaustedException()),
        Success(testQuiz()),
      ]);

      await request();

      expect(requests.map((r) => r.format).toSet(), hasLength(1));
      expect(requests.map((r) => r.targetMain).toSet(), hasLength(1));
    });
  });

  group('이미지 실패', () {
    test('한 번 실패하면 다시 요청해 문제를 받는다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([
        Failure(QuizImageUnavailableException()),
        Success(testQuiz()),
      ]);

      final result = await request();

      expect(result, isA<QuizReady>());
      expect(requests, hasLength(2));
    });

    test('두 번 실패하면 QuizImageUnavailableException을 던진다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([
        Failure(QuizImageUnavailableException()),
        Failure(QuizImageUnavailableException()),
      ]);

      await expectLater(
        request(),
        throwsA(isA<QuizImageUnavailableException>()),
      );
      expect(requests, hasLength(2));
    });
  });

  group('복습 모드 폴백', () {
    test('제외 키워드가 없는데도 고갈이면 바로 복습 모드로 간다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([Failure(QuizDomainExhaustedException())]);

      final result = await request();

      expect(result, isA<ReviewModeRequired>());
      expect(requests, hasLength(1));
    });

    test('제외 키워드를 다 지워도 고갈이면 복습 모드로 간다', () async {
      stubRecentSubTopics(['A', 'B']);
      stubQuizResponses([
        for (var i = 0; i < 3; i++) Failure(QuizDomainExhaustedException()),
      ]);

      final result = await request();

      expect(result, isA<ReviewModeRequired>());
      expect(requests.last.excludeKeywords, isEmpty);
    });

    test('최대 5번까지만 요청하고 복습 모드로 간다', () async {
      stubRecentSubTopics([for (var i = 0; i < 10; i++) '주제$i']);
      stubQuizResponses([
        for (var i = 0; i < 5; i++) Failure(QuizDomainExhaustedException()),
      ]);

      final result = await request();

      expect(result, isA<ReviewModeRequired>());
      expect(requests, hasLength(5));
    });
  });

  group('출제 형식과 주제', () {
    final allMains = CategoryScheme.mainCategories.map((c) => c.name).toList();

    for (final (roll, expected) in [
      (0.59, QuizFormat.singleChoice),
      (0.6, QuizFormat.shortAnswer),
    ]) {
      test('형식 난수가 $roll이면 $expected', () async {
        stubRecentSubTopics([]);
        stubQuizResponses([Success(testQuiz())]);

        await request(random: FakeRandom(doubles: [roll, 0.9]));

        expect(requests.single.format, expected);
      });
    }

    test('약한 영역 난수가 0.7 미만이면 약한 영역에서 고른다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([Success(testQuiz())]);

      await request(
        random: FakeRandom(doubles: [0.9, 0.69], intValue: 1),
        profile: testProfile(weakAreas: ['네트워크', '데이터베이스']),
      );

      expect(requests.single.targetMain, '데이터베이스');
    });

    test('약한 영역 난수가 0.7 이상이면 전체 주제에서 고른다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([Success(testQuiz())]);

      await request(
        random: FakeRandom(doubles: [0.9, 0.7], intValue: 0),
        profile: testProfile(weakAreas: ['네트워크']),
      );

      expect(requests.single.targetMain, allMains.first);
    });

    test('약한 영역이 없으면 난수를 더 쓰지 않고 전체 주제에서 고른다', () async {
      stubRecentSubTopics([]);
      stubQuizResponses([Success(testQuiz())]);

      await request(
        random: FakeRandom(doubles: [0.9], intValue: 2),
        profile: testProfile(weakAreas: []),
      );

      expect(requests.single.targetMain, allMains[2]);
    });
  });
}

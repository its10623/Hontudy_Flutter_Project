import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hontudy/di/repository_providers.dart';
import 'package:hontudy/domain/exceptions.dart';
import 'package:hontudy/domain/models/diagnosis_profile.dart';
import 'package:hontudy/domain/models/diagnosis_turn.dart';
import 'package:hontudy/presentation/state/diagnosis_state.dart';
import 'package:hontudy/presentation/viewmodels/diagnosis_viewmodel.dart';
import 'package:mocktail/mocktail.dart';
import 'package:result_dart/result_dart.dart';

import '../fixtures/diagnosis_fixtures.dart';
import '../mock/mock_diagnosis_repository.dart';

DiagnosisTurn turnOf(DiagnosisNextAction nextAction) {
  return DiagnosisTurn(
    nextAction: nextAction,
    questionText: '다음 질문',
    diagnosisContent: const DiagnosisContent.freeTextInput(),
  );
}

final testResult = DiagnosisResult(
  profile: testProfile(),
  reasoning: '네트워크 기초가 부족해 보여요.',
);

void main() {
  late MockDiagnosisRepository repository;
  late ProviderContainer container;
  late List<int> turnHistoryLengths;
  late List<int> classifyHistoryLengths;

  setUpAll(() {
    registerFallbackValue(<DiagnosisAnswer>[]);
    registerFallbackValue(testProfile());
  });

  setUp(() {
    repository = MockDiagnosisRepository();
    turnHistoryLengths = [];
    classifyHistoryLengths = [];
    container = ProviderContainer.test(
      overrides: [diagnosisRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(diagnosisViewModelProvider, (_, _) {});
  });

  DiagnosisViewModel viewModel() =>
      container.read(diagnosisViewModelProvider.notifier);

  DiagnosisState state() => container.read(diagnosisViewModelProvider);

  void stubTurns(List<ResultDart<DiagnosisTurn, Exception>> responses) {
    final queue = List.of(responses);
    when(() => repository.requestDiagnosisTurn(any())).thenAnswer((
      invocation,
    ) async {
      final history = invocation.positionalArguments.first as List;
      turnHistoryLengths.add(history.length);
      return queue.length > 1 ? queue.removeAt(0) : queue.first;
    });
  }

  void stubClassification(
    List<ResultDart<DiagnosisResult, Exception>> responses,
  ) {
    final queue = List.of(responses);
    when(() => repository.requestDiagnosisClassification(any())).thenAnswer((
      invocation,
    ) async {
      final history = invocation.positionalArguments.first as List;
      classifyHistoryLengths.add(history.length);
      return queue.length > 1 ? queue.removeAt(0) : queue.first;
    });
  }

  Future<void> reachConfirming() async {
    stubTurns([Success(turnOf(DiagnosisNextAction.readyToClassify))]);
    stubClassification([Success(testResult)]);
    await viewModel().submitAnswer('취업 준비');
    expect(state().phase, isA<Confirming>());
  }

  group('8턴 강제 분류', () {
    test('7턴까지는 다음 질문을 요청한다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.continueDiagnosis))]);

      for (var i = 1; i <= 7; i++) {
        await viewModel().submitAnswer('답변 $i');
      }

      expect(turnHistoryLengths, [1, 2, 3, 4, 5, 6, 7]);
      expect(state().phase, isA<WaitingAnswer>());
      verifyNever(() => repository.requestDiagnosisClassification(any()));
    });

    test('8번째 답변이면 다음 질문 없이 바로 분류한다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.continueDiagnosis))]);
      stubClassification([Success(testResult)]);

      for (var i = 1; i <= DiagnosisViewModel.maxTurns; i++) {
        await viewModel().submitAnswer('답변 $i');
      }

      expect(turnHistoryLengths, hasLength(7));
      expect(classifyHistoryLengths, [8]);
      expect(state().phase, isA<Confirming>());
      expect(state().summaryResult, testResult);
    });

    for (final action in [
      DiagnosisNextAction.readyToClassify,
      DiagnosisNextAction.userRequestedProblem,
    ]) {
      test('$action이면 8턴 전이라도 분류한다', () async {
        stubTurns([Success(turnOf(action))]);
        stubClassification([Success(testResult)]);

        await viewModel().submitAnswer('답변');

        expect(classifyHistoryLengths, [1]);
        expect(state().phase, isA<Confirming>());
      });
    }
  });

  group('off_topic', () {
    test('범위 밖 답변은 턴으로 세지 않고 안내 후 다시 기다린다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.offTopic))]);

      await viewModel().submitAnswer('오늘 점심 뭐 먹지');

      final messages = state().messages;
      expect(messages.last, isA<AiNotice>());
      expect((messages[messages.length - 2] as UserAnswer).offTopic, isTrue);
      expect(state().turnCount, 0);
      expect(state().phase, isA<WaitingAnswer>());
    });

    test('3번 연속이면 첫 질문부터 다시 시작한다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.offTopic))]);

      for (var i = 0; i < 3; i++) {
        await viewModel().submitAnswer('딴소리 $i');
      }

      final messages = state().messages;
      expect(messages, hasLength(2));
      expect(messages.first, isA<AiNotice>());
      expect(messages.last, isA<AiQuestion>());
      expect(state().phase, isA<WaitingAnswer>());
    });

    test('중간에 정상 답변이 있으면 연속 횟수가 초기화된다', () async {
      stubTurns([
        Success(turnOf(DiagnosisNextAction.offTopic)),
        Success(turnOf(DiagnosisNextAction.offTopic)),
        Success(turnOf(DiagnosisNextAction.continueDiagnosis)),
        Success(turnOf(DiagnosisNextAction.offTopic)),
      ]);

      for (var i = 0; i < 4; i++) {
        await viewModel().submitAnswer('답변 $i');
      }

      expect(state().offTopicStreak, 1);
      expect(state().turnCount, 1);
    });
  });

  group('실패와 재시도', () {
    test('다음 질문 요청이 실패하면 turn 재시도 대상으로 멈춘다', () async {
      final error = NetworkException('오프라인');
      stubTurns([Failure(error)]);

      await viewModel().submitAnswer('답변');

      final phase = state().phase as Failed;
      expect(phase.error, same(error));
      expect(phase.retryTarget, DiagnosisRetryTarget.turn);
    });

    test('turn 재시도는 같은 기록으로 다음 질문을 다시 요청한다', () async {
      stubTurns([
        Failure(NetworkException('오프라인')),
        Success(turnOf(DiagnosisNextAction.continueDiagnosis)),
      ]);
      await viewModel().submitAnswer('답변');

      await viewModel().retry();

      expect(turnHistoryLengths, [1, 1]);
      expect(state().phase, isA<WaitingAnswer>());
      expect(state().messages.whereType<UserAnswer>(), hasLength(1));
    });

    test('분류가 실패하면 classification 재시도 대상으로 멈춘다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.readyToClassify))]);
      stubClassification([Failure(ServerException('오류'))]);

      await viewModel().submitAnswer('답변');

      expect(
        (state().phase as Failed).retryTarget,
        DiagnosisRetryTarget.classification,
      );
    });

    test('classification 재시도는 다음 질문 없이 분류만 다시 요청한다', () async {
      stubTurns([Success(turnOf(DiagnosisNextAction.readyToClassify))]);
      stubClassification([
        Failure(ServerException('오류')),
        Success(testResult),
      ]);
      await viewModel().submitAnswer('답변');

      await viewModel().retry();

      verify(() => repository.requestDiagnosisTurn(any())).called(1);
      expect(classifyHistoryLengths, [1, 1]);
      expect(state().phase, isA<Confirming>());
    });

    test('실패 상태에서는 새 답변을 받지 않는다', () async {
      stubTurns([Failure(NetworkException('오프라인'))]);
      await viewModel().submitAnswer('답변');

      await viewModel().submitAnswer('또 답변');

      expect(turnHistoryLengths, [1]);
      expect(state().phase, isA<Failed>());
    });
  });

  group('요약 확인', () {
    test('기억하기를 선택하면 프로필을 저장하고 완료한다', () async {
      await reachConfirming();
      when(
        () => repository.saveDiagnosisProfile(any()),
      ).thenAnswer((_) async => const Success(unit));

      await viewModel().confirm(remember: true);

      verify(
        () => repository.saveDiagnosisProfile(testResult.profile),
      ).called(1);
      expect((state().phase as Completed).profile, testResult.profile);
    });

    test('기억하기를 선택하지 않으면 저장 없이 완료한다', () async {
      await reachConfirming();

      await viewModel().confirm(remember: false);

      verifyNever(() => repository.saveDiagnosisProfile(any()));
      expect(state().phase, isA<Completed>());
    });

    test('저장이 실패하면 예외를 던지고 확인 단계에 남는다', () async {
      await reachConfirming();
      final error = NetworkException('오프라인');
      when(
        () => repository.saveDiagnosisProfile(any()),
      ).thenAnswer((_) async => Failure(error));

      await expectLater(
        viewModel().confirm(remember: true),
        throwsA(same(error)),
      );
      expect(state().phase, isA<Confirming>());
    });

    test('다시 진단하면 안내와 첫 질문만 남긴다', () async {
      await reachConfirming();

      viewModel().restart();

      expect(state().messages, hasLength(2));
      expect(state().messages.first, isA<AiNotice>());
      expect(state().summaryResult, isNull);
      expect(state().phase, isA<WaitingAnswer>());
    });

    test('확인 단계가 아니면 confirm을 무시한다', () async {
      await viewModel().confirm(remember: true);

      verifyNever(() => repository.saveDiagnosisProfile(any()));
      expect(state().phase, isA<WaitingAnswer>());
    });
  });
}

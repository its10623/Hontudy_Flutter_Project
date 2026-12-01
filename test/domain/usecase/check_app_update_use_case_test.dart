import 'package:flutter_test/flutter_test.dart';
import 'package:hontudy/domain/exceptions.dart';
import 'package:hontudy/domain/models/app_update.dart';
import 'package:hontudy/domain/use_cases/check_app_update_use_case.dart';
import 'package:mocktail/mocktail.dart';
import 'package:result_dart/result_dart.dart';

import '../../mock/mock_app_info_repository.dart';
import '../../mock/mock_app_update_repository.dart';

void main() {
  late MockAppUpdateRepository appUpdateRepository;
  late MockAppInfoRepository appInfoRepository;
  late CheckAppUpdateUseCase useCase;

  setUp(() {
    appUpdateRepository = MockAppUpdateRepository();
    appInfoRepository = MockAppInfoRepository();
    useCase = CheckAppUpdateUseCase(
      appInfoRepository: appInfoRepository,
      appUpdateRepository: appUpdateRepository,
    );
  });

  void stubBuild({
    required int currentBuild,
    required int minBuild,
    required int latestBuild,
    required int dismissedBuild,
  }) {
    when(
      () => appInfoRepository.fetchBuildNumber(),
    ).thenAnswer((_) async => Success(currentBuild));

    when(() => appUpdateRepository.fetchUpdatePolicy()).thenAnswer(
      (_) async => Success(
        AppUpdatePolicy(minBuild: minBuild, latestBuild: latestBuild),
      ),
    );

    when(
      () => appUpdateRepository.fetchDismissedBuild(),
    ).thenAnswer((_) async => Success(dismissedBuild));
  }

  group('강제 업데이트', () {
    test('현재 빌드가 min_build보다 낮으면 required를 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 6,
        latestBuild: 7,
        dismissedBuild: 7,
      );

      final result = await useCase();

      expect(result, (
        requirement: AppUpdateRequirement.required,
        latestBuild: 7,
      ));
    });

    test('required일 때는 닫은 빌드를 조회하지 않는다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 6,
        latestBuild: 7,
        dismissedBuild: 7,
      );

      await useCase();

      verifyNever(() => appUpdateRepository.fetchDismissedBuild());
    });

    test('현재 빌드가 min_build와 같으면 required가 아니다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 5,
        latestBuild: 5,
        dismissedBuild: 0,
      );

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 5));
    });
  });

  group('권장 업데이트', () {
    test('현재 빌드가 latest_build보다 낮으면 recommended를 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 6,
        dismissedBuild: 0,
      );

      final result = await useCase();

      expect(
        result,
        (requirement: AppUpdateRequirement.recommended, latestBuild: 6),
      );
    });

    test('이전 버전만 닫았으면 recommended를 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 7,
        dismissedBuild: 6,
      );

      final result = await useCase();

      expect(
        result,
        (requirement: AppUpdateRequirement.recommended, latestBuild: 7),
      );
    });

    test('이번 버전을 닫았으면 none을 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 6,
        dismissedBuild: 6,
      );

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 6));
    });
  });

  group('업데이트 없음', () {
    test('현재 빌드가 latest_build 이상이면 none을 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 5,
        dismissedBuild: 0,
      );

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 5));
    });

    test('정책이 기본값 0이면 none을 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 0,
        dismissedBuild: 0,
      );

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 0));
    });
  });

  group('조회 실패', () {
    test('빌드 번호 조회에 실패하면 none을 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 6,
        latestBuild: 7,
        dismissedBuild: 0,
      );
      when(
        () => appInfoRepository.fetchBuildNumber(),
      ).thenAnswer((_) async => Failure(NetworkException('build')));

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 0));
      verifyNever(() => appUpdateRepository.fetchDismissedBuild());
    });

    test('정책 조회에 실패하면 none을 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 6,
        latestBuild: 7,
        dismissedBuild: 0,
      );
      when(
        () => appUpdateRepository.fetchUpdatePolicy(),
      ).thenAnswer((_) async => Failure(NetworkException('policy')));

      final result = await useCase();

      expect(result, (requirement: AppUpdateRequirement.none, latestBuild: 0));
      verifyNever(() => appUpdateRepository.fetchDismissedBuild());
    });

    test('닫은 빌드 조회에 실패하면 recommended를 반환한다', () async {
      stubBuild(
        currentBuild: 5,
        minBuild: 0,
        latestBuild: 6,
        dismissedBuild: 0,
      );
      when(
        () => appUpdateRepository.fetchDismissedBuild(),
      ).thenAnswer((_) async => Failure(NetworkException('dismissed')));

      final result = await useCase();

      expect(
        result,
        (requirement: AppUpdateRequirement.recommended, latestBuild: 6),
      );
    });
  });
}

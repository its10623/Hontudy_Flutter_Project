import 'package:hontudy/domain/models/app_update.dart';
import 'package:hontudy/domain/repositories/app_info_repository.dart';
import 'package:hontudy/domain/repositories/app_update_repository.dart';
import 'package:result_dart/result_dart.dart';

class CheckAppUpdateUseCase {
  final AppInfoRepository _appInfoRepository;
  final AppUpdateRepository _appUpdateRepository;

  CheckAppUpdateUseCase({
    required this._appInfoRepository,
    required this._appUpdateRepository,
  });

  Future<AppUpdateStatus> call() async {
    final buildNumber = await _appInfoRepository.fetchBuildNumber().getOrNull();
    final policy = await _appUpdateRepository.fetchUpdatePolicy().getOrNull();

    if (buildNumber == null || policy == null) {
      return (requirement: AppUpdateRequirement.none, latestBuild: 0);
    }

    final latestBuild = policy.latestBuild;

    if (buildNumber < policy.minBuild) {
      return (
        requirement: AppUpdateRequirement.required,
        latestBuild: latestBuild,
      );
    }

    if (buildNumber < latestBuild) {
      final dismissedBuild = await _appUpdateRepository
          .fetchDismissedBuild()
          .getOrDefault(0);

      return (
        requirement: dismissedBuild >= latestBuild
            ? AppUpdateRequirement.none
            : AppUpdateRequirement.recommended,
        latestBuild: latestBuild,
      );
    }

    return (requirement: AppUpdateRequirement.none, latestBuild: latestBuild);
  }
}

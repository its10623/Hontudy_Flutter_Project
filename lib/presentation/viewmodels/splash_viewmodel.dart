import 'package:flutter/foundation.dart';
import 'package:hontudy/di/repository_providers.dart';
import 'package:hontudy/domain/models/app_update.dart';
import 'package:hontudy/domain/use_cases/determine_next_route_use_case.dart';
import 'package:hontudy/presentation/state/splash_state.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../di/use_case_providers.dart';

part 'splash_viewmodel.g.dart';

@riverpod
class SplashViewModel extends _$SplashViewModel {
  @override
  FutureOr<SplashState> build() async {
    final nextRoute = ref.watch(determineNextRouteUseCaseProvider).call();
    final updateStatus = kIsWeb
        ? Future.value(
            (requirement: AppUpdateRequirement.none, latestBuild: 0),
          )
        : ref.watch(checkAppUpdateUseCaseProvider).call();
    await Future.wait([
      nextRoute,
      updateStatus,
      Future.delayed(const Duration(milliseconds: 1500)),
    ]);

    final update = await updateStatus;
    final route = await nextRoute;
    if (route != NextRoute.needsTermsAgreement) {
      return SplashState(nextRoute: route, updateStatus: update);
    }

    final result = await ref.read(userRepositoryProvider).signOut();
    result.fold(
      (success) => success,
      (failure) => throw failure,
    );
    return SplashState(nextRoute: NextRoute.needsSignIn, updateStatus: update);
  }

  Future<void> dismissUpdate() async {
    final latestBuild = state.value?.updateStatus.latestBuild;
    if (latestBuild == null) return;
    await ref.read(appUpdateRepositoryProvider).saveDismissedBuild(latestBuild);
  }
}

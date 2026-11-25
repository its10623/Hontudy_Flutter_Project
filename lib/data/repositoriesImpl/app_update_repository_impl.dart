import 'package:hontudy/data/result_guard.dart';
import 'package:hontudy/domain/models/app_update.dart';
import 'package:hontudy/domain/repositories/app_update_repository.dart';
import 'package:result_dart/result_dart.dart';

import '../services/local/preferences_service.dart';
import '../services/remotes/remote_config_service.dart';

class AppUpdateRepositoryImpl implements AppUpdateRepository {
  final RemoteConfigService _remoteConfig;
  final Future<PreferenceService> _preferences;

  AppUpdateRepositoryImpl({
    required this._remoteConfig,
    required this._preferences,
  });

  @override
  AsyncResult<AppUpdatePolicy> fetchUpdatePolicy() {
    return guardAsync(() async {
      final policy = await _remoteConfig.fetchBuildPolicy();

      return AppUpdatePolicy(
        minBuild: policy.minBuild,
        latestBuild: policy.latestBuild,
      );
    });
  }

  @override
  AsyncResult<int> fetchDismissedBuild() {
    return guardAsync(() async {
      final preferences = await _preferences;

      return preferences.getDismissedUpdateBuild();
    });
  }

  @override
  AsyncResult<void> saveDismissedBuild(int build) {
    return guardAsync(() async {
      final preferences = await _preferences;
      await preferences.setDismissedUpdateBuild(build);
      return unit;
    });
  }
}

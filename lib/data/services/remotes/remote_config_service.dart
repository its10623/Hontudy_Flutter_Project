import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

class RemoteConfigService {
  static const _minBuildKey = 'min_build';
  static const _latestBuildKey = 'latest_build';

  final FirebaseRemoteConfig _remoteConfig;

  RemoteConfigService(this._remoteConfig);

  Future<({int minBuild, int latestBuild})> fetchBuildPolicy() async {
    await _remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 3),
        minimumFetchInterval: kDebugMode
            ? Duration.zero
            : const Duration(hours: 1),
      ),
    );
    await _remoteConfig.setDefaults(const {
      _minBuildKey: 0,
      _latestBuildKey: 0,
    });
    await _remoteConfig.fetchAndActivate();

    return (
      minBuild: _remoteConfig.getInt(_minBuildKey),
      latestBuild: _remoteConfig.getInt(_latestBuildKey),
    );
  }
}

import 'package:shared_preferences/shared_preferences.dart';

class PreferenceService {
  final SharedPreferences _prefs;

  PreferenceService(this._prefs);

  Future<bool> getPushNotificationEnabled() async {
    return _prefs.getBool('push_notification_enabled') ?? true;
  }

  Future<void> setPushNotificationEnabled(bool value) async {
    await _prefs.setBool('push_notification_enabled', value);
  }

  Future<int> getDismissedUpdateBuild() async {
    return _prefs.getInt('dismissed_update_build') ?? 0;
  }

  Future<void> setDismissedUpdateBuild(int build) async {
    await _prefs.setInt('dismissed_update_build', build);
  }
}

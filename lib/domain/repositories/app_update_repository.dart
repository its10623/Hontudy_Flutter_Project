import 'package:hontudy/domain/models/app_update.dart';
import 'package:result_dart/result_dart.dart';

abstract class AppUpdateRepository {
  AsyncResult<AppUpdatePolicy> fetchUpdatePolicy();
  AsyncResult<int> fetchDismissedBuild();
  AsyncResult<void> saveDismissedBuild(int build);
}

import 'package:hontudy/domain/models/app_update.dart';
import 'package:hontudy/domain/use_cases/determine_next_route_use_case.dart';

class SplashState {
  final NextRoute nextRoute;
  final AppUpdateStatus updateStatus;

  const SplashState({
    required this.nextRoute,
    required this.updateStatus,
  });
}

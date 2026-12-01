enum AppUpdateRequirement { none, recommended, required }

class AppUpdatePolicy {
  final int minBuild;
  final int latestBuild;

  const AppUpdatePolicy({required this.minBuild, required this.latestBuild});
}

typedef AppUpdateStatus = ({AppUpdateRequirement requirement, int latestBuild});

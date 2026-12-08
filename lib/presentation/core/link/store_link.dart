import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

const appStoreUrl = 'https://apps.apple.com/app/id6819966224';
const playStoreUrl =
    'https://play.google.com/store/apps/details?id=com.smoothsm.hontudy';

Future<void> openStorePage() => launchUrl(
  Uri.parse(
    defaultTargetPlatform == TargetPlatform.iOS ? appStoreUrl : playStoreUrl,
  ),
  mode: LaunchMode.externalApplication,
);

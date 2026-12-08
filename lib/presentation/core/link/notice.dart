import 'package:url_launcher/url_launcher.dart';

const noticeUrl = 'https://hontudy.com/notice/';

Future<void> openNoticePage() => launchUrl(
  Uri.parse(noticeUrl),
  mode: LaunchMode.externalApplication,
);

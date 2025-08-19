import 'package:url_launcher/url_launcher.dart';

Future<bool> sendSms(String phone, {String body = ''}) async {
  final uri = Uri(
    scheme: 'sms',
    path: phone,
    queryParameters: body.isEmpty ? null : {'body': body},
  );
  if (await canLaunchUrl(uri)) {
    return launchUrl(uri);
  }
  return false;
}

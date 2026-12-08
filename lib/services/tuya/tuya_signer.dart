import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Builds the URL part of the string to sign:
/// path, then "?" and the query sorted by key. No "?" without a query.
String tuyaSignUrl(String path, Map<String, String> query) {
  if (query.isEmpty) return path;
  final keys = query.keys.toList()..sort();
  return '$path?${keys.map((k) => '$k=${query[k]}').join('&')}';
}

/// Tuya Cloud request signature (HMAC-SHA256, upper-case hex).
///
/// Token request: leave [accessToken] empty.
/// Business request: give [accessToken].
String tuyaSign({
  required String clientId,
  required String secret,
  required String t,
  required String nonce,
  required String method,
  required String signUrl,
  String body = '',
  String accessToken = '',
}) {
  final contentHash = sha256.convert(utf8.encode(body)).toString();
  final stringToSign = '${method.toUpperCase()}\n$contentHash\n\n$signUrl';
  final str = '$clientId$accessToken$t$nonce$stringToSign';
  final mac = Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(str));
  return mac.toString().toUpperCase();
}

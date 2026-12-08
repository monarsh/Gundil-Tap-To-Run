import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../models/tuya_scene.dart';
import 'tuya_credentials.dart';
import 'tuya_signer.dart';

/// Error from the Tuya Cloud API (`success: false`).
class TuyaException implements Exception {
  const TuyaException(this.code, this.message);

  final int code;
  final String message;

  @override
  String toString() => 'Tuya error $code: $message';
}

/// Small Tuya Cloud OpenAPI client for Tap-to-Run scenes.
class TuyaClient {
  TuyaClient(
    this.credentials, {
    http.Client? httpClient,
    DateTime Function()? clock,
    this.timeout = const Duration(seconds: 10),
  })  : _http = httpClient ?? http.Client(),
        _clock = clock ?? DateTime.now;

  final TuyaCredentials credentials;
  final http.Client _http;
  final DateTime Function() _clock;
  final Duration timeout;
  final Random _random = Random.secure();

  String? _token;
  DateTime _tokenExpiry = DateTime.fromMillisecondsSinceEpoch(0);

  /// Token error codes. The client gets a new token and retries once.
  static const _tokenErrors = {1010, 1011, 1012};

  // ---------------------------------------------------------------- public

  /// Gets a token. Throws when the credentials or region are wrong.
  Future<void> testConnection() async {
    _token = null;
    await _ensureToken();
  }

  /// Home ids. Uses the manual Home ID when set. Otherwise reads the
  /// devices of the linked SmartLife account and collects their homes.
  Future<List<String>> findHomeIds() async {
    if (credentials.homeId.trim().isNotEmpty) return [credentials.homeId.trim()];
    final result = await _call('GET', '/v1.0/iot-01/associated-users/devices',
        query: {'size': '100'});
    final devices = _list(result, const ['devices', 'list']);
    final ids = <String>{};
    for (final d in devices) {
      if (d is Map) {
        final id = (d['owner_id'] ?? d['home_id'] ?? '').toString();
        if (id.isNotEmpty) ids.add(id);
      }
    }
    if (ids.isEmpty) {
      throw const TuyaException(-1,
          'No home found. Link your SmartLife account in the Tuya project, or enter the Home ID.');
    }
    return ids.toList();
  }

  /// All Tap-to-Run scenes in all homes.
  Future<List<TuyaScene>> listAllScenes() async {
    final scenes = <TuyaScene>[];
    for (final home in await findHomeIds()) {
      scenes.addAll(await listScenes(home));
    }
    return scenes;
  }

  /// Tap-to-Run scenes of one home. Tries the current API, then the legacy API.
  Future<List<TuyaScene>> listScenes(String homeId) async {
    try {
      final result = await _call('GET', '/v2.0/cloud/scene/rule', query: {
        'space_id': homeId,
        'type': 'scene',
        'page_size': '100',
      });
      return [
        for (final s in _list(result, const ['list']))
          if (s is Map)
            TuyaScene(
              id: s['id'].toString(),
              name: (s['name'] ?? s['id']).toString(),
              homeId: homeId,
              api: SceneApi.v2,
            ),
      ];
    } on TuyaException catch (v2Error) {
      try {
        final result = await _call('GET', '/v1.1/homes/$homeId/scenes');
        return [
          for (final s in _list(result, const ['list', 'scenes']))
            if (s is Map)
              TuyaScene(
                id: (s['scene_id'] ?? s['id']).toString(),
                name: (s['name'] ?? s['scene_id']).toString(),
                homeId: homeId,
                api: SceneApi.legacy,
              ),
        ];
      } on TuyaException {
        throw v2Error;
      }
    }
  }

  /// Runs one scene.
  Future<void> triggerScene({
    required String sceneId,
    required String homeId,
    required SceneApi api,
  }) async {
    final path = api == SceneApi.v2
        ? '/v2.0/cloud/scene/rule/$sceneId/actions/trigger'
        : '/v1.0/homes/$homeId/scenes/$sceneId/trigger';
    final result = await _call('POST', path, body: '');
    if (result == false) {
      throw const TuyaException(-1, 'Tuya did not run the scene.');
    }
  }

  // --------------------------------------------------------------- private

  Future<String> _ensureToken() async {
    final now = _clock();
    if (_token != null && now.isBefore(_tokenExpiry)) return _token!;
    final result = await _send('GET', '/v1.0/token', query: {'grant_type': '1'}, withToken: false);
    if (result is! Map || result['access_token'] == null) {
      throw const TuyaException(-1, 'No token in response.');
    }
    _token = result['access_token'].toString();
    final seconds = (result['expire_time'] as num?)?.toInt() ?? 7200;
    // Get a new token 60 s before the old one expires.
    _tokenExpiry = now.add(Duration(seconds: max(seconds - 60, 30)));
    return _token!;
  }

  Future<dynamic> _call(String method, String path,
      {Map<String, String> query = const {}, String body = ''}) async {
    try {
      return await _send(method, path, query: query, body: body);
    } on TuyaException catch (e) {
      if (!_tokenErrors.contains(e.code)) rethrow;
      _token = null;
      return _send(method, path, query: query, body: body);
    }
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, String> query = const {}, String body = '', bool withToken = true}) async {
    if (!credentials.isComplete) {
      throw const TuyaException(-1, 'Enter Access ID and Access Secret in settings.');
    }
    final token = withToken ? await _ensureToken() : '';
    final t = _clock().millisecondsSinceEpoch.toString();
    final nonce = List.generate(16, (_) => _random.nextInt(16).toRadixString(16)).join();
    final signUrl = tuyaSignUrl(path, query);
    final sign = tuyaSign(
      clientId: credentials.accessId,
      secret: credentials.accessSecret,
      t: t,
      nonce: nonce,
      method: method,
      signUrl: signUrl,
      body: body,
      accessToken: token,
    );
    final headers = <String, String>{
      'client_id': credentials.accessId,
      'sign': sign,
      't': t,
      'nonce': nonce,
      'sign_method': 'HMAC-SHA256',
      'Content-Type': 'application/json',
      if (withToken) 'access_token': token,
    };
    final uri = Uri.https(credentials.region.host, path, query.isEmpty ? null : query);

    final http.Response res;
    if (method == 'POST') {
      res = await _http.post(uri, headers: headers, body: body).timeout(timeout);
    } else {
      res = await _http.get(uri, headers: headers).timeout(timeout);
    }

    final Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw TuyaException(res.statusCode, 'Bad response (HTTP ${res.statusCode}).');
    }
    if (json['success'] != true) {
      throw TuyaException(
        (json['code'] as num?)?.toInt() ?? res.statusCode,
        (json['msg'] ?? 'Unknown error').toString(),
      );
    }
    return json['result'];
  }

  /// Reads a list from `result`. `result` can be a list or a map with
  /// one of [keys].
  static List<dynamic> _list(dynamic result, List<String> keys) {
    if (result is List) return result;
    if (result is Map) {
      for (final k in keys) {
        if (result[k] is List) return result[k] as List;
      }
    }
    return const [];
  }
}

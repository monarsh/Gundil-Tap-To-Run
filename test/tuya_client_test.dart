import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/models/tuya_scene.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_client.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_credentials.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_region.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const creds = TuyaCredentials(
  region: TuyaRegion.singapore,
  accessId: 'id1',
  accessSecret: 'sec1',
);

http.Response ok(Object? result) =>
    http.Response(jsonEncode({'success': true, 'result': result, 't': 1}), 200);

http.Response fail(int code, String msg) =>
    http.Response(jsonEncode({'success': false, 'code': code, 'msg': msg, 't': 1}), 200);

http.Response token([int expire = 7200]) =>
    ok({'access_token': 'tok', 'expire_time': expire, 'refresh_token': 'r', 'uid': 'u'});

void main() {
  test('token is cached and sent with signed headers', () async {
    final calls = <http.Request>[];
    final client = TuyaClient(creds, httpClient: MockClient((req) async {
      calls.add(req);
      if (req.url.path == '/v1.0/token') return token();
      return ok(true);
    }));

    await client.triggerScene(sceneId: 's1', homeId: 'h1', api: SceneApi.v2);
    await client.triggerScene(sceneId: 's2', homeId: 'h1', api: SceneApi.v2);

    expect(calls.where((c) => c.url.path == '/v1.0/token').length, 1);
    final trigger = calls[1];
    expect(trigger.method, 'POST');
    expect(trigger.url.host, 'openapi-sg.iotbing.com');
    expect(trigger.url.path, '/v2.0/cloud/scene/rule/s1/actions/trigger');
    expect(trigger.headers['client_id'], 'id1');
    expect(trigger.headers['access_token'], 'tok');
    expect(trigger.headers['sign_method'], 'HMAC-SHA256');
    expect(trigger.headers['sign'], matches(RegExp(r'^[0-9A-F]{64}$')));
    expect(calls.first.headers.containsKey('access_token'), isFalse);
  });

  test('new token after expiry', () async {
    var now = DateTime(2026, 1, 1);
    var tokens = 0;
    final client = TuyaClient(creds, clock: () => now, httpClient: MockClient((req) async {
      if (req.url.path == '/v1.0/token') {
        tokens++;
        return token(120);
      }
      return ok(true);
    }));
    await client.triggerScene(sceneId: 's', homeId: 'h', api: SceneApi.v2);
    now = now.add(const Duration(minutes: 5));
    await client.triggerScene(sceneId: 's', homeId: 'h', api: SceneApi.v2);
    expect(tokens, 2);
  });

  test('token error makes one retry with a new token', () async {
    var tokens = 0;
    var triggers = 0;
    final client = TuyaClient(creds, httpClient: MockClient((req) async {
      if (req.url.path == '/v1.0/token') {
        tokens++;
        return token();
      }
      triggers++;
      return triggers == 1 ? fail(1010, 'token invalid') : ok(true);
    }));
    await client.triggerScene(sceneId: 's', homeId: 'h', api: SceneApi.v2);
    expect(tokens, 2);
    expect(triggers, 2);
  });

  test('legacy trigger path', () async {
    String? path;
    final client = TuyaClient(creds, httpClient: MockClient((req) async {
      if (req.url.path == '/v1.0/token') return token();
      path = req.url.path;
      return ok(true);
    }));
    await client.triggerScene(sceneId: 's9', homeId: 'h7', api: SceneApi.legacy);
    expect(path, '/v1.0/homes/h7/scenes/s9/trigger');
  });

  test('list scenes: homes from linked devices, v2 API', () async {
    final client = TuyaClient(creds, httpClient: MockClient((req) async {
      switch (req.url.path) {
        case '/v1.0/token':
          return token();
        case '/v1.0/iot-01/associated-users/devices':
          return ok({
            'devices': [
              {'id': 'd1', 'owner_id': 'h1'},
              {'id': 'd2', 'owner_id': 'h1'},
            ],
          });
        case '/v2.0/cloud/scene/rule':
          expect(req.url.queryParameters['space_id'], 'h1');
          expect(req.url.queryParameters['type'], 'scene');
          return ok({
            'list': [
              {'id': 'r1', 'name': 'Open gate'},
              {'id': 'r2', 'name': 'Lights off'},
            ],
            'has_more': false,
          });
      }
      return fail(404, 'unexpected ${req.url.path}');
    }));
    final scenes = await client.listAllScenes();
    expect(scenes.map((s) => s.name), ['Open gate', 'Lights off']);
    expect(scenes.first.api, SceneApi.v2);
    expect(scenes.first.homeId, 'h1');
  });

  test('list scenes: falls back to legacy API, uses manual home id', () async {
    final client = TuyaClient(creds.copyWith(homeId: 'h5'), httpClient: MockClient((req) async {
      switch (req.url.path) {
        case '/v1.0/token':
          return token();
        case '/v2.0/cloud/scene/rule':
          return fail(1106, 'permission deny');
        case '/v1.1/homes/h5/scenes':
          return ok([
            {'scene_id': 'old1', 'name': 'Garage'},
          ]);
      }
      return fail(404, 'unexpected ${req.url.path}');
    }));
    final scenes = await client.listAllScenes();
    expect(scenes.single.id, 'old1');
    expect(scenes.single.api, SceneApi.legacy);
  });

  test('API error becomes TuyaException', () async {
    final client = TuyaClient(creds, httpClient: MockClient((req) async {
      return fail(1004, 'sign invalid');
    }));
    expect(
      client.testConnection(),
      throwsA(isA<TuyaException>().having((e) => e.code, 'code', 1004)),
    );
  });

  test('missing credentials gives a clear error', () async {
    final client = TuyaClient(const TuyaCredentials(), httpClient: MockClient((_) async => ok(null)));
    expect(client.testConnection(), throwsA(isA<TuyaException>()));
  });
}

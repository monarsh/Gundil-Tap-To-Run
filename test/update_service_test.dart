import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/services/update_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';

UpdateService service(http.Response Function(http.Request) handler, {String current = '0.5.0'}) =>
    UpdateService(
      flavor: 'car',
      httpClient: MockClient((req) async => handler(req)),
      packageInfo: () async => PackageInfo(
        appName: 'Gundil Tap To Run',
        packageName: 'com.gundil.gundil_tap_to_run.car',
        version: current,
        buildNumber: '5',
      ),
    );

http.Response release(String tag, {List<String> assets = const ['gundil-tap-to-run-car.apk']}) =>
    http.Response(
      jsonEncode({
        'tag_name': tag,
        'body': '- New thing',
        'assets': [
          for (final a in assets)
            {
              'name': a,
              'browser_download_url': 'https://github.com/x/$a',
              'digest': 'sha256:abc123',
            },
        ],
      }),
      200,
    );

void main() {
  test('version compare', () {
    expect(isNewerVersion('0.5.1', '0.5.0'), isTrue);
    expect(isNewerVersion('v1.0.0', '0.9.9'), isTrue);
    expect(isNewerVersion('0.10.0', '0.9.0'), isTrue);
    expect(isNewerVersion('0.5.0', '0.5.0'), isFalse);
    expect(isNewerVersion('0.4.9', '0.5.0'), isFalse);
    expect(isNewerVersion('0.5.0+9', '0.5.0'), isFalse);
  });

  test('newer release gives update info for this flavor', () async {
    final s = service((req) {
      expect(req.url.toString(),
          'https://api.github.com/repos/monarsh/Gundil-Tap-To-Run/releases/latest');
      return release('v0.6.0', assets: [
        'gundil-tap-to-run-phone.apk',
        'gundil-tap-to-run-car.apk',
      ]);
    });
    final info = await s.check();
    expect(info, isNotNull);
    expect(info!.version, '0.6.0');
    expect(info.apkUrl, 'https://github.com/x/gundil-tap-to-run-car.apk');
    expect(info.sha256, 'abc123');
    expect(info.notes, '- New thing');
  });

  test('same version gives no update', () async {
    expect(await service((_) => release('v0.5.0')).check(), isNull);
  });

  test('release without this flavor gives no update', () async {
    final s = service((_) => release('v0.6.0', assets: ['gundil-tap-to-run-phone.apk']));
    expect(await s.check(), isNull);
  });

  test('no release yet gives no update', () async {
    expect(await service((_) => http.Response('{}', 404)).check(), isNull);
  });

  test('server error throws', () async {
    expect(service((_) => http.Response('x', 500)).check(), throwsException);
  });
}

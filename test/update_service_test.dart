import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/services/update_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

UpdateService service(http.Response Function(http.Request) handler, {String current = '0.6.1'}) =>
    UpdateService(
      flavor: 'car',
      httpClient: MockClient((req) async => handler(req)),
      packageInfo: () async => PackageInfo(
        appName: 'Gundil Tap To Run',
        packageName: 'com.gundil.gundil_tap_to_run.car',
        version: current,
        buildNumber: '9',
      ),
    );

Map<String, Object> release(String tag,
        {bool pre = false, bool draft = false, List<String> assets = const ['gundil-tap-to-run-car.apk']}) =>
    {
      'tag_name': tag,
      'prerelease': pre,
      'draft': draft,
      'body': 'Notes $tag',
      'assets': [
        for (final a in assets)
          {'name': a, 'browser_download_url': 'https://github.com/x/$tag/$a', 'digest': 'sha256:abc123'},
      ],
    };

http.Response list(List<Map<String, Object>> releases) => http.Response(jsonEncode(releases), 200);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('version compare with pre-releases', () {
    expect(isNewerVersion('0.5.1', '0.5.0'), isTrue);
    expect(isNewerVersion('v1.0.0', '0.9.9'), isTrue);
    expect(isNewerVersion('0.10.0', '0.9.0'), isTrue);
    expect(isNewerVersion('0.5.0', '0.5.0'), isFalse);
    expect(isNewerVersion('0.5.0+9', '0.5.0'), isFalse);
    expect(isNewerVersion('0.7.0-beta.1', '0.6.1'), isTrue);
    expect(isNewerVersion('0.7.0-beta.2', '0.7.0-beta.1'), isTrue);
    expect(isNewerVersion('0.7.0-beta.10', '0.7.0-beta.9'), isTrue);
    expect(isNewerVersion('0.7.0', '0.7.0-beta.9'), isTrue);
    expect(isNewerVersion('0.7.0-beta.1', '0.7.0'), isFalse);
    expect(isNewerVersion('0.7.0-rc.1', '0.7.0-beta.3'), isTrue);
  });

  test('pre-releases on: newest version wins', () async {
    final s = service((req) {
      expect(req.url.path, '/repos/monarsh/Gundil-Tap-To-Run/releases');
      return list([
        release('v0.6.1'),
        release('v0.7.0-beta.2', pre: true),
        release('v0.7.0-beta.1', pre: true),
        release('v0.7.0-beta.3', pre: true, draft: true),
      ]);
    });
    final info = await s.check();
    expect(info!.version, '0.7.0-beta.2');
    expect(info.prerelease, isTrue);
    expect(info.apkUrl, 'https://github.com/x/v0.7.0-beta.2/gundil-tap-to-run-car.apk');
    expect(info.sha256, 'abc123');
  });

  test('pre-releases off: only production releases', () async {
    final s = service((_) => list([
          release('v0.7.0-beta.2', pre: true),
          release('v0.6.2'),
        ]));
    await s.setIncludePrereleases(false);
    final info = await s.check();
    expect(info!.version, '0.6.2');
    expect(info.prerelease, isFalse);
  });

  test('production release beats its pre-releases', () async {
    final s = service((_) => list([release('v0.7.0-beta.2', pre: true), release('v0.7.0')]),
        current: '0.7.0-beta.2');
    expect((await s.check())!.version, '0.7.0');
  });

  test('same version gives no update', () async {
    expect(await service((_) => list([release('v0.6.1')])).check(), isNull);
  });

  test('release without this flavor is skipped', () async {
    final s = service((_) => list([
          release('v0.8.0', assets: ['gundil-tap-to-run-phone.apk']),
          release('v0.7.0'),
        ]));
    expect((await s.check())!.version, '0.7.0');
  });

  test('no release yet gives no update', () async {
    expect(await service((_) => http.Response('{}', 404)).check(), isNull);
    expect(await service((_) => list([])).check(), isNull);
  });

  test('server error throws', () async {
    expect(service((_) => http.Response('x', 500)).check(), throwsException);
  });

  test('pre-release setting is saved, default on', () async {
    final s = service((_) => list([]));
    expect(await s.includePrereleases(), isTrue);
    await s.setIncludePrereleases(false);
    expect(await s.includePrereleases(), isFalse);
  });

  test('check at start runs at most once per 12 hours', () async {
    var calls = 0;
    final s = service((req) {
      calls++;
      return list([release('v0.7.0')]);
    });
    final t0 = DateTime(2026, 12, 12, 8);
    expect((await s.checkIfDue(now: t0))!.version, '0.7.0');
    expect(await s.checkIfDue(now: t0.add(const Duration(hours: 11))), isNull);
    expect(calls, 1);
    expect(await s.checkIfDue(now: t0.add(const Duration(hours: 12))), isNotNull);
    expect(calls, 2);
    // The button check always calls GitHub.
    await s.check();
    expect(calls, 3);
  });
}

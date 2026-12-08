import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// A newer app version on GitHub Releases.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    required this.apkUrl,
    this.sha256 = '',
  });

  final String version;
  final String notes;
  final String apkUrl;
  final String sha256;
}

/// Compares "1.2.3" versions. True when [latest] is newer than [current].
bool isNewerVersion(String latest, String current) {
  List<int> parts(String v) => v
      .replaceFirst(RegExp(r'^v'), '')
      .split('+')
      .first
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList();
  final a = parts(latest), b = parts(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Checks GitHub Releases and installs the APK of this flavor.
class UpdateService {
  UpdateService({
    required this.flavor,
    http.Client? httpClient,
    Future<PackageInfo> Function()? packageInfo,
  })  : _http = httpClient ?? http.Client(),
        _packageInfo = packageInfo ?? PackageInfo.fromPlatform;

  static const repo = 'monarsh/Gundil-Tap-To-Run';

  final String flavor;
  final http.Client _http;
  final Future<PackageInfo> Function() _packageInfo;

  /// Release asset name for this flavor.
  String get assetName => 'gundil-tap-to-run-$flavor.apk';

  Future<String> currentVersion() async => (await _packageInfo()).version;

  /// Returns the update, or null when the app is up to date.
  Future<UpdateInfo?> check() async {
    final res = await _http.get(
      Uri.https('api.github.com', '/repos/$repo/releases/latest'),
      headers: {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) return null; // No release yet.
    if (res.statusCode != 200) {
      throw Exception('GitHub returned HTTP ${res.statusCode}.');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final version = (json['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^v'), '');
    if (!isNewerVersion(version, await currentVersion())) return null;

    final assets = (json['assets'] as List? ?? const []).cast<Map<String, dynamic>>();
    final asset = assets.where((a) => a['name'] == assetName).firstOrNull;
    if (asset == null) return null;
    final digest = (asset['digest'] as String? ?? '');
    return UpdateInfo(
      version: version,
      notes: (json['body'] as String? ?? '').trim(),
      apkUrl: asset['browser_download_url'] as String,
      sha256: digest.startsWith('sha256:') ? digest.substring(7) : '',
    );
  }

  /// Downloads the APK and opens the Android installer.
  Future<Stream<OtaEvent>> install(UpdateInfo info) async {
    final pkg = (await _packageInfo()).packageName;
    return OtaUpdate().execute(
      info.apkUrl,
      destinationFilename: 'gundil-tap-to-run.apk',
      sha256checksum: info.sha256.isEmpty ? null : info.sha256,
      androidProviderAuthority: '$pkg.ota_update_provider',
    );
  }
}

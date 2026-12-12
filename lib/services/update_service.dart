import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A newer app version on GitHub Releases.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.notes,
    required this.apkUrl,
    this.sha256 = '',
    this.prerelease = false,
  });

  final String version;
  final String notes;
  final String apkUrl;
  final String sha256;
  final bool prerelease;
}

/// Compares semantic versions, with pre-release support
/// ("0.7.0-beta.1" < "0.7.0-beta.2" < "0.7.0"). Build metadata (+n) is ignored.
int compareVersions(String a, String b) {
  (List<int>, List<String>) parse(String v) {
    final s = v.trim().replaceFirst(RegExp(r'^v'), '').split('+').first;
    final dash = s.indexOf('-');
    final core = dash < 0 ? s : s.substring(0, dash);
    final pre = dash < 0 ? <String>[] : s.substring(dash + 1).split('.');
    final nums = core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    while (nums.length < 3) {
      nums.add(0);
    }
    return (nums, pre);
  }

  final (ca, pa) = parse(a);
  final (cb, pb) = parse(b);
  for (var i = 0; i < 3; i++) {
    if (ca[i] != cb[i]) return ca[i].compareTo(cb[i]);
  }
  if (pa.isEmpty && pb.isEmpty) return 0;
  if (pa.isEmpty) return 1; // A release is newer than its pre-releases.
  if (pb.isEmpty) return -1;
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final x = int.tryParse(pa[i]), y = int.tryParse(pb[i]);
    final int c;
    if (x != null && y != null) {
      c = x.compareTo(y);
    } else if (x != null) {
      c = -1; // Numeric identifiers sort before text.
    } else if (y != null) {
      c = 1;
    } else {
      c = pa[i].compareTo(pb[i]);
    }
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}

/// True when [latest] is newer than [current].
bool isNewerVersion(String latest, String current) => compareVersions(latest, current) > 0;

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

  static const _kPrerelease = 'update_include_prereleases';

  /// True: the app also updates to pre-releases. Default: true.
  Future<bool> includePrereleases() async =>
      (await SharedPreferences.getInstance()).getBool(_kPrerelease) ?? true;

  Future<void> setIncludePrereleases(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_kPrerelease, value);

  static const _kLastCheck = 'update_last_check_ms';

  /// Time between automatic checks at app start. Fewer network wake-ups.
  static const autoCheckEvery = Duration(hours: 12);

  /// Checks at most once per [autoCheckEvery]. For the check at app start.
  /// The "Check for update" button uses [check] and always checks.
  Future<UpdateInfo?> checkIfDue({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final t = now ?? DateTime.now();
    final last = prefs.getInt(_kLastCheck);
    if (last != null) {
      final age = t.difference(DateTime.fromMillisecondsSinceEpoch(last));
      if (!age.isNegative && age < autoCheckEvery) return null;
    }
    final info = await check();
    await prefs.setInt(_kLastCheck, t.millisecondsSinceEpoch);
    return info;
  }

  /// Returns the newest release for this flavor that is newer than the app,
  /// or null when the app is up to date. Skips pre-releases when the
  /// pre-release setting is off.
  Future<UpdateInfo?> check() async {
    final res = await _http.get(
      Uri.https('api.github.com', '/repos/$repo/releases', {'per_page': '30'}),
      headers: {'Accept': 'application/vnd.github+json'},
    ).timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) return null; // No release yet.
    if (res.statusCode != 200) {
      throw Exception('GitHub returned HTTP ${res.statusCode}.');
    }
    final withPre = await includePrereleases();
    UpdateInfo? best;
    for (final r in (jsonDecode(res.body) as List).cast<Map<String, dynamic>>()) {
      if (r['draft'] == true) continue;
      if (r['prerelease'] == true && !withPre) continue;
      final version = (r['tag_name'] as String? ?? '').replaceFirst(RegExp(r'^v'), '');
      if (best != null && !isNewerVersion(version, best.version)) continue;
      final assets = (r['assets'] as List? ?? const []).cast<Map<String, dynamic>>();
      final asset = assets.where((a) => a['name'] == assetName).firstOrNull;
      if (asset == null) continue;
      final digest = (asset['digest'] as String? ?? '');
      best = UpdateInfo(
        version: version,
        notes: (r['body'] as String? ?? '').trim(),
        apkUrl: asset['browser_download_url'] as String,
        sha256: digest.startsWith('sha256:') ? digest.substring(7) : '',
        prerelease: r['prerelease'] == true,
      );
    }
    if (best == null || !isNewerVersion(best.version, await currentVersion())) return null;
    return best;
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

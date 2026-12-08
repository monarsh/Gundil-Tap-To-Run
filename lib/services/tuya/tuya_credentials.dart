import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tuya_region.dart';

/// Tuya cloud project credentials entered by the user.
class TuyaCredentials {
  const TuyaCredentials({
    this.region = TuyaRegion.centralEurope,
    this.accessId = '',
    this.accessSecret = '',
    this.homeId = '',
  });

  final TuyaRegion region;
  final String accessId;
  final String accessSecret;

  /// Optional. Empty means: find homes from the linked account.
  final String homeId;

  bool get isComplete => accessId.isNotEmpty && accessSecret.isNotEmpty;

  TuyaCredentials copyWith({
    TuyaRegion? region,
    String? accessId,
    String? accessSecret,
    String? homeId,
  }) =>
      TuyaCredentials(
        region: region ?? this.region,
        accessId: accessId ?? this.accessId,
        accessSecret: accessSecret ?? this.accessSecret,
        homeId: homeId ?? this.homeId,
      );

  @override
  bool operator ==(Object other) =>
      other is TuyaCredentials &&
      other.region == region &&
      other.accessId == accessId &&
      other.accessSecret == accessSecret &&
      other.homeId == homeId;

  @override
  int get hashCode => Object.hash(region, accessId, accessSecret, homeId);
}

/// Saves and loads credentials.
abstract class CredentialStore {
  Future<TuyaCredentials> load();
  Future<void> save(TuyaCredentials credentials);
}

/// Device storage. The secret goes to encrypted storage.
class SecureCredentialStore implements CredentialStore {
  SecureCredentialStore({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secure;

  static const _kRegion = 'tuya_region';
  static const _kId = 'tuya_access_id';
  static const _kHome = 'tuya_home_id';
  static const _kSecret = 'tuya_access_secret';

  @override
  Future<TuyaCredentials> load() async {
    final prefs = await SharedPreferences.getInstance();
    String secret = '';
    try {
      secret = await _secure.read(key: _kSecret) ?? '';
    } catch (_) {
      secret = '';
    }
    return TuyaCredentials(
      region: TuyaRegion.byName(prefs.getString(_kRegion)),
      accessId: prefs.getString(_kId) ?? '',
      homeId: prefs.getString(_kHome) ?? '',
      accessSecret: secret,
    );
  }

  @override
  Future<void> save(TuyaCredentials c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRegion, c.region.name);
    await prefs.setString(_kId, c.accessId);
    await prefs.setString(_kHome, c.homeId);
    await _secure.write(key: _kSecret, value: c.accessSecret);
  }
}

/// In-memory storage for tests.
class MemoryCredentialStore implements CredentialStore {
  MemoryCredentialStore([this._value = const TuyaCredentials()]);

  TuyaCredentials _value;

  @override
  Future<TuyaCredentials> load() async => _value;

  @override
  Future<void> save(TuyaCredentials credentials) async => _value = credentials;
}

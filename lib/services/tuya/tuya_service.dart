import 'package:http/http.dart' as http;

import 'tuya_client.dart';
import 'tuya_credentials.dart';

/// Holds the credentials and one shared [TuyaClient].
class TuyaService {
  TuyaService(this._store, {this.httpClient});

  final CredentialStore _store;
  /// Optional HTTP client, for tests.
  final http.Client? httpClient;

  TuyaCredentials? _credentials;
  TuyaClient? _client;

  Future<TuyaCredentials> credentials() async => _credentials ??= await _store.load();

  /// Saves new credentials. A new client is made on the next call.
  Future<void> update(TuyaCredentials c) async {
    await _store.save(c);
    if (c != _credentials) _client = null;
    _credentials = c;
  }

  Future<TuyaClient> client() async {
    final c = await credentials();
    return _client ??= TuyaClient(c, httpClient: httpClient);
  }
}

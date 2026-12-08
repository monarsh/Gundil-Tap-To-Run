import 'package:flutter_test/flutter_test.dart';
import 'package:gundil_tap_to_run/services/tuya/tuya_signer.dart';

void main() {
  test('sign URL sorts query by key', () {
    expect(tuyaSignUrl('/v1.0/token', {'grant_type': '1'}), '/v1.0/token?grant_type=1');
    expect(tuyaSignUrl('/p', {'b': '2', 'a': '1'}), '/p?a=1&b=2');
    expect(tuyaSignUrl('/p', {}), '/p');
  });

  // Expected values come from an independent Python (hmac/hashlib) script.
  test('token request signature', () {
    expect(
      tuyaSign(
        clientId: 'cid123',
        secret: 'secret456',
        t: '1588925778000',
        nonce: 'abc',
        method: 'GET',
        signUrl: '/v1.0/token?grant_type=1',
      ),
      'EEF164FC6DAB9F396F318546EF1FC294BED0D52919807B176ECB32F0AE64CA04',
    );
  });

  test('business request signature with body and token', () {
    expect(
      tuyaSign(
        clientId: 'cid123',
        secret: 'secret456',
        t: '1588925778000',
        nonce: 'abc',
        method: 'POST',
        signUrl: '/v2.0/x?a=1&b=2',
        body: '{"a":1}',
        accessToken: 'tok789',
      ),
      'D717967E60C3B08A479C7F2B42BE4F3D1581CF45DCBC5C46443A7FC27D444090',
    );
  });
}

import 'dart:async';

import 'package:http/http.dart' as http;

import 'scene_runner.dart';
import 'tuya/tuya_client.dart';

/// Short text for an error, for the user.
String describeError(Object e) {
  if (e is NoSceneLinked) return 'No scene linked. Long-press the gear to open settings.';
  if (e is TuyaException) return e.code > 0 ? 'Tuya: ${e.message} (${e.code})' : e.message;
  if (e is http.ClientException) return 'No internet connection.';
  if (e is TimeoutException) return 'Tuya did not answer in time.';
  return 'Error: $e';
}

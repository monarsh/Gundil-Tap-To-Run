import '../models/scene_button.dart';
import 'tuya/tuya_service.dart';

/// The button has no linked scene.
class NoSceneLinked implements Exception {
  const NoSceneLinked();
}

/// Runs the scene of a button.
abstract class SceneRunner {
  /// True when a button must have a linked scene before it can run.
  bool get requiresLink;

  Future<void> run(SceneButton button);
}

/// Demo runner. It waits, then reports success.
/// Used for tests and the web preview (Tuya blocks browser calls).
class FakeSceneRunner implements SceneRunner {
  const FakeSceneRunner({this.delay = const Duration(seconds: 1)});

  final Duration delay;

  @override
  bool get requiresLink => false;

  @override
  Future<void> run(SceneButton button) => Future.delayed(delay);
}

/// Runs the linked SmartLife Tap-to-Run scene through Tuya Cloud.
class TuyaSceneRunner implements SceneRunner {
  const TuyaSceneRunner(this.service);

  final TuyaService service;

  @override
  bool get requiresLink => true;

  @override
  Future<void> run(SceneButton button) async {
    if (button.sceneId.isEmpty) throw const NoSceneLinked();
    final client = await service.client();
    await client.triggerScene(
      sceneId: button.sceneId,
      homeId: button.homeId,
      api: button.sceneApi,
    );
  }
}

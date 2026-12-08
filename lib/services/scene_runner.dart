import '../models/scene_button.dart';

/// Runs the scene of a button.
abstract class SceneRunner {
  Future<void> run(SceneButton button);
}

/// UI draft runner. It waits 1 second and reports success.
/// v0.2.0 replaces it with a Tuya Cloud runner.
class FakeSceneRunner implements SceneRunner {
  const FakeSceneRunner({this.delay = const Duration(seconds: 1)});

  final Duration delay;

  @override
  Future<void> run(SceneButton button) => Future.delayed(delay);
}

/// Which Tuya API a scene came from. Trigger must use the same one.
enum SceneApi { v2, legacy }

/// One SmartLife Tap-to-Run scene.
class TuyaScene {
  const TuyaScene({
    required this.id,
    required this.name,
    required this.homeId,
    required this.api,
  });

  final String id;
  final String name;
  final String homeId;
  final SceneApi api;
}

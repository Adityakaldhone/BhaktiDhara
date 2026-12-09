/// Native wake-word audio capture hook.
///
/// The offline ONNX wake-word engine (`sherpa_onnx` + `record` + `.onnx`
/// weights archived under `.asset_originals/bhakti_wake/`) is intentionally
/// omitted from release builds while `kEnableBhaktiAi` is `false` to save ~30 MB
/// of Android download size and ~21 MB of Web build assets. Before enabling
/// `kEnableBhaktiAi = true`, restore `sherpa_onnx`, `record`, and on-demand or
/// bundled wake-model loading here.
class WakeAudio {
  static bool get supported => false;

  Future<bool> permission({required bool request}) async => false;

  Future<void> start(void Function() wake, void Function() interrupted) async {}

  Future<void> stop() async {}
}

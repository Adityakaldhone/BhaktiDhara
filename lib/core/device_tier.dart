/// What the phone can comfortably do, read once at launch.
///
/// Android passes these values as Dart entrypoint arguments (see
/// `MainActivity.getDartEntrypointArgs`), so reading them costs nothing and
/// needs no platform channel before the first frame. Elsewhere (iOS, web,
/// tests) no arguments arrive and the phone counts as capable.
class DeviceTier {
  const DeviceTier({this.sdk, this.ramMb, this.lowRamFlag = false, this.is64Bit = true});

  /// Phones below this much memory get the light experience.
  static const int lowRamThresholdMb = 3072;

  /// Android 10. Older phones are slower and their GPU drivers struggle with
  /// live blur.
  static const int modernSdk = 29;

  final int? sdk;
  final int? ramMb;
  final bool lowRamFlag;
  final bool is64Bit;

  static DeviceTier current = const DeviceTier();

  static void init(List<String> args) => current = parse(args);

  static DeviceTier parse(List<String> args) {
    final values = <String, String>{
      for (final arg in args)
        if (arg.contains('=')) arg.substring(0, arg.indexOf('=')): arg.substring(arg.indexOf('=') + 1),
    };
    return DeviceTier(
      sdk: int.tryParse(values['sdk'] ?? ''),
      ramMb: int.tryParse(values['ram_mb'] ?? ''),
      lowRamFlag: values['low_ram'] == 'true',
      is64Bit: values['is64'] != 'false',
    );
  }

  bool get _lowMemory => lowRamFlag || (ramMb != null && ramMb! > 0 && ramMb! < lowRamThresholdMb);

  /// Older, smaller or 32-bit phones: skip live blur and session recording,
  /// keep image caches small.
  bool get isLowEnd => !is64Bit || _lowMemory || (sdk != null && sdk! < modernSdk);

  /// Session replay copies every on-screen image and runs three background
  /// isolates; 32-bit and low-memory phones crash or stall under it.
  bool get canRecordSessions => is64Bit && !_lowMemory;

  /// How long launch-time housekeeping (reminder rescheduling) waits, so it
  /// doesn't compete with the first screen for the main thread.
  Duration get startupUpkeepDelay => Duration(seconds: isLowEnd ? 6 : 3);

  @override
  String toString() => 'DeviceTier(sdk: $sdk, ramMb: $ramMb, lowRam: $lowRamFlag, is64: $is64Bit, lowEnd: $isLowEnd)';
}

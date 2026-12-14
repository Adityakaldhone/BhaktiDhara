import 'package:flutter/material.dart';

/// Colours of the "Morning puja" look (redesign direction B1): warm ivory
/// ground, deep brown text, saffron for actions and festival moments.
///
/// Every text colour here passes WCAG AA (4.5:1) on [ground] and [surface].
abstract final class BhaktiColors {
  static const ground = Color(0xFFFBF5EA);
  static const surface = Color(0xFFFFFDF8);
  static const surfaceWarm = Color(0xFFFFF3E3);
  static const hairline = Color(0xFFEEE2CF);
  static const divider = Color(0xFFF1E7D7);

  /// Titles and body text (13.9:1 on [ground]).
  static const ink = Color(0xFF2B1A12);

  /// Subtitles and captions (6.4:1 on [ground]).
  static const inkMuted = Color(0xFF6B5A4C);

  /// Links and small saffron text (6.1:1 on [ground]).
  static const saffronText = Color(0xFFB3400C);

  /// Festival highlight fill; white text on it is 5.6:1.
  static const saffronFill = Color(0xFFB3400C);
  static const deepSaffron = Color(0xFF9A3409);
  static const ember = Color(0xFF7A2E0C);
  static const ringPuja = Color(0xFFE07A2E);
  static const ringTrack = Color(0xFFF3E3CC);
  static const rahu = Color(0xFFA3271B);
  static const success = Color(0xFF2E6B4F);

  /// Send-to-WhatsApp green; white text on it is 5.3:1.
  static const send = Color(0xFF1F7A4D);
  static const festiveMaroon = Color(0xFF8E1B1B);
  static const festiveMaroonDeep = Color(0xFF4A0D0D);
  static const festiveGold = Color(0xFFFFD98A);

  static const sunriseTop = Color(0xFFFFEBD2);
  static const sunriseMid = Color(0xFFFCCB91);
  static const sunriseLow = Color(0xFFEE8E4E);
}

abstract final class BhaktiRadii {
  static const card = 26.0;
  static const tile = 22.0;
  static const hero = 32.0;
}

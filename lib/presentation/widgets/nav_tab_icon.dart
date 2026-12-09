import 'package:flutter/material.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/theme.dart';

/// Full-color tab artwork plus its label. The drawing stays untinted.
/// Long labels scale down only as far as the tab width requires.
class NavTabIcon extends StatelessWidget {
  const NavTabIcon(
    this.asset, {
    required this.label,
    super.key,
    this.active = false,
  });

  static const home = 'assets/nav/home.webp';
  static const mandir = 'assets/nav/mandir.webp';
  static const horoscope = 'assets/nav/horoscope.webp';
  static const bhandar = 'assets/nav/bhandar.webp';
  static const more = 'assets/nav/more.webp';

  static const selectedLabelSize = 18.0;
  static const unselectedLabelSize = 16.0;

  final String asset;
  final String label;
  final bool active;

  double get labelSize => active ? selectedLabelSize : unselectedLabelSize;

  @override
  Widget build(BuildContext context) {
    final iconSize = active ? 32.0 : 28.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          asset,
          width: iconSize,
          height: iconSize,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppFonts.mukta(
                fontSize: labelSize,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                height: 1.05,
                color: active
                    ? MandirTheme.primarySaffron
                    : MandirTheme.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

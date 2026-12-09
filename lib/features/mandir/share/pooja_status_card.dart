import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/app_fonts.dart';
import '../../../core/theme/theme.dart';

/// Portrait keepsake laid out at 360×640 logical pixels.
/// Captured at [exportPixelRatio] it becomes a 1080×1920 status image.
class PoojaStatusCard extends StatelessWidget {
  const PoojaStatusCard({
    super.key,
    required this.shrine,
    required this.deityName,
    required this.lang,
  });

  static const double logicalWidth = 360;
  static const double logicalHeight = 640;
  static const double exportPixelRatio = 3;

  final ui.Image shrine;
  final String deityName;
  final String lang;

  Locale get _locale => Locale(lang == 'hi' || lang == 'mr' ? lang : 'en');

  TextStyle _deityStyle() {
    if (lang == 'mr') {
      return AppFonts.tiroDevanagariMarathi(
        fontSize: 28,
        height: 1.35,
        color: MandirTheme.secondaryMaroon,
        locale: _locale,
      );
    }
    return AppFonts.mukta(
      fontSize: 26,
      height: 1.3,
      fontWeight: FontWeight.w800,
      color: MandirTheme.secondaryMaroon,
      locale: _locale,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MandirTheme.backgroundCream,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 44, 22, 40),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: MandirTheme.goldenAccent.withValues(alpha: 0.85), width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DecoratedBox(
                    key: const Key('pooja-card-shrine'),
                    decoration: BoxDecoration(
                      color: const Color(0xFF140604),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFC58B25), width: 1.2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: RawImage(
                            image: shrine,
                            filterQuality: FilterQuality.high,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: 72,
                  height: 1,
                  color: MandirTheme.goldenAccent.withValues(alpha: 0.9),
                ),
                const SizedBox(height: 12),
                _FittingLines(
                  key: const Key('pooja-card-deity-name'),
                  text: deityName,
                  style: _deityStyle(),
                  maxLines: 2,
                  minFontSize: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps [text] inside [maxLines] by easing the font size down, so a long
/// deity name wraps instead of being clipped.
class _FittingLines extends StatelessWidget {
  const _FittingLines({
    super.key,
    required this.text,
    required this.style,
    required this.maxLines,
    required this.minFontSize,
  });

  final String text;
  final TextStyle style;
  final int maxLines;
  final double minFontSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 280.0;
        final maxWidth = (rawWidth - 1).clamp(40.0, rawWidth);
        var size = style.fontSize ?? minFontSize;
        TextPainter painterAt(double fontSize) {
          return TextPainter(
            text: TextSpan(text: text, style: style.copyWith(fontSize: fontSize)),
            textAlign: TextAlign.center,
            textDirection: Directionality.of(context),
            maxLines: maxLines,
            locale: style.locale,
          )..layout(maxWidth: maxWidth);
        }

        var painter = painterAt(size);
        while (size > minFontSize && painter.didExceedMaxLines) {
          size -= 0.5;
          painter = painterAt(size);
        }
        return Text(
          text,
          textAlign: TextAlign.center,
          maxLines: maxLines,
          overflow: painter.didExceedMaxLines ? TextOverflow.ellipsis : TextOverflow.clip,
          style: style.copyWith(fontSize: size),
        );
      },
    );
  }
}

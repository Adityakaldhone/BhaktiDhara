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
  static const EdgeInsets outerMargin = EdgeInsets.fromLTRB(22, 44, 22, 40);
  static const double outerRadius = 18;
  static const double outerBorderWidth = 1;
  static const EdgeInsets innerPadding = EdgeInsets.fromLTRB(14, 14, 14, 16);
  static const Color shrineBackground = Color(0xFF140604);
  static const Color shrineBorder = Color(0xFFC58B25);
  static const double shrineRadius = 14;
  static const double shrineBorderWidth = 1.2;
  static const double shrineInset = 5;
  static const double shrineInnerRadius = 10;
  static const double shrineToDividerGap = 14;
  static const double dividerHeight = 1;
  static const double dividerToNameGap = 12;
  static const int nameMaxLines = 2;
  static const double nameMinFontSize = 18;

  final ui.Image shrine;
  final String deityName;
  final String lang;

  /// Locale for deity typography on the card (`en`, `hi`, or `mr`).
  static Locale localeForLang(String lang) => Locale(lang == 'hi' || lang == 'mr' ? lang : 'en');

  /// Base text style used for the deity title on the status card.
  static TextStyle deityTextStyle(String lang) {
    final locale = localeForLang(lang);
    if (lang == 'mr') {
      return AppFonts.tiroDevanagariMarathi(
        fontSize: 28,
        height: 1.35,
        color: MandirTheme.secondaryMaroon,
        locale: locale,
      );
    }
    return AppFonts.mukta(
      fontSize: 26,
      height: 1.3,
      fontWeight: FontWeight.w800,
      color: MandirTheme.secondaryMaroon,
      locale: locale,
    );
  }

  /// Fits [text] inside [maxLines] by stepping font size down to [minFontSize].
  static ({double fontSize, bool didOverflow}) fitDeityName({
    required String text,
    required TextStyle style,
    required double availableWidth,
    required TextDirection textDirection,
    int maxLines = nameMaxLines,
    double minFontSize = nameMinFontSize,
  }) {
    final maxWidth = (availableWidth - 1).clamp(40.0, availableWidth);
    var size = style.fontSize ?? minFontSize;
    TextPainter measure(double fontSize) {
      return TextPainter(
        text: TextSpan(text: text, style: style.copyWith(fontSize: fontSize)),
        textAlign: TextAlign.center,
        textDirection: textDirection,
        maxLines: maxLines,
        locale: style.locale,
      )..layout(maxWidth: maxWidth);
    }

    var painter = measure(size);
    try {
      while (size > minFontSize && painter.didExceedMaxLines) {
        size -= 0.5;
        final next = measure(size);
        painter.dispose();
        painter = next;
      }
      return (fontSize: size, didOverflow: painter.didExceedMaxLines);
    } finally {
      painter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MandirTheme.backgroundCream,
      child: Padding(
        padding: outerMargin,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(outerRadius),
            border: Border.all(
              color: MandirTheme.goldenAccent.withValues(alpha: 0.85),
              width: outerBorderWidth,
            ),
          ),
          child: Padding(
            padding: innerPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DecoratedBox(
                    key: const Key('pooja-card-shrine'),
                    decoration: BoxDecoration(
                      color: shrineBackground,
                      borderRadius: BorderRadius.circular(shrineRadius),
                      border: Border.all(color: shrineBorder, width: shrineBorderWidth),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(shrineInset),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(shrineInnerRadius),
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
                const SizedBox(height: shrineToDividerGap),
                Container(
                  width: 72,
                  height: dividerHeight,
                  color: MandirTheme.goldenAccent.withValues(alpha: 0.9),
                ),
                const SizedBox(height: dividerToNameGap),
                _FittingLines(
                  key: const Key('pooja-card-deity-name'),
                  text: deityName,
                  style: deityTextStyle(lang),
                  maxLines: nameMaxLines,
                  minFontSize: nameMinFontSize,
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
        final fit = PoojaStatusCard.fitDeityName(
          text: text,
          style: style,
          availableWidth: rawWidth,
          textDirection: Directionality.of(context),
          maxLines: maxLines,
          minFontSize: minFontSize,
        );
        return Text(
          text,
          textAlign: TextAlign.center,
          maxLines: maxLines,
          overflow: fit.didOverflow ? TextOverflow.ellipsis : TextOverflow.clip,
          style: style.copyWith(fontSize: fit.fontSize),
        );
      },
    );
  }
}

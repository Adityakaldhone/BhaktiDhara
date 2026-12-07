import 'package:flutter/widgets.dart';
// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

/// Renders a YouTube embed `<iframe>` using static JS interop (`package:web`)
/// and the live browser origin so `dart2js` release builds actually assign
/// `src`/`style` and avoid YouTube origin mismatches (`Error 153`).
Widget buildYoutubeWebIframe({
  required String videoId,
  bool autoplay = true,
  bool showFullscreen = true,
  bool enableJsApi = false,
}) {
  final pageOrigin = Uri.base.origin;
  final originParam = pageOrigin.startsWith('http')
      ? '&origin=${Uri.encodeQueryComponent(pageOrigin)}'
      : '';

  return HtmlElementView.fromTagName(
    key: ValueKey('$videoId-$autoplay'),
    tagName: 'iframe',
    onElementCreated: (Object element) {
      final iframe = element as web.HTMLIFrameElement;
      iframe.src =
          'https://www.youtube.com/embed/$videoId'
          '?autoplay=${autoplay ? 1 : 0}'
          '&playsinline=1&rel=0&controls=1'
          '&fs=${showFullscreen ? 1 : 0}'
          '${enableJsApi ? '&enablejsapi=1' : ''}'
          '$originParam';
      iframe.style
        ..border = 'none'
        ..width = '100%'
        ..height = '100%';
      iframe.allow =
          'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share';
      iframe.referrerPolicy = 'strict-origin-when-cross-origin';
      iframe.allowFullscreen = showFullscreen;
    },
  );
}

import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

// Keep the scene outside the focus and pointer paths, including on touch.
Widget cityScene() => HtmlElementView.fromTagName(
  tagName: 'img',
  hitTestBehavior: PlatformViewHitTestBehavior.transparent,
  onElementCreated: (element) {
    final image = element as web.HTMLImageElement;
    image
      ..alt = ''
      ..draggable = false
      ..src = 'aquila.svg';
    image.style
      ..pointerEvents = 'none'
      ..objectFit = 'fill'
      ..width = '100%'
      ..height = '100%';
  },
);

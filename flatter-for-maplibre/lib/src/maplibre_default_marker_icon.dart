import 'dart:convert';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

class MapLibreDefaultMarkerIcon implements MarkerIconInterface {
  const MapLibreDefaultMarkerIcon();

  // Android AbstractDefaultIcon.createMarkerPath at 48 dp, white 1 dp outline.
  static final _bitmap = BitmapIcon(
    bitmap: base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAABHNCSVQICAgIfAhkiAAAAAFzUkdCAK7OHOkAAAP/SURBVGiB7ZlPaJt1GMe/T1KyFNMy5qoUnR0e1v0RBqIUhjqd7mBxzoHdaRd76YSCIAU3aKEUPPWUIkWIRXopg+AfnGAP66EeJp2zByMd0pFiTVqzvEnevolNmrzJ10OMTm2bX5Lfm1z8wHP7vb/f53kenjf5JQIHIPkygKcAdANwA7ABbABYF5FvdZ7VpmsjkheQzQ7C47mAYHATIh1YX/dgZaUdp05l0dOTB2Axn38MxeKX8Ho/EZFbus5vRPwlWlaIc3P3efky6fGQwN7h85FXrpA3b67Ssr4j+Xzr5GOxad6+HWNf3/7Se8W5c+SdO1GmUuPNl08mFzk6atUl/u/w+xM0zc+aJx8OBzk0lNMiX4mJiTTDYb/z8hsbn/Pq1d+1yldifDxFw/jIOflI5H2OjWUcka/E1NQDkgPOJEA6J16Jw4fJbDat6uRSlk+lpnD9ul139qoYBhAIlFgofKBtT5JCy7LocjnfgUoXUqmIiptqB/px9y5RKjVWCVUMA4jFvCT7qi1VSyAeH8DsbKcON2VmZh6Bbb9RbZlqB17AykrjUrUQCnmRTr9SbZlaAl7vo9jc1KGlTjQKuFxPVFumlkBbmxfRqA4tdSIRQKSj2jLVDnh1ONWECODxtFdbppZAMvkAnc2dYRw8CGxt/VZtmeoQm+jtbVyqFo4fB1wuTQm43fM4eVKHljrHjgFdXV9p2Yvk61xc3GrKp3Al7t0zVW5rSh0QkW/Q1RWHz6elIFU5ehQAwiLyvbY9GY9PcHJS7yVmr5id3WY6/a42+b+SiER+odfrrPyRI2Qo9IN2eZRn4S3OzMQcTSAY3CD5qiMJoHwv+JFnzjgj399fYiq16Jg8yl14lqurKUcSiMUskk/X4qN8I6sgIss4dOgWBgf13s5GRnI4cGBORMJa990Nkj7u7Oxoq7zbTZZKxXpcau4Ayl3IwLY/xOTkdj3P/4dAII18/j0te9UCMxmT3d2NVf/ECdI0f226PADQtt/m/HxjA720lHT0tVk1iWRymWfP1id/8WKJicRCy+RRHuhnuLZW3xe9RCJD8slGzq9riB9GRH5CR8fXGBqq7S1y7VoBIp+KiNLvP45C0kPbtpUr395OFgp5HWc33AGUu5BHLjcKvz+r9EAgkEGxOKzjbK3Qsgz29Oxf/dOnyWRyrdWuu0LbfpMLC+a+CSwvmyRfbLXrntAwlnj+/O7yAwMlGsZ8qx33hWQvI5Hd/zszzW2Sj+s8T8sQP4yI/AyP5wsMD//ztTo2VkCx+LGIxHSfqR2SwlLp78p3dpK5XK7VXjVByxrh9PQ2AfLGjQyz2Xda7VQzNM0YL10i4/H7rXapCxYKr/05uM+12uV/nOIPMpQY0IZfd/QAAAAASUVORK5CYII=',
    ),
    anchor: const Offset(.5, 1),
    size: const Size(48, 48),
  );

  @override
  Offset get anchor => _bitmap.anchor;
  @override
  Offset get infoAnchor => const Offset(.5, 0);
  @override
  double get iconSize => 48;
  @override
  double get scale => 1;
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => _bitmap;
}

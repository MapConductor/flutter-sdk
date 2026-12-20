import 'dart:async';
import 'package:flutter/widgets.dart' as fw;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// Draws the running marker animations of [store] in screen space, so that a
/// Drop falls from the top of the view also when the map is tilted or
/// rotated (android-sdk-compose's `MarkerAnimationLayer`). Lay it over the
/// native map; it takes no taps.
class MarkerAnimationLayer extends fw.StatelessWidget {
  const MarkerAnimationLayer({
    super.key,
    required this.store,
    required this.project,
  });

  final MarkerAnimationStore store;
  final Future<Offset> Function(GeoPointInterface) project;

  @override
  fw.Widget build(fw.BuildContext context) => fw.IgnorePointer(
        child: fw.ClipRect(
          child: fw.ListenableBuilder(
            listenable: store,
            builder: (context, _) => fw.Stack(
              fit: fw.StackFit.expand,
              children: [
                for (final entry in store.entries)
                  _AnimatedMarkerImage(
                    key: fw.ObjectKey(entry),
                    entry: entry,
                    project: project,
                    onFinished: entry.onFinished,
                  ),
              ],
            ),
          ),
        ),
      );
}

class _AnimatedMarkerImage extends fw.StatefulWidget {
  const _AnimatedMarkerImage({
    required super.key,
    required this.entry,
    required this.project,
    required this.onFinished,
  });
  final MarkerAnimationOverlayEntry entry;
  final Future<Offset> Function(GeoPointInterface) project;
  final void Function() onFinished;
  @override
  fw.State<_AnimatedMarkerImage> createState() => _AnimatedMarkerImageState();
}

class _AnimatedMarkerImageState extends fw.State<_AnimatedMarkerImage>
    with fw.SingleTickerProviderStateMixin {
  late final fw.AnimationController progress;
  Offset? target;
  bool projecting = false;
  @override
  void initState() {
    super.initState();
    progress = fw.AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.entry.durationMillis),
    );
    progress.addListener(_project);
    _project();
  }

  void _project() {
    if (projecting) return;
    projecting = true;
    unawaited(_readPosition());
  }

  Future<void> _readPosition() async {
    try {
      final p = await widget.project(widget.entry.state.position);
      if (!mounted) return;
      if (target != p) setState(() => target = p);
      if (!progress.isAnimating && progress.value == 0) {
        progress.forward().whenCompleteOrCancel(() {
          if (mounted && progress.isCompleted) widget.onFinished();
        });
      }
    } catch (_) {
      if (mounted) widget.onFinished();
    } finally {
      projecting = false;
    }
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  double _bounce(double t) {
    final scaled = t * 1.1226;
    final (x, height) = switch (scaled) {
      < .3535 => (scaled, 0.0),
      < .7408 => (scaled - .54719, .7),
      < .9644 => (scaled - .8526, .9),
      _ => (scaled - 1.0435, .95),
    };
    return 8 * x * x + height;
  }

  @override
  fw.Widget build(fw.BuildContext context) {
    final icon = widget.entry.icon;
    final w = icon.size.width, h = icon.size.height;
    return fw.AnimatedBuilder(
      animation: progress,
      child: fw.Image.memory(
        icon.bitmap,
        width: w,
        height: h,
        fit: fw.BoxFit.fill,
      ),
      builder: (context, child) {
        final p = target;
        if (p == null) return const fw.SizedBox.shrink();
        final t = widget.entry.animation == MarkerAnimation.Drop
            ? progress.value
            : _bounce(progress.value);
        return fw.Positioned(
          left: p.dx - icon.anchor.dx * w,
          top: -h + (p.dy - icon.anchor.dy * h + h) * t,
          width: w,
          height: h,
          child: child!,
        );
      },
    );
  }
}

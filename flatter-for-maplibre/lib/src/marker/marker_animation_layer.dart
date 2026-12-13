import 'dart:async';
import 'package:flutter/widgets.dart' as fw;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

class MarkerAnimationLayer extends fw.ChangeNotifier
    implements MarkerAnimationOverlayHost {
  final _entries = <String, MarkerAnimationOverlayEntry>{};
  @override
  void start(MarkerAnimationOverlayEntry entry) {
    _entries[entry.id] = entry;
    notifyListeners();
  }

  @override
  void cancel(String id) {
    if (_entries.remove(id) != null) notifyListeners();
  }

  void _finish(MarkerAnimationOverlayEntry entry) {
    if (!identical(_entries[entry.id], entry)) return;
    cancel(entry.id);
    entry.onFinished();
  }

  fw.Widget overlay(Future<Offset> Function(GeoPointInterface) project) =>
      fw.IgnorePointer(
        child: fw.ListenableBuilder(
          listenable: this,
          builder: (context, _) => fw.Stack(
            fit: fw.StackFit.expand,
            children: [
              for (final entry in _entries.values)
                _AnimatedMarkerImage(
                  key: fw.ObjectKey(entry),
                  entry: entry,
                  project: project,
                  onFinished: () => _finish(entry),
                ),
            ],
          ),
        ),
      );
  @override
  void dispose() {
    _entries.clear();
    super.dispose();
  }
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

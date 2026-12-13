import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// spiderfy で開いたメンバーを画面上のどこへ置くかを決める、力学モデルの
/// 配置計算。
///
/// クラスタの周りの等間隔な円から始めて、メンバーどうし・既に出ている他の
/// マーカー（固定の障害物）・クラスタ自身を押しのけ合わせる。同時に中心へ
/// 向かう弱いばねをかけて広がりすぎを抑える。少数なら円、多いと同心の層に
/// 収束する。
///
/// 純粋な計算で、地図にもマーカーにも触らない。座標はクラスタ中心からの
/// 相対 px（Flutter では論理 px）。
///
/// android-sdk の `SpiderfyLayout.kt` と同じ式。
class SpiderfyLayout {
  /// [count] 開くメンバー数、[markerSizePx] マーカーの直径、[marginPx]
  /// マーカー間に空ける余白、[obstacles] 既に描かれているマーカーのクラスタ
  /// 中心からの相対座標。戻り値はクラスタ中心からの相対オフセット（[count] 件）。
  List<Offset> compute({
    required int count,
    required double markerSizePx,
    required double marginPx,
    required List<Offset> obstacles,
  }) {
    final desired = markerSizePx + marginPx;
    // クラスタ中心からの基準距離。脚が見える程度に離し、広がりすぎない程度に近く。
    final centerClearance =
        (markerSizePx * _CENTER_CLEARANCE_RATIO).round() + marginPx;
    final xs = List<double>.filled(count, 0);
    final ys = List<double>.filled(count, 0);
    for (var i = 0; i < count; i++) {
      // 0 度（右）から等間隔に置く。2 件のときに左右へ並ぶので、
      // ピン型クラスタアイコンの頭を避けられる。
      final angle = 2.0 * math.pi * i / count;
      xs[i] = math.cos(angle) * centerClearance;
      ys[i] = math.sin(angle) * centerClearance;
    }
    for (var iteration = 0; iteration < _MAX_ITERATIONS; iteration++) {
      var maxMove = 0.0;
      for (var i = 0; i < count; i++) {
        var fx = 0.0;
        var fy = 0.0;
        // 開いたメンバーどうしの反発。
        for (var j = 0; j < count; j++) {
          if (i == j) continue;
          final dx = xs[i] - xs[j];
          final dy = ys[i] - ys[j];
          var d = _hypot(dx, dy);
          if (d == 0.0) d = _MIN_DISTANCE;
          if (d < desired) {
            final push = (desired - d) / 2.0;
            fx += dx / d * push;
            fy += dy / d * push;
          }
        }
        // 既に描かれている近くのマーカー（固定の障害物）からの反発。
        for (final obstacle in obstacles) {
          final dx = xs[i] - obstacle.dx;
          final dy = ys[i] - obstacle.dy;
          var d = _hypot(dx, dy);
          if (d == 0.0) d = _MIN_DISTANCE;
          if (d < desired) {
            final push = desired - d;
            fx += dx / d * push;
            fy += dy / d * push;
          }
        }
        var dc = _hypot(xs[i], ys[i]);
        if (dc == 0.0) dc = _MIN_DISTANCE;
        if (dc < centerClearance) {
          // クラスタマーカー自身からの反発。
          final push = centerClearance - dc;
          fx += xs[i] / dc * push;
          fy += ys[i] / dc * push;
        } else {
          // 中心へ向かう弱いばね（離れすぎを防ぐ）。
          final pull = (dc - centerClearance) * _CENTER_SPRING;
          fx -= xs[i] / dc * pull;
          fy -= ys[i] / dc * pull;
        }
        xs[i] += fx * _STEP_RATIO;
        ys[i] += fy * _STEP_RATIO;
        maxMove = math.max(maxMove, math.max(fx.abs(), fy.abs()));
      }
      if (maxMove < _CONVERGENCE_THRESHOLD) break;
    }
    return [for (var i = 0; i < count; i++) Offset(xs[i], ys[i])];
  }

  static double _hypot(double x, double y) => math.sqrt(x * x + y * y);

  static const _MAX_ITERATIONS = 150;
  static const _CONVERGENCE_THRESHOLD = 0.15;
  static const _CENTER_CLEARANCE_RATIO = 1.3;
  static const _CENTER_SPRING = 0.15;
  static const _STEP_RATIO = 0.6;
  static const _MIN_DISTANCE = 0.01;
}

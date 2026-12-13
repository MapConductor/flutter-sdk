class ProjectedPoint {
  const ProjectedPoint(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectedPoint && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);
}

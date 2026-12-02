import 'package:cupertino_ui/cupertino_ui.dart';

/// How far apart the cards of a sideways row are, kept by the row and read
/// by its [ArticleStripPhysics] as it changes.
///
/// A scroll view keeps the physics it was first given for as long as their
/// type stays the same, so a width handed to the physics itself would go
/// stale the first time the window changed (a fold, a turn), and the row
/// would go on resting every old card's width.
class ArticleStripGeometry {
  /// From one card's leading edge to the next's, as the row is laid out.
  double step = 0;
}

/// Brings a sideways row of cards to rest with a card at its leading edge:
/// every step, or at the row's end, where the last card meets the trailing
/// margin.
class ArticleStripPhysics extends ScrollPhysics {
  const ArticleStripPhysics({required this.geometry, super.parent});

  final ArticleStripGeometry geometry;

  @override
  ArticleStripPhysics applyTo(ScrollPhysics? ancestor) =>
      ArticleStripPhysics(geometry: geometry, parent: buildParent(ancestor));

  double _rest(ScrollMetrics position, double velocity) {
    final step = geometry.step;
    var card = position.pixels / step;
    // A flick carries on to the next card in its direction.
    if (velocity < -toleranceFor(position).velocity) {
      card -= 0.5;
    } else if (velocity > toleranceFor(position).velocity) {
      card += 0.5;
    }
    return (card.roundToDouble() * step).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Past either end, the parent springs the row back.
    if (geometry.step <= 0 ||
        position.pixels < position.minScrollExtent ||
        position.pixels > position.maxScrollExtent) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final rest = _rest(position, velocity);
    if ((rest - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      rest,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

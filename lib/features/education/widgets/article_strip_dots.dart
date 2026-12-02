import 'package:cupertino_ui/cupertino_ui.dart';

import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';

/// Where a sideways row of cards is: one dot for each place it rests, the
/// current one larger and in ink. Follows the row as it moves.
class ArticleStripDots extends StatelessWidget {
  const ArticleStripDots({
    super.key,
    required this.scroll,
    required this.laidOut,
    required this.step,
    required this.count,
  });

  final ScrollController scroll;

  /// Fires when the row is laid out at a new width, which moves its offset
  /// without [scroll] saying so.
  final Listenable laidOut;

  /// From one resting place to the next.
  final double step;
  final int count;

  static const _size = 6.0;
  static const _current = 8.0;

  @override
  Widget build(BuildContext context) {
    final ink = KeelColors.tideInk.of(context);
    final rest = KeelColors.hairline.of(context);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: Listenable.merge([scroll, laidOut]),
        builder: (context, _) {
          final at = !scroll.hasClients || step <= 0
              ? 0
              : (scroll.offset / step).round().clamp(0, count - 1);
          return SizedBox(
            height: _current,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: i == at ? _current : _size,
                      height: i == at ? _current : _size,
                      decoration: BoxDecoration(
                        color: i == at ? ink : rest,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

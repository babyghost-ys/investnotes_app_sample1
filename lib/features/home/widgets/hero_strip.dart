import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_native_widgets/flutter_native_widgets.dart';

/// Builds Home's scrolling page, with the key its hero band goes by.
typedef HeroStripBuilder = Widget Function(BuildContext context, Key heroKey);

/// Home's hold on the iPhone Duo's strip: the hero band and the page below
/// it run on under the strip, in place of the bar's blue, and scroll there
/// with the page.
///
/// Where the status clock hangs below the title, at the top of the strip,
/// it follows what lies under it: light on the band, and the system's own
/// choice once the band has scrolled out from under it and the page colour
/// is there.
class HeroStrip extends StatefulWidget {
  const HeroStrip({super.key, required this.enabled, required this.builder});

  /// Whether Home is on screen; otherwise the strip is the bar's again.
  final bool enabled;

  final HeroStripBuilder builder;

  @override
  State<HeroStrip> createState() => _HeroStripState();
}

class _HeroStripState extends State<HeroStrip> {
  final GlobalKey _hero = GlobalKey();
  bool _bandUnderClock = true;

  /// Whether the band still lies under the status clock, [depth] points
  /// down the page. A band scrolled so far that the list has let it go is
  /// no longer under anything.
  bool _measure(double depth) {
    final band = _hero.currentContext?.findRenderObject();
    final page = context.findRenderObject();
    if (band is! RenderBox || page is! RenderBox || !band.hasSize) return false;
    final bottom = band
        .localToGlobal(Offset(0, band.size.height), ancestor: page)
        .dy;
    return bottom >= depth;
  }

  bool _scrolled(Notification notification) {
    final vertical = switch (notification) {
      ScrollNotification(:final metrics) => metrics.axis == Axis.vertical,
      ScrollMetricsNotification(:final metrics) =>
        metrics.axis == Axis.vertical,
      _ => false,
    };
    if (vertical) _read();
    return false;
  }

  void _read() {
    final under = _measure(DuoStripContent.statusClockDepthOf(context) ?? 0);
    if (under != _bandUnderClock) setState(() => _bandUnderClock = under);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The window changed (a fold, a turn) and the clock moved with it: read
    // again once the page is laid out in the new window.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _read();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Where the clock sits beside the title it keeps the bar's style.
    final belowTitle = DuoStripContent.statusClockDepthOf(context) != null;
    return DuoStripContent(
      enabled: widget.enabled,
      brightness: !belowTitle
          ? null
          : _bandUnderClock
          ? Brightness.dark
          : MediaQuery.platformBrightnessOf(context),
      child: NotificationListener<Notification>(
        onNotification: _scrolled,
        child: widget.builder(context, _hero),
      ),
    );
  }
}

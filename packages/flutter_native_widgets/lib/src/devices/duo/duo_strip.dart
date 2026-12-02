import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../navigation/navigator/native_navigator.dart';
import 'duo_layout.dart';

/// What the pages on screen draw under the iPhone Duo's status clock, so
/// the toolbar host can keep the clock legible.
///
/// A scaffold says how bright its page is; a page that draws something of
/// its own under the strip ([DuoStripContent]) says so in its place. The
/// host repaints from this without rebuilding, so a page can change its
/// answer while it builds and the change lands in the same frame.
class DuoStripClaims extends ChangeNotifier {
  final Map<Object, Brightness?> _pages = {};
  final Map<Object, Brightness?> _scaffolds = {};

  /// The status bar style for what lies under the clock; null leaves the
  /// style alone.
  SystemUiOverlayStyle? get overlayStyle {
    final under = _pages.values.lastOrNull ?? _scaffolds.values.lastOrNull;
    return switch (under) {
      Brightness.dark => SystemUiOverlayStyle.light,
      Brightness.light => SystemUiOverlayStyle.dark,
      null => null,
    };
  }

  /// Records that [owner] draws something of [brightness] under the clock:
  /// a scaffold's page colour when [scaffold], a page's own band otherwise.
  void take(Object owner, Brightness? brightness, {bool scaffold = false}) {
    final claims = scaffold ? _scaffolds : _pages;
    if (claims.containsKey(owner) && claims[owner] == brightness) return;
    claims[owner] = brightness;
    notifyListeners();
  }

  /// Forgets [owner].
  void release(Object owner) {
    final had = _pages.containsKey(owner) || _scaffolds.containsKey(owner);
    if (!had) return;
    _pages.remove(owner);
    _scaffolds.remove(owner);
    notifyListeners();
  }
}

/// Hands [DuoStripClaims] to the pages below the toolbar host.
class DuoStripScope extends InheritedWidget {
  const DuoStripScope({super.key, required this.claims, required super.child});

  final DuoStripClaims claims;

  static DuoStripClaims? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DuoStripScope>()?.claims;

  @override
  bool updateShouldNotify(DuoStripScope oldWidget) =>
      claims != oldWidget.claims;
}

/// Tells the system what a page draws under the iPhone Duo's strip, where
/// its body runs under the sides (`NativeScaffold.extendBodyBehindSides`):
/// a band of the page carried on to the window's edge, under the status
/// cluster and the vertical bar, moving with the page as it scrolls. The
/// page keeps its content clear of the strip with [MediaQuery.padding], as
/// it does for the camera housing of a phone on its side.
///
/// [brightness] is the brightness of what lies under the status clock now,
/// so the clock stays legible: change it as the page scrolls. Null leaves
/// the style to the page's scaffold, as does [enabled] false, and another
/// page pushed over this one.
class DuoStripContent extends StatefulWidget {
  const DuoStripContent({
    super.key,
    this.enabled = true,
    this.brightness,
    required this.child,
  }) : _scaffold = false;

  /// A scaffold's own answer: the brightness of its page colour, which a
  /// page's [DuoStripContent] replaces.
  const DuoStripContent.scaffold({
    super.key,
    this.enabled = true,
    this.brightness,
    required this.child,
  }) : _scaffold = true;

  final bool _scaffold;

  final bool enabled;
  final Brightness? brightness;
  final Widget child;

  /// How far below the title band the middle of the status clock sits,
  /// where the clock hangs below the band: a page that draws the strip sets
  /// [brightness] from what it draws at that depth, so the clock stays
  /// legible. Null where the clock sits beside the title, on the bar's own
  /// colour, and so keeps the bar's style whatever the page draws; and
  /// where bars stay horizontal.
  ///
  /// A page edge crossing the cluster leaves part of it on each colour, and
  /// the system sets one style for all of it; the clock decides, as the
  /// part that is read.
  ///
  /// The system reports no frame for the cluster, so this follows what was
  /// measured on the iPhone Duo (iOS 27.2 simulator). On the folded cover
  /// the camera heads the strip, inside the title band, and the cluster
  /// hangs below it: the clock from 4 to 17 points under the band, the
  /// signal glyph down to 70. On the inner display, on its side, nothing
  /// heads the strip: the clock sits in the band.
  static double? statusClockDepthOf(BuildContext context) {
    if (DuoPoseScope.of(context) == null) return null;
    final size = MediaQuery.sizeOf(context);
    return size.height > size.width ? _coverClockDepth : null;
  }

  static const double _coverClockDepth = 11;

  @override
  State<DuoStripContent> createState() => _DuoStripContentState();
}

class _DuoStripContentState extends State<DuoStripContent> {
  DuoStripClaims? _claims;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final claims = DuoStripScope.maybeOf(context);
    if (!identical(claims, _claims)) {
      _claims?.release(this);
      _claims = claims;
    }
    // The route changes as pages come and go above this one.
    _sync(ModalRoute.of(context));
  }

  @override
  void didUpdateWidget(DuoStripContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(ModalRoute.of(context));
  }

  void _sync(Route<dynamic>? route) {
    if (widget.enabled && !hasNativePageAbove(route)) {
      _claims?.take(this, widget.brightness, scaffold: widget._scaffold);
    } else {
      _claims?.release(this);
    }
  }

  @override
  void dispose() {
    _claims?.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Keeps [child] out of the iPhone Duo strip, for a page under a scaffold
/// whose body runs under the sides but which draws nothing of its own
/// there: the strip shows the scaffold's page colour. Does nothing where
/// bars stay horizontal.
///
/// Always the same widgets, whatever the pose, so a page keeps its state as
/// the Duo folds and unfolds.
class DuoStripInset extends StatelessWidget {
  const DuoStripInset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pose = DuoPoseScope.of(context);
    final mq = MediaQuery.of(context);
    final left = pose != null && pose.onLeft ? mq.padding.left : 0.0;
    final right = pose != null && !pose.onLeft ? mq.padding.right : 0.0;
    return Padding(
      padding: EdgeInsets.only(left: left, right: right),
      child: MediaQuery(
        data: mq.copyWith(
          padding: mq.padding.copyWith(
            left: mq.padding.left - left,
            right: mq.padding.right - right,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Sets the status bar style for what lies under the Duo's status clock,
/// over every page below the toolbar host. The system reads the style from
/// the top of the window, where a page under the title band has no say.
class DuoStripStatusStyle extends SingleChildRenderObjectWidget {
  const DuoStripStatusStyle({super.key, required this.claims, super.child});

  final DuoStripClaims claims;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDuoStripStatusStyle(claims);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderDuoStripStatusStyle).claims = claims;
  }
}

class _RenderDuoStripStatusStyle extends RenderProxyBox {
  _RenderDuoStripStatusStyle(this._claims);

  DuoStripClaims _claims;
  set claims(DuoStripClaims value) {
    if (identical(value, _claims)) return;
    if (attached) _claims.removeListener(markNeedsPaint);
    _claims = value;
    if (attached) _claims.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _claims.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _claims.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final style = _claims.overlayStyle;
    if (style == null) {
      super.paint(context, offset);
      return;
    }
    context.pushLayer(
      AnnotatedRegionLayer<SystemUiOverlayStyle>(
        style,
        size: size,
        offset: offset,
      ),
      super.paint,
      offset,
    );
  }
}

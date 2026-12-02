import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../navigation/navigator/native_navigator.dart';
import 'duo_layout.dart';

/// Which pages draw the iPhone Duo strip themselves, below the title band.
///
/// The toolbar host fills the strip with the app's bar colour unless a page
/// on screen has taken it ([DuoStripContent]). The host repaints from this
/// without rebuilding, so a page can take or hand back the strip while it
/// builds and the change lands in the same frame.
class DuoStripClaims extends ChangeNotifier {
  final Map<Object, Brightness?> _claims = {};

  /// Whether a page draws the strip.
  bool get claimed => _claims.isNotEmpty;

  /// The status bar style the page drawing the strip asks for, as the
  /// brightness of what it draws there; null leaves the style alone.
  SystemUiOverlayStyle? get overlayStyle => switch (_claims.values.lastOrNull) {
    Brightness.dark => SystemUiOverlayStyle.light,
    Brightness.light => SystemUiOverlayStyle.dark,
    null => null,
  };

  /// Takes the strip for [owner], drawing something of [brightness] there.
  void take(Object owner, Brightness? brightness) {
    if (_claims.containsKey(owner) && _claims[owner] == brightness) return;
    _claims[owner] = brightness;
    notifyListeners();
  }

  /// Hands the strip back.
  void release(Object owner) {
    if (!_claims.containsKey(owner)) return;
    _claims.remove(owner);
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

/// Lets a page draw the iPhone Duo strip itself, below the title band, in
/// place of the app's bar colour: a band of the page runs on to the window's
/// edge, under the status cluster and the vertical bar, and moves with the
/// page as it scrolls.
///
/// The page's scaffold must run its body under the sides
/// (`NativeScaffold.extendBodyBehindSides`); the page keeps its content
/// clear of the strip with [MediaQuery.padding], as it does for the camera
/// housing of a phone on its side.
///
/// The strip returns to the bar colour while [enabled] is false, and while
/// another page is pushed over this one. [brightness] is the brightness of
/// what lies under the status cluster now, so the clock stays legible:
/// change it as the page scrolls. Null leaves the status bar style alone.
class DuoStripContent extends StatefulWidget {
  const DuoStripContent({
    super.key,
    this.enabled = true,
    this.brightness,
    required this.child,
  });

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
      _claims?.take(this, widget.brightness);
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
/// whose body runs under the sides but which leaves the strip to the bar
/// colour. Does nothing where bars stay horizontal.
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

/// The strip below the title band: the bar's colour or gradient, or, while a
/// page draws the strip, nothing but the bar's shadow across its top, so the
/// bar's lower edge reads the same over the strip as over the page.
class DuoStripFill extends LeafRenderObjectWidget {
  const DuoStripFill({
    super.key,
    required this.claims,
    required this.color,
    required this.gradient,
    required this.shadow,
  });

  final DuoStripClaims claims;
  final Color color;
  final Gradient? gradient;
  final bool shadow;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDuoStripFill(claims, color, gradient, shadow);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderDuoStripFill)
      ..claims = claims
      ..color = color
      ..gradient = gradient
      ..shadow = shadow;
  }
}

class _RenderDuoStripFill extends RenderBox {
  _RenderDuoStripFill(this._claims, this._color, this._gradient, this._shadow);

  /// The fade UIKit draws below a bar with a shadow: six points, from a
  /// tenth of black to clear (see `NativeBarAppearance.shadowImage`).
  static const double _shadowHeight = 6;
  static const Color _shadowColor = Color(0x1A000000);

  DuoStripClaims _claims;
  set claims(DuoStripClaims value) {
    if (identical(value, _claims)) return;
    if (attached) _claims.removeListener(markNeedsPaint);
    _claims = value;
    if (attached) _claims.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  Gradient? _gradient;
  set gradient(Gradient? value) {
    if (value == _gradient) return;
    _gradient = value;
    markNeedsPaint();
  }

  bool _shadow;
  set shadow(bool value) {
    if (value == _shadow) return;
    _shadow = value;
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
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final rect = offset & size;
    if (!_claims.claimed) {
      final gradient = _gradient;
      context.canvas.drawRect(
        rect,
        Paint()
          ..color = _color
          ..shader = gradient?.createShader(rect),
      );
      return;
    }
    if (!_shadow) return;
    final fade = Rect.fromLTWH(rect.left, rect.top, rect.width, _shadowHeight);
    context.canvas.drawRect(
      fade,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_shadowColor, Color(0x00000000)],
        ).createShader(fade),
    );
  }
}

/// Sets the status bar style the page drawing the strip asks for, over
/// every page below the toolbar host. The system reads the style from the
/// top of the window, where a page under the title band has no say.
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

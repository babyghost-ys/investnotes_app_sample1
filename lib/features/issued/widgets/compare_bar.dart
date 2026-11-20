import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:keel_localisation/keel_localisation.dart';

import 'package:investnotes_app_sample1/core/l10n/generated/locales.dart';
import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';
import 'package:investnotes_app_sample1/core/widgets/round_icon_button.dart';

/// The tray that rises at the foot of the list once a note is ticked: how
/// many are ticked and the way into their comparison, which opens from two,
/// with a control to untick them all. Sinks away again when none are left.
///
/// The caller places it just above whatever lies along the bottom of the
/// list: the tab bar on an iPhone, only the home indicator on an iPhone Duo,
/// whose tab bar stands in the vertical bar at the side.
class CompareBar extends StatefulWidget implements LocalisationConsumer {
  const CompareBar({
    super.key,
    required this.count,
    required this.onCompare,
    required this.onClear,
  });

  final int count;
  final VoidCallback onCompare;
  final VoidCallback onClear;

  /// The tray's height, for the room the list keeps below its last row.
  static const height = 60.0;

  @override
  List<String> get namespaces => const [Locales.issued];

  @override
  State<CompareBar> createState() => _CompareBarState();
}

class _CompareBarState extends State<CompareBar> {
  /// The count last shown, kept while the tray sinks away.
  late int _shown = widget.count;

  @override
  void didUpdateWidget(CompareBar old) {
    super.didUpdateWidget(old);
    if (widget.count > 0) _shown = widget.count;
  }

  @override
  Widget build(BuildContext context) => LocalisedBuilder(
    consumer: widget,
    builder: (context, locale) => _build(context, locale[0] as IssuedLocale),
  );

  Widget _build(BuildContext context, IssuedLocale issued) {
    final up = widget.count > 0;
    final ready = widget.count >= 2;
    final count = _shown;
    return IgnorePointer(
      ignoring: !up,
      child: AnimatedSlide(
        offset: up ? Offset.zero : const Offset(0, 0.6),
        duration: const Duration(milliseconds: 280),
        curve: up ? Curves.easeOutCubic : Curves.easeInCubic,
        child: AnimatedOpacity(
          opacity: up ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          child: Container(
            height: CompareBar.height,
            decoration: ShapeDecoration(
              color: KeelColors.raised.of(context),
              shape: StadiumBorder(
                side: BorderSide(color: KeelColors.hairline.of(context)),
              ),
              shadows: const [
                BoxShadow(
                  color: Color(0x290B1C3A),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                RoundIconButton(
                  icon: CupertinoIcons.xmark,
                  label: issued.semantics.compareClear,
                  foreground: KeelColors.muted.of(context),
                  background: KeelColors.mist.of(context),
                  iconSize: 15,
                  onPressed: widget.onClear,
                ),
                Expanded(
                  child: Semantics(
                    button: true,
                    enabled: ready,
                    label: ready
                        ? issued.semantics.compareNotes(count: count)
                        : issued.semantics.compareNeedsMore,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (!ready) {
                          HapticFeedback.lightImpact();
                          return;
                        }
                        HapticFeedback.selectionClick();
                        widget.onCompare();
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, right: 20),
                        child: _label(context, issued, count, ready),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(
    BuildContext context,
    IssuedLocale issued,
    int count,
    bool ready,
  ) {
    final azure = KeelColors.azure.of(context);
    final muted = KeelColors.muted.of(context);
    return Row(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            CupertinoIcons.arrow_right_arrow_left,
            key: ValueKey(ready),
            size: 19,
            color: ready ? azure : muted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.35),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            child: Text(
              count == 1
                  ? issued.labels.compareOne
                  : issued.labels.compareMany(count: count),
              key: ValueKey(count),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ready ? KeelColors.ink.of(context) : muted,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: ready ? 1 : 0.35,
          child: Icon(CupertinoIcons.chevron_right, size: 17, color: muted),
        ),
      ],
    );
  }
}

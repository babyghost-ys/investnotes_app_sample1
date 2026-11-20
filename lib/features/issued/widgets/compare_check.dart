import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'package:investnotes_app_sample1/core/theme/keel_colors.dart';

/// The circle at the start of a row that ticks its note to compare. Empty
/// and white until ticked, then filled with the accent and a tick. Fades
/// while every tick is used, unless it holds one of them.
class CompareCheck extends StatelessWidget {
  const CompareCheck({
    super.key,
    required this.checked,
    required this.label,
    required this.onChanged,
  });

  final bool checked;

  /// Its accessible name: what ticking it does.
  final String label;

  /// Null while no more notes can be ticked.
  final VoidCallback? onChanged;

  static const _size = 24.0;

  /// The band it takes at the start of the row.
  static const width = 40.0;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final azure = KeelColors.azure.of(context);
    return Semantics(
      checked: checked,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        // The whole height of the row, in a band of its own beside the part
        // that opens the note.
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onChanged!();
              }
            : null,
        child: SizedBox(
          width: width,
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: enabled || checked ? 1 : 0.35,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: checked ? azure : KeelColors.raised.of(context),
                  border: Border.all(
                    color: checked
                        ? azure
                        : KeelColors.muted.of(context).withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  scale: checked ? 1 : 0.4,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 140),
                    opacity: checked ? 1 : 0,
                    child: const Icon(
                      CupertinoIcons.checkmark_alt,
                      size: 16,
                      color: CupertinoColors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:cupertino_ui/cupertino_ui.dart';

/// Keeps an open item's place (where it was scrolled, which part of it was
/// showing) while the item moves between the pane beside its list and a
/// page of its own, as an iPhone Duo folds and unfolds.
///
/// The pane and the page are different parts of the widget tree, and the
/// page appears a few frames after the pane has gone, so neither can hand
/// its state to the other directly. Both wrap the item in this widget with
/// the same [id]; what the item saves in [PageStorage] (a scroll view with a
/// [PageStorageKey] does so on its own) is then found again by the other.
///
/// The place is kept until [forget]: when the person closes the item, or
/// opens another in its stead.
class DetailStorage extends StatelessWidget {
  const DetailStorage({super.key, required this.id, required this.child});

  /// Names the item: the same in the pane and on the page. Null keeps
  /// nothing, and [child] uses whatever storage is above.
  final Key? id;

  final Widget child;

  static final _buckets = <Key, PageStorageBucket>{};

  /// Drops what the item named [id] saved, so it next opens afresh.
  static void forget(Key? id) => _buckets.remove(id);

  @override
  Widget build(BuildContext context) {
    final id = this.id;
    if (id == null) return child;
    return PageStorage(
      bucket: _buckets.putIfAbsent(id, PageStorageBucket.new),
      child: child,
    );
  }
}

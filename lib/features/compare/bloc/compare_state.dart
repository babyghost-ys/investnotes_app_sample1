part of 'compare_bloc.dart';

final class CompareState extends Equatable implements Loadable {
  const CompareState({
    required this.ids,
    this.products = const {},
    this.phase = LoadingPhase.loading,
  });

  /// The notes compared, one column each, in order.
  final List<String> ids;

  /// The terms that have arrived, by id. Kept for notes taken out, so one
  /// ticked again shows at once.
  final Map<String, Product> products;

  @override
  final LoadingPhase phase;

  /// Each column's note, or null while it is still on its way.
  List<Product?> get columns => [for (final id in ids) products[id]];

  CompareState copyWith({
    List<String>? ids,
    Map<String, Product>? products,
    LoadingPhase? phase,
  }) => CompareState(
    ids: ids ?? this.ids,
    products: products ?? this.products,
    phase: phase ?? this.phase,
  );

  @override
  List<Object?> get props => [ids, products, phase];
}

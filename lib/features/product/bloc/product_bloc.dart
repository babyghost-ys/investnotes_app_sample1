import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import 'package:investnotes_app_sample1/domain/models/product_section.dart';

part 'product_event.dart';
part 'product_state.dart';

/// Which part of a note's page is showing.
class ProductBloc extends Bloc<ProductEvent, ProductState> {
  /// Starts on [section]: the one a note was left on when it moves between
  /// the pane beside its list and its own page.
  ProductBloc({ProductSection section = ProductSection.overview})
    : super(ProductState(section: section)) {
    on<ProductSectionSelected>(
      (event, emit) => emit(ProductState(section: event.section)),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';

/// Le categorie, nell'ordine in cui sono nate.
final categoriesProvider = FutureProvider<List<CategoryItem>>(
  (ref) => ref.watch(engineProvider).categories(),
);

/// Quali canti mostra l'elenco.
@immutable
class SongGroup {
  const SongGroup.category(int this.category) : isSetlist = false;

  const SongGroup._({this.isSetlist = false}) : category = null;

  static const all = SongGroup._();

  /// La scaletta al posto dell'elenco, dove non c'è posto per tutti e due.
  static const setlist = SongGroup._(isSetlist: true);

  final int? category;
  final bool isSetlist;

  @override
  bool operator ==(Object other) =>
      other is SongGroup &&
      other.category == category &&
      other.isSetlist == isSetlist;

  @override
  int get hashCode => Object.hash(category, isSetlist);
}

final songGroupProvider = NotifierProvider<SongGroups, SongGroup>(
  SongGroups.new,
);

class SongGroups extends Notifier<SongGroup> {
  @override
  SongGroup build() => SongGroup.all;

  void show(SongGroup group) => state = group;
}

/// La categoria aperta. `null` se si vedono tutti i canti.
final openCategoryProvider = Provider<CategoryItem?>((ref) {
  final id = ref.watch(songGroupProvider.select((g) => g.category));
  if (id == null) return null;
  final all = ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
  return all.where((c) => c.id == id).firstOrNull;
});

/// Cosa chiede la finestra delle categorie.
sealed class CategoryRequest {
  const CategoryRequest();
}

/// Il nome di una categoria nuova, o di una che c'è già.
class NamingCategory extends CategoryRequest {
  const NamingCategory([this.category]);

  final CategoryItem? category;
}

/// Quali canti ci vanno dentro.
class FillingCategory extends CategoryRequest {
  const FillingCategory(this.id);

  final int id;
}

final categoryRequestProvider =
    NotifierProvider<CategoryRequests, CategoryRequest?>(CategoryRequests.new);

class CategoryRequests extends Notifier<CategoryRequest?> {
  @override
  CategoryRequest? build() => null;

  void open(CategoryRequest request) => state = request;

  void close() => state = null;
}

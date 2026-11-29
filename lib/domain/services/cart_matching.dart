import '../entities/food.dart';
import '../entities/shopping_list.dart';
import 'ingredient_matcher.dart';
import 'store_totals.dart';

/// Artículo de la lista al que corresponde un alimento escaneado en el modo
/// carrito, por orden de preferencia:
///
/// 1. Ya está en el carrito (comprado) con ese alimento → se suman unidades.
/// 2. Pendiente vinculado a ese alimento.
/// 3. Pendiente **sin vincular** cuyo texto coincide por tokens con el nombre
///    del alimento ("Leche" ↔ "Leche entera"), con la misma normalización que
///    las recetas (tildes, plurales, sinónimos).
///
/// Con [tienda], lo ya comprado en OTRA tienda no cuenta como «en el
/// carrito»: cada tienda lleva su propia compra (y su propio total).
///
/// Devuelve null si el alimento no está en la lista.
ShoppingItem? findItemForFood(
  List<ShoppingItem> items,
  Food food, {
  String? tienda,
}) {
  for (final i in items) {
    if (i.comprado &&
        i.alimentoId != null &&
        i.alimentoId == food.id &&
        !boughtElsewhere(i, tienda)) {
      return i;
    }
  }
  for (final i in items) {
    if (!i.comprado && i.alimentoId != null && i.alimentoId == food.id) {
      return i;
    }
  }
  final foodTokens = keyTokens(food.nombre);
  for (final i in items) {
    if (!i.comprado &&
        i.alimentoId == null &&
        tokensMatch(keyTokens(i.texto), foodTokens)) {
      return i;
    }
  }
  return null;
}

/// El artículo está en el carrito con una compra de una tienda distinta de
/// [tienda] (false si no se indica tienda).
bool boughtElsewhere(ShoppingItem i, String? tienda) =>
    tienda != null &&
    i.enCarrito &&
    i.tiendaCompra != null &&
    !sameStore(i.tiendaCompra!, tienda);

import '../entities/shopping_list.dart';

/// Misma tienda (sin distinguir mayúsculas ni espacios de los extremos).
bool sameStore(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

/// Lo pagado en una tienda dentro de una lista: su "ticket".
class StoreTotal {
  final String tienda;
  final int totalCent;

  /// Unidades compradas (2 leches cuentan 2).
  final int articulos;

  const StoreTotal({
    required this.tienda,
    required this.totalCent,
    required this.articulos,
  });

  @override
  bool operator ==(Object other) =>
      other is StoreTotal &&
      other.tienda == tienda &&
      other.totalCent == totalCent &&
      other.articulos == articulos;

  @override
  int get hashCode => Object.hash(tienda, totalCent, articulos);

  @override
  String toString() => 'StoreTotal($tienda, $totalCent, $articulos)';
}

/// Totales por tienda de lo que ya está en el carrito (artículos con compra
/// registrada), en el orden en que se compró en cada tienda.
List<StoreTotal> totalsByStore(List<ShoppingItem> items) {
  final orden = <String>[];
  final total = <String, int>{};
  final unidades = <String, int>{};
  final nombre = <String, String>{};
  final enCarrito =
      items.where((i) => i.enCarrito && i.tiendaCompra != null).toList()
        ..sort((a, b) => a.compraId!.compareTo(b.compraId!));
  for (final i in enCarrito) {
    final key = i.tiendaCompra!.trim().toLowerCase();
    if (!total.containsKey(key)) {
      orden.add(key);
      nombre[key] = i.tiendaCompra!;
      total[key] = 0;
      unidades[key] = 0;
    }
    total[key] = total[key]! + (i.subtotalCent ?? 0);
    unidades[key] = unidades[key]! + i.unidades;
  }
  return [
    for (final k in orden)
      StoreTotal(
        tienda: nombre[k]!,
        totalCent: total[k]!,
        articulos: unidades[k]!,
      ),
  ];
}

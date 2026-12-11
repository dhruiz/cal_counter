/// Cantidades de la lista de compra: los ingredientes que se repiten en una
/// receta se suman en un solo artículo, y las medidas de cocina (tazas,
/// cucharadas...) pasan a las que se compran (ml, g).
library;

import 'ingredient_matcher.dart';
import 'ingredient_text.dart';
import 'quantity_parser.dart';

/// Medidas de cocina → unidad que se compra, con valores de referencia
/// aproximados. Las que no están (dientes, pizcas, latas, hojas...) se dejan
/// tal cual. Las claves son las de [parseQuantity] (singular, sin tildes).
const Map<String, (String, double)> kMedidasDeCocina = {
  'taza': ('ml', 250),
  'vaso': ('ml', 250),
  'cucharada': ('ml', 15),
  'cucharadita': ('ml', 5),
  'galon': ('ml', 3785),
  'onza': ('g', 28.35),
  'oz': ('g', 28.35),
  'libra': ('g', 453.6),
  'lb': ('g', 453.6),
  'lbs': ('g', 453.6),
};

/// [cantidad] de [unidad] en la unidad que se compra: "3 taza" → 750 ml,
/// "2 libra" → 907,2 g; las demás no cambian ("2 diente").
({double cantidad, String unidad}) medidaComercial(
  double cantidad,
  String unidad,
) {
  final m = kMedidasDeCocina[unidad];
  if (m == null) return (cantidad: cantidad, unidad: unidad);
  return (cantidad: cantidad * m.$2, unidad: m.$1);
}

bool _esMetrica(String unidad) => unidad == 'g' || unidad == 'ml';

/// Nota de la receta al final del nombre: "para la masa", "para el sofrito",
/// "para freír", "para decorar". Con un nombre ("para arepas") es parte del
/// producto.
final RegExp _paraUnaParte = RegExp(
  r'\s+para\s+(?:(?:el|la|los|las)\s|[a-záéíóúñ]+(?:ar|er|ir|ír)\b).*$',
  caseSensitive: false,
);

/// Nombre del artículo de la lista para una línea escrita a mano, sin las
/// notas de la receta: "Aceite de girasol, para el sofrito" → "Aceite de
/// girasol"; "Cebolla para la masa" → "Cebolla"; "Aceite para freír" →
/// "Aceite".
String shoppingItemName(String nombre) {
  var n = nombre;
  final coma = n.indexOf(',');
  if (coma > 0) n = n.substring(0, coma);
  n = n.replaceFirst(_paraUnaParte, '').trim();
  return n.isEmpty ? nombre.trim() : n;
}

/// Clave para reconocer el mismo ingrediente: sin tildes, mayúsculas ni
/// plurales ("Huevos" = "huevo").
String shoppingItemKey(String nombre) => normalizeText(
  nombre,
).split(' ').where((w) => w.isNotEmpty).map(singularize).join(' ');

/// Una cantidad de la lista: la suma de lo que piden las recetas, por unidad
/// ("1,25 L", "750 g + 3 dientes"). Las medidas de cocina se guardan ya en
/// ml o g ([medidaComercial]).
class ShoppingQuantity {
  /// Unidad → cantidad, en el orden en que aparecieron.
  final Map<String, double> partes;

  const ShoppingQuantity([this.partes = const {}]);

  bool get isEmpty => partes.isEmpty;

  /// Suma [cantidad] de [unidad] (pasada antes a la unidad que se compra).
  ShoppingQuantity mas(double cantidad, String unidad) {
    if (cantidad <= 0) return this;
    final m = medidaComercial(cantidad, unidad);
    return ShoppingQuantity({
      ...partes,
      m.unidad: (partes[m.unidad] ?? 0) + m.cantidad,
    });
  }

  ShoppingQuantity sumar(ShoppingQuantity otra) {
    var r = this;
    otra.partes.forEach((u, c) => r = r.mas(c, u));
    return r;
  }

  /// Gramos y mililitros juntos en la unidad del alimento ([unidad], g o
  /// ml): la app los trata como equivalentes (como `gramsForIngredient`).
  ShoppingQuantity enUnidad(String unidad) {
    if (!_esMetrica(unidad)) return this;
    final r = <String, double>{};
    partes.forEach((u, c) {
      final k = _esMetrica(u) ? unidad : u;
      r[k] = (r[k] ?? 0) + c;
    });
    return ShoppingQuantity(r);
  }

  /// La cantidad en g o en ml, si solo hay una de las dos (la cantidad
  /// mínima del artículo).
  ({double cantidad, String unidad})? get metrica {
    final m = partes.entries.where((e) => _esMetrica(e.key)).toList();
    if (m.length != 1) return null;
    return (cantidad: m.single.value, unidad: m.single.key);
  }

  /// La misma cantidad con [cantidad] en lugar de su parte en g o ml (para
  /// recuperar el valor exacto que el texto muestra redondeado).
  ShoppingQuantity conMetrica(double cantidad) {
    final m = metrica;
    if (m == null) return this;
    return ShoppingQuantity({...partes, m.unidad: cantidad});
  }

  /// "1,25 L", "750 g + 3 dientes", "8 unidades".
  String get texto => partes.entries
      .map(
        (e) => _esMetrica(e.key)
            ? humanQuantity(e.value, e.key)
            : quantityText(e.value, e.key),
      )
      .join(' + ');

  /// Lee la cantidad de un artículo de la lista, si es una suma de
  /// cantidades sencillas ("1,25 L", "3 tazas", "750 g + 3 dientes", "4").
  /// Null si lleva algo más ("un paquete grande", "2-3"): un texto escrito a
  /// mano no se reescribe.
  static ShoppingQuantity? leer(String texto) {
    var r = const ShoppingQuantity();
    for (final parte in texto.split('+')) {
      final p = parte.trim();
      if (!_cantidadSencilla.hasMatch(p)) return null;
      // Toda la parte tiene que ser cantidad ("2 bandejas" no lo es).
      if (parseIngredientLine(p).cantidad?.trim() != p) return null;
      final q = parseQuantity(p);
      if (q == null) return null;
      r = r.mas(q.cantidad, q.unidad);
    }
    return r;
  }

  static final RegExp _cantidadSencilla = RegExp(
    r'^(?:\d+(?:[.,]\d+)?|\d+/\d+|\d*[½¼¾⅓⅔⅛])(?:\s+[^\d\s+]+)?$',
  );

  @override
  String toString() => texto;
}

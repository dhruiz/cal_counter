import '../entities/food.dart';
import 'ingredient_text.dart';

/// Unidad con la que se escribe el contenido de una presentación. kg y L se
/// guardan en g y ml (× 1000); [ud] se guarda tal cual, en unidades.
enum ContentInputUnit {
  g('g', ContentUnit.g, 1),
  kg('kg', ContentUnit.g, 1000),
  ml('ml', ContentUnit.ml, 1),
  l('L', ContentUnit.ml, 1000),
  ud('uds.', ContentUnit.ud, 1);

  final String etiqueta;
  final ContentUnit base;
  final double factor;

  const ContentInputUnit(this.etiqueta, this.base, this.factor);

  /// Opciones para un alimento medido en [unidad] (null = aún sin decidir:
  /// todas).
  static List<ContentInputUnit> opcionesPara(FoodUnit? unidad) =>
      switch (unidad) {
        FoodUnit.g => const [g, kg, ud],
        FoodUnit.ml => const [ml, l, ud],
        null => values,
      };

  /// La más natural para mostrar [contenido] guardado en [base] ("1000 g"
  /// se edita como "1 kg").
  static ContentInputUnit paraMostrar(ContentUnit base, double? contenido) {
    final grande = (contenido ?? 0) >= 1000;
    return switch (base) {
      ContentUnit.g => grande ? kg : g,
      ContentUnit.ml => grande ? l : ml,
      ContentUnit.ud => ud,
    };
  }
}

/// Contenido legible: "500 g", "1 kg", "1,5 L", "18 uds.", "1 ud.".
String formatContenido(double contenido, ContentUnit unidad) {
  switch (unidad) {
    case ContentUnit.ud:
      return '${formatQuantity(contenido)} ${contenido == 1 ? 'ud.' : 'uds.'}';
    case ContentUnit.g:
    case ContentUnit.ml:
      return humanQuantity(contenido, unidad.clave);
  }
}

/// Contenido de [p] (de un alimento medido en [alimento]) para mostrar, o
/// null si no se sabe.
String? packageContentText(FoodPackage p, FoodUnit alimento) {
  final c = p.contenido;
  if (c == null || c <= 0) return null;
  return formatContenido(c, p.unidadEfectiva(alimento));
}

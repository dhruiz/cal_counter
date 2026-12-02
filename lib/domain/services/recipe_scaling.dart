/// Escalar una receta guardada (más o menos raciones): cantidades, textos de
/// los ingredientes y peso final multiplicados por el mismo factor. La tabla
/// por 100 g no cambia porque las proporciones son las mismas.
library;

import 'dart:math';

import '../entities/recipe.dart';
import 'ingredient_text.dart';

/// Ingrediente con la cantidad multiplicada por [factor] y su texto acorde
/// (`scaledIngredientText`). [nombreAlimento] es el nombre del alimento
/// vinculado, para rehacer las líneas que generó la app. Una línea sin
/// cantidad ("Sal al gusto") se queda igual.
RecipeIngredient scaleIngredient(
  RecipeIngredient ing,
  double factor, {
  String? nombreAlimento,
}) {
  if (factor == 1) return ing;
  final c = ing.cantidad;
  return RecipeIngredient(
    id: ing.id,
    texto: scaledIngredientText(
      texto: ing.texto,
      factor: factor,
      nombreAlimento: nombreAlimento,
      cantidad: c,
      unidad: ing.unidad,
      nota: ing.nota,
      opcional: ing.opcional,
      marcarSinCantidad: false,
    ),
    alimentoId: ing.alimentoId,
    cantidad: c == null ? null : _redondear(c * factor, 1e6),
    unidad: ing.unidad,
    opcional: ing.opcional,
    nota: ing.nota,
    ignorado: ing.ignorado,
  );
}

/// Receta con todas las cantidades multiplicadas por [factor] (100 → 1
/// raciones = ×0,01): ingredientes, peso final (a 0,1 g) y raciones
/// ([porciones] si se indica; si no, las de la receta × [factor], al menos
/// 1). [nombres] son los nombres de los alimentos vinculados, por id.
Recipe scaleRecipe(
  Recipe receta,
  double factor, {
  Map<int, String> nombres = const {},
  int? porciones,
}) {
  if (!(factor > 0) || factor.isInfinite) {
    throw ArgumentError.value(factor, 'factor', 'debe ser mayor que 0');
  }
  if (factor == 1 && porciones == null) return receta;
  final p = receta.porciones;
  final peso = receta.pesoFinalG;
  return receta.copyWith(
    // copyWith conserva las raciones y el peso que se le pasan como null.
    porciones: porciones ?? (p == null ? null : max(1, (p * factor).round())),
    ingredientes: [
      for (final ing in receta.ingredientes)
        scaleIngredient(
          ing,
          factor,
          nombreAlimento: ing.alimentoId == null
              ? null
              : nombres[ing.alimentoId],
        ),
    ],
    pesoFinalG: peso == null ? null : _redondear(peso * factor, 10),
  );
}

double _redondear(double v, double escala) => (v * escala).round() / escala;

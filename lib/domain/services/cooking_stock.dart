import '../entities/food.dart';
import '../entities/recipe.dart';
import 'nutrition_calculator.dart';

/// Ingrediente de una receta cocinada, con lo que se gasta de su alimento.
class CookingLine {
  /// Posición en la receta.
  final int indice;
  final RecipeIngredient ingrediente;
  final Food alimento;

  /// g o ml del alimento ya escalados, o null si la línea no tiene cantidad
  /// (o es una porción sin peso): entonces no se puede descontar.
  final double? cantidad;

  const CookingLine({
    required this.indice,
    required this.ingrediente,
    required this.alimento,
    required this.cantidad,
  });

  bool get descontable => (cantidad ?? 0) > 0;

  /// Se propone marcado: los opcionales pueden no haberse usado.
  bool get marcadoPorDefecto => descontable && !ingrediente.opcional;
}

/// Lo que se gasta de cada alimento al cocinar [receta] a [factor]: solo los
/// ingredientes vinculados (también los ignorados en el cálculo: la sal se
/// gasta igual). [excluidos] deja fuera el propio alimento de la receta.
List<CookingLine> cookingLines(
  Recipe receta, {
  required Map<int, Food> alimentos,
  required Map<int, List<FoodPortion>> porciones,
  double factor = 1,
  Set<int> excluidos = const {},
}) {
  final out = <CookingLine>[];
  for (var i = 0; i < receta.ingredientes.length; i++) {
    final ing = receta.ingredientes[i];
    final id = ing.alimentoId;
    if (id == null || excluidos.contains(id)) continue;
    final food = alimentos[id];
    if (food == null) continue;
    final g = gramsForIngredient(ing, food, porciones[id] ?? const []);
    out.add(
      CookingLine(
        indice: i,
        ingrediente: ing,
        alimento: food,
        cantidad: g == null ? null : g * factor,
      ),
    );
  }
  return out;
}

/// Lo que sale de la olla al cocinar [receta] a [factor]: su peso final (que
/// se guarda para ×1) o, sin él, la suma de los ingredientes en crudo.
double? cookedDishAmount(
  Recipe receta,
  RecipeNutrition nutricion, {
  double factor = 1,
}) {
  final peso =
      receta.pesoFinalG ??
      (nutricion.pesoIngredientes > 0 ? nutricion.pesoIngredientes : null);
  return peso == null ? null : peso * factor;
}

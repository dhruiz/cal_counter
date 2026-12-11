import '../entities/food.dart';
import '../entities/recipe.dart';
import '../entities/shopping_list.dart';
import '../repositories/food_repository.dart';
import '../repositories/shopping_list_repository.dart';
import '../services/ingredient_matcher.dart';
import '../services/ingredient_text.dart';
import '../services/nutrition_calculator.dart';
import '../services/quantity_parser.dart';
import '../services/shopping_quantity.dart';

/// Resultado de llevar ingredientes a una lista.
class ShoppingAddResult {
  /// Artículos nuevos en la lista.
  final int anadidos;

  /// Artículos que ya estaban y suben su cantidad mínima.
  final int actualizados;

  const ShoppingAddResult({this.anadidos = 0, this.actualizados = 0});

  int get total => anadidos + actualizados;
}

/// Añade ingredientes de una receta a una lista de compra.
///
/// - Las líneas del mismo ingrediente (mismo alimento vinculado o mismo
///   nombre, sin las notas «, para el sofrito» o «(para la masa)») se juntan
///   en un artículo con las cantidades sumadas: «3 tazas de aceite» y «6
///   tazas de aceite» → «Aceite · 2,25 L».
/// - Las cantidades se multiplican por [factor] (la escala de la receta) y
///   las medidas de cocina pasan a las que se compran (`medidaComercial`:
///   1 taza ≈ 250 ml, 1 cucharada ≈ 15 ml...). Las demás (dientes, pizcas,
///   latas...) se suman tal cual: «750 g + 3 dientes».
/// - Lo que se sabe en gramos o mililitros (cantidad del ingrediente
///   vinculado, sus porciones o lo escrito en la línea) se guarda como
///   cantidad mínima.
/// - Un ingrediente vinculado hereda el vínculo (así en el modo carrito
///   coincide exactamente al escanearlo) y se lista con el nombre del
///   alimento.
/// - Si ya está pendiente en la lista (mismo alimento o mismo nombre) no se
///   repite: su cantidad se suma a la que ya tenía (dos recetas con arroz).
///   Si no hay cantidades que sumar, o la que tenía está escrita a mano
///   («un paquete grande»), se deja como estaba.
class AddIngredientsToShoppingList {
  final ShoppingListRepository repository;
  final FoodRepository foods;

  AddIngredientsToShoppingList(this.repository, this.foods);

  Future<ShoppingAddResult> call({
    required int listaId,
    required List<RecipeIngredient> ingredientes,
    double factor = 1,
  }) async {
    final f = factor > 0 ? factor : 1.0;
    final items = await repository.getItems(listaId);
    final pendientes = items.where((i) => !i.comprado).toList();
    final ids = {
      for (final i in ingredientes)
        if (i.alimentoId != null) i.alimentoId!,
      for (final i in pendientes)
        if (i.alimentoId != null) i.alimentoId!,
    };
    final alimentos = await foods.getFoodsByIds(ids);
    final porciones = await foods.getPortionsFor(ids);

    // Las líneas del mismo ingrediente se juntan.
    final grupos = <_Grupo>[];
    for (final ing in ingredientes) {
      final food = ing.alimentoId == null ? null : alimentos[ing.alimentoId];
      final nombre =
          food?.nombre ??
          shoppingItemName(parseIngredientLine(ing.texto).nombre);
      final clave = shoppingItemKey(nombre);
      if (clave.isEmpty) continue;
      final linea = _linea(ing, food, porciones[food?.id] ?? const [], f);
      final grupo = grupos
          .where(
            (g) =>
                (ing.alimentoId != null && g.alimentoId == ing.alimentoId) ||
                g.clave == clave,
          )
          .firstOrNull;
      if (grupo == null) {
        grupos.add(_Grupo(nombre, clave, ing.alimentoId, food)..add(linea));
      } else {
        grupo
          ..alimentoId ??= ing.alimentoId
          ..food ??= food
          ..add(linea);
      }
    }

    var anadidos = 0;
    var actualizados = 0;
    for (final g in grupos) {
      final idx = pendientes.indexWhere(
        (i) =>
            (g.alimentoId != null && i.alimentoId == g.alimentoId) ||
            shoppingItemKey(i.texto) == g.clave,
      );
      if (idx >= 0) {
        final actual = pendientes[idx];
        final unidad =
            g.food?.u ??
            (actual.alimentoId == null
                ? null
                : alimentos[actual.alimentoId]?.u);
        final nueva = g.cantidad(unidad);
        if (nueva.isEmpty) continue;
        final previa = _enLista(actual, unidad);
        if (previa == null) continue;
        var suma = previa.sumar(nueva);
        if (unidad != null) suma = suma.enUnidad(unidad);
        final minima = suma.metrica?.cantidad;
        final nuevo = actual.copyWith(
          cantidad: suma.texto,
          cantidadMinima: minima,
          clearCantidadMinima: minima == null,
          alimentoId: actual.alimentoId ?? g.alimentoId,
        );
        await repository.updateItem(nuevo);
        pendientes[idx] = nuevo;
        actualizados++;
        continue;
      }

      final cantidad = g.cantidad(g.food?.u);
      final item = ShoppingItem(
        listaId: listaId,
        alimentoId: g.alimentoId,
        texto: g.nombre,
        cantidad: g.texto(cantidad),
        cantidadMinima: cantidad.metrica?.cantidad,
      );
      final id = await repository.addItem(item);
      pendientes.add(
        ShoppingItem(
          id: id,
          listaId: listaId,
          alimentoId: item.alimentoId,
          texto: item.texto,
          cantidad: item.cantidad,
          cantidadMinima: item.cantidadMinima,
        ),
      );
      anadidos++;
    }
    return ShoppingAddResult(anadidos: anadidos, actualizados: actualizados);
  }

  /// Lo que ya pide el artículo de la lista; null si su cantidad está escrita
  /// a mano y no se debe reescribir.
  static ShoppingQuantity? _enLista(ShoppingItem item, String? unidad) {
    final texto = (item.cantidad ?? '').trim();
    if (texto.isEmpty) return const ShoppingQuantity();
    var q = ShoppingQuantity.leer(texto);
    if (q == null) return null;
    if (unidad != null) q = q.enUnidad(unidad);
    // El texto va redondeado ("1,1 kg"): la mínima guarda el valor exacto.
    final minima = item.cantidadMinima;
    return minima == null ? q : q.conMetrica(minima);
  }

  /// Lo que pide una línea, escalado: la cantidad (en la medida que se
  /// compra; g/ml en la unidad del alimento vinculado) y cómo se mostraría
  /// si fuera la única línea de su ingrediente.
  static _Linea _linea(
    RecipeIngredient ing,
    Food? food,
    List<FoodPortion> porciones,
    double factor,
  ) {
    if (food != null) {
      final g = gramsForIngredient(ing, food, porciones);
      if (g != null) {
        final v = g * factor;
        return _Linea(v, food.u, humanQuantity(v, food.u));
      }
      final cant = ing.cantidad;
      final unidad = ing.unidad;
      if (cant != null && unidad != null) {
        final m = medidaComercial(cant * factor, canonicalPortionName(unidad));
        if (_metrica(m.unidad)) {
          return _Linea(
            m.cantidad,
            food.u,
            humanQuantity(m.cantidad, m.unidad),
          );
        }
        return _Linea(
          m.cantidad,
          m.unidad,
          quantityText(cant * factor, unidad),
        );
      }
    }
    final parsed = parseIngredientLine(ing.texto);
    final q = parseQuantity(ing.texto);
    if (q == null) return _Linea(null, null, parsed.cantidad);
    final m = medidaComercial(q.cantidad * factor, q.unidad);
    final medible = _metrica(m.unidad);
    final unidad = medible && food != null ? food.u : m.unidad;
    // Tal como está escrita si no cambia nada ("1/2 kg", "1 L", "3",
    // "2-3 dientes"); si no, en la medida de la tienda.
    final igual = factor == 1 && m.unidad == q.unidad;
    final texto = igual && parsed.cantidad != null
        ? parsed.cantidad
        : (medible
              ? humanQuantity(m.cantidad, m.unidad)
              : quantityText(m.cantidad, m.unidad));
    return _Linea(m.cantidad, unidad, texto);
  }

  static bool _metrica(String unidad) => unidad == 'g' || unidad == 'ml';
}

/// Lo que pide una línea de la receta.
class _Linea {
  /// Cantidad escalada en [unidad] (null: la línea no dice cuánto).
  final double? cantidad;
  final String? unidad;

  /// Cómo se muestra si es la única línea del ingrediente.
  final String? texto;

  const _Linea(this.cantidad, this.unidad, this.texto);
}

/// Las líneas de un mismo ingrediente.
class _Grupo {
  final String nombre;
  final String clave;
  int? alimentoId;
  Food? food;
  final List<_Linea> lineas = [];

  _Grupo(this.nombre, this.clave, this.alimentoId, this.food);

  void add(_Linea l) => lineas.add(l);

  /// La suma de las líneas (g y ml en la unidad del alimento, si se sabe).
  ShoppingQuantity cantidad(String? unidad) {
    var q = const ShoppingQuantity();
    for (final l in lineas) {
      if (l.cantidad != null) q = q.mas(l.cantidad!, l.unidad!);
    }
    return unidad == null ? q : q.enUnidad(unidad);
  }

  /// Texto de la cantidad: el de la línea si es una sola; si no, la suma (o
  /// lo que diga alguna línea sin cantidad: "al gusto").
  String? texto(ShoppingQuantity suma) {
    if (lineas.length == 1) return lineas.single.texto;
    if (!suma.isEmpty) return suma.texto;
    return lineas.map((l) => l.texto).nonNulls.firstOrNull;
  }
}

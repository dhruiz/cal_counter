import 'package:equatable/equatable.dart';

import 'food.dart';

/// Clase de movimiento del inventario de casa.
enum InventoryMovementType {
  /// Lo que hay, contado por el usuario. Pone el error a cero.
  recuento('recuento'),

  /// Lo que había al consolidar el historial antiguo (al purgar compras de
  /// hace más de 3 meses). Hace de ancla, pero no es un recuento.
  saldo('saldo'),

  /// Plato hecho en casa (el alimento de una receta): + lo que pesó.
  cocinado('cocinado'),

  /// Ingrediente gastado al cocinar una receta (−).
  receta('receta'),

  /// Lo apuntado en el contador, guardado al vaciar el día (−).
  comida('comida'),

  /// Gastado a mano («Gasté uno») (−).
  gasto('gasto');

  final String clave;

  const InventoryMovementType(this.clave);

  static InventoryMovementType fromClave(String clave) =>
      values.firstWhere((t) => t.clave == clave, orElse: () => gasto);

  /// Fija lo que hay (en vez de sumar o restar).
  bool get esAbsoluto => this == recuento || this == saldo;
}

/// Movimiento del inventario de casa. Las compras y lo comido aún sin vaciar
/// no son movimientos: se leen de sus tablas.
class InventoryMovement extends Equatable {
  final int? id;
  final int alimentoId;

  /// Día al que se imputa (solo fecha).
  final DateTime fecha;

  /// Instante en que se registró.
  final DateTime? creado;
  final InventoryMovementType tipo;

  /// En [unidad]. Absoluta en [InventoryMovementType.esAbsoluto]; si no, con
  /// signo (+ entra, − sale).
  final double cantidad;
  final ContentUnit unidad;

  /// Solo en un recuento: lo que ya había entrado y salido ese día al contar.
  /// El recuento vale `cantidad − previoDia` al empezar el día, así lo
  /// registrado ese mismo día (antes o después) se cuenta una sola vez.
  final double previoDia;
  final int? recetaId;

  /// Une los movimientos de una misma preparación.
  final String? grupo;

  const InventoryMovement({
    this.id,
    required this.alimentoId,
    required this.fecha,
    this.creado,
    required this.tipo,
    required this.cantidad,
    required this.unidad,
    this.previoDia = 0,
    this.recetaId,
    this.grupo,
  });

  @override
  List<Object?> get props => [
    id,
    alimentoId,
    fecha,
    creado,
    tipo,
    cantidad,
    unidad,
    previoDia,
    recetaId,
    grupo,
  ];
}

/// Ajustes del inventario de un alimento. Sin ajustes se sigue y avisa
/// cuando queda poco según lo que se suele comprar.
class InventorySettings extends Equatable {
  final int alimentoId;

  /// false = no se sigue (sal, especias...): no sale en «En casa».
  final bool seguir;

  /// Avisar cuando quede esto o menos (en [unidadMinimo]).
  final double? minimo;
  final ContentUnit? unidadMinimo;

  const InventorySettings({
    required this.alimentoId,
    this.seguir = true,
    this.minimo,
    this.unidadMinimo,
  });

  InventorySettings copyWith({
    bool? seguir,
    double? minimo,
    ContentUnit? unidadMinimo,
    bool clearMinimo = false,
  }) => InventorySettings(
    alimentoId: alimentoId,
    seguir: seguir ?? this.seguir,
    minimo: clearMinimo ? null : (minimo ?? this.minimo),
    unidadMinimo: clearMinimo ? null : (unidadMinimo ?? this.unidadMinimo),
  );

  @override
  List<Object?> get props => [alimentoId, seguir, minimo, unidadMinimo];
}

/// Compra de un alimento, lo justo para el inventario.
class StockPurchase extends Equatable {
  final int? id;
  final DateTime fecha;
  final int presentacionId;
  final int unidades;
  final double? pesoG;

  const StockPurchase({
    this.id,
    required this.fecha,
    required this.presentacionId,
    this.unidades = 1,
    this.pesoG,
  });

  @override
  List<Object?> get props => [id, fecha, presentacionId, unidades, pesoG];
}

/// Lo apuntado en el contador (aún sin vaciar): día y g o ml del alimento.
class StockIntake extends Equatable {
  final DateTime fecha;
  final double cantidad;

  const StockIntake({required this.fecha, required this.cantidad});

  @override
  List<Object?> get props => [fecha, cantidad];
}

/// Todo lo que hace falta para estimar lo que queda de un alimento.
class FoodStockData extends Equatable {
  final Food alimento;

  /// Todas sus presentaciones (también las archivadas: las compras antiguas
  /// pueden ser de ellas).
  final List<FoodPackage> presentaciones;
  final List<FoodPortion> porciones;
  final List<StockPurchase> compras;
  final List<StockIntake> comido;
  final List<InventoryMovement> movimientos;
  final InventorySettings? ajustes;

  /// Es el alimento de una receta (un plato que se cocina en casa).
  final bool esPlato;

  const FoodStockData({
    required this.alimento,
    this.presentaciones = const [],
    this.porciones = const [],
    this.compras = const [],
    this.comido = const [],
    this.movimientos = const [],
    this.ajustes,
    this.esPlato = false,
  });

  int get alimentoId => alimento.id!;

  @override
  List<Object?> get props => [
    alimento,
    presentaciones,
    porciones,
    compras,
    comido,
    movimientos,
    ajustes,
    esPlato,
  ];
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/food.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/services/stock_estimate.dart';
import 'core_providers.dart';

export 'core_providers.dart';

/// Reloj del inventario (en tests se sustituye para fijar «hoy»).
final stockClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Datos de inventario de todo lo que se compra, se cuenta o se cocina. Se
/// actualizan solos con cualquier compra, comida, receta o recuento.
final stockDataProvider = StreamProvider.autoDispose<List<FoodStockData>>(
  (ref) => ref.watch(inventoryRepositoryProvider).watchAll(),
);

/// Lo que se estima que queda de cada alimento (por id).
final stockEstimatesProvider = Provider.autoDispose<Map<int, StockEstimate>>((
  ref,
) {
  final datos = ref.watch(stockDataProvider).valueOrNull ?? const [];
  final hoy = ref.watch(stockClockProvider)();
  return {for (final d in datos) d.alimentoId: estimateStock(d, hoy: hoy)};
});

/// Estimación de un alimento que se sigue, o null.
final stockEstimateProvider = Provider.autoDispose.family<StockEstimate?, int>((
  ref,
  id,
) {
  final e = ref.watch(stockEstimatesProvider)[id];
  return e != null && e.seguido ? e : null;
});

/// Datos y estimación de un alimento (aunque aún no se siga).
class FoodStock {
  final FoodStockData datos;
  final StockEstimate estimacion;

  const FoodStock(this.datos, this.estimacion);

  Food get alimento => datos.alimento;
}

final foodStockProvider = StreamProvider.autoDispose.family<FoodStock?, int>((
  ref,
  id,
) {
  final reloj = ref.watch(stockClockProvider);
  return ref
      .watch(inventoryRepositoryProvider)
      .watchFor(id)
      .map(
        (d) => d == null ? null : FoodStock(d, estimateStock(d, hoy: reloj())),
      );
});

/// Acciones sobre el inventario desde la interfaz.
class InventoryActions {
  final Ref _ref;

  InventoryActions(this._ref);

  DateTime get _ahora => _ref.read(stockClockProvider)();

  /// Quedan [cantidad] (en la unidad de su estimación). Devuelve el id del
  /// recuento (para deshacerlo).
  Future<int> recount(int alimentoId, double cantidad) => _ref.read(
    recountStockProvider,
  )(alimentoId: alimentoId, cantidad: cantidad, ahora: _ahora);

  /// «Gasté uno» (o [cantidad]). Devuelve el id del movimiento.
  Future<int> spend(int alimentoId, {double? cantidad}) => _ref.read(
    spendStockProvider,
  )(alimentoId: alimentoId, cantidad: cantidad, ahora: _ahora);

  Future<void> deleteMovement(int id) =>
      _ref.read(inventoryRepositoryProvider).deleteMovement(id);

  Future<void> undoCooking(String grupo) =>
      _ref.read(undoCookingProvider)(grupo);

  Future<void> _ajustes(
    int alimentoId,
    InventorySettings Function(InventorySettings a) cambio,
  ) async {
    final repo = _ref.read(inventoryRepositoryProvider);
    final actual =
        (await repo.getFor(alimentoId))?.ajustes ??
        InventorySettings(alimentoId: alimentoId);
    await repo.saveSettings(cambio(actual));
  }

  /// Seguirlo o no en «En casa».
  Future<void> setFollowed(int alimentoId, bool seguir) =>
      _ajustes(alimentoId, (a) => a.copyWith(seguir: seguir));

  /// Avisar cuando quede [minimo] o menos (null = según lo que se suele
  /// comprar).
  Future<void> setMinimum(int alimentoId, double? minimo, ContentUnit unidad) =>
      _ajustes(
        alimentoId,
        (a) => minimo == null
            ? a.copyWith(clearMinimo: true)
            : a.copyWith(minimo: minimo, unidadMinimo: unidad),
      );
}

final inventoryActionsProvider = Provider<InventoryActions>(
  InventoryActions.new,
);

import '../entities/inventory.dart';

/// Inventario de casa: movimientos, ajustes por alimento y los datos con los
/// que se estima lo que queda (compras y lo comido se leen de sus tablas).
abstract class InventoryRepository {
  /// Datos de todos los alimentos con compras, movimientos o ajustes. Emite
  /// de nuevo con cualquier cambio que los afecte.
  Stream<List<FoodStockData>> watchAll();
  Future<List<FoodStockData>> getAll();

  /// Datos de un alimento (aunque no tenga nada), o null si no existe.
  Stream<FoodStockData?> watchFor(int alimentoId);
  Future<FoodStockData?> getFor(int alimentoId);

  Future<int> addMovement(InventoryMovement movimiento);
  Future<void> deleteMovement(int id);

  /// Borra los movimientos de una preparación.
  Future<void> deleteGroup(String grupo);

  /// Borra los movimientos de [alimentoId] anteriores a [fecha].
  Future<int> deleteMovementsBefore(int alimentoId, DateTime fecha);

  Future<void> saveSettings(InventorySettings ajustes);
}

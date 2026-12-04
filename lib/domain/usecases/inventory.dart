import '../entities/food.dart';
import '../entities/inventory.dart';
import '../errors/domain_errors.dart';
import '../repositories/inventory_repository.dart';
import '../repositories/transaction_runner.dart';
import '../services/dates.dart';
import '../services/stock_estimate.dart';

Future<({FoodStockData datos, StockEstimate estimacion})> _estado(
  InventoryRepository repository,
  int alimentoId,
  DateTime ahora,
) async {
  final d = await repository.getFor(alimentoId);
  if (d == null) {
    throw const ValidationException('El alimento ya no existe.');
  }
  return (datos: d, estimacion: estimateStock(d, hoy: ahora));
}

/// Recuento: quedan [cantidad] (en la unidad con la que se cuenta el
/// alimento, la de su estimación). Pone el error a cero: lo anterior deja de
/// contar. Lo ya registrado hoy se descuenta para no contarlo dos veces.
class RecountStock {
  final InventoryRepository repository;

  RecountStock(this.repository);

  Future<int> call({
    required int alimentoId,
    required double cantidad,
    DateTime? ahora,
  }) async {
    if (cantidad.isNaN || cantidad < 0) {
      throw const ValidationException('La cantidad no puede ser negativa.');
    }
    final t = ahora ?? DateTime.now();
    final e = (await _estado(repository, alimentoId, t)).estimacion;
    return repository.addMovement(
      InventoryMovement(
        alimentoId: alimentoId,
        fecha: dateOnly(t),
        creado: t,
        tipo: InventoryMovementType.recuento,
        cantidad: cantidad,
        unidad: e.unidad,
        previoDia: e.netoHoy,
      ),
    );
  }
}

/// «Gasté uno»: resta [cantidad] (por defecto, un paquete de su presentación
/// de referencia o una unidad).
class SpendStock {
  final InventoryRepository repository;

  SpendStock(this.repository);

  Future<int> call({
    required int alimentoId,
    double? cantidad,
    DateTime? ahora,
  }) async {
    final t = ahora ?? DateTime.now();
    final e = (await _estado(repository, alimentoId, t)).estimacion;
    final q = cantidad ?? (e.unidad == ContentUnit.ud ? 1.0 : e.referencia);
    if (q == null || q <= 0) {
      throw const ValidationException('Indica cuánto se gastó.');
    }
    return repository.addMovement(
      InventoryMovement(
        alimentoId: alimentoId,
        fecha: dateOnly(t),
        creado: t,
        tipo: InventoryMovementType.gasto,
        cantidad: -q,
        unidad: e.unidad,
      ),
    );
  }
}

/// Cantidad de un alimento que entra o sale al cocinar.
class CookedAmount {
  final int alimentoId;

  /// Positiva (el signo lo pone [RegisterCooking]).
  final double cantidad;
  final ContentUnit unidad;

  const CookedAmount({
    required this.alimentoId,
    required this.cantidad,
    required this.unidad,
  });
}

/// Receta cocinada: descuenta lo gastado de cada ingrediente y suma el plato
/// (el alimento de la receta) a lo que hay en casa. Comer después el plato
/// lo descuenta del plato, no de sus ingredientes: nada se cuenta dos veces.
/// Devuelve el grupo de los movimientos (para deshacerlo), o null si no
/// había nada que registrar.
class RegisterCooking {
  final InventoryRepository repository;
  final TransactionRunner tx;

  RegisterCooking(this.repository, this.tx);

  Future<String?> call({
    int? recetaId,
    required List<CookedAmount> ingredientes,
    CookedAmount? plato,
    DateTime? ahora,
  }) async {
    final usados = [
      for (final i in ingredientes)
        if (i.cantidad > 0) i,
    ];
    final hecho = (plato?.cantidad ?? 0) > 0 ? plato : null;
    if (usados.isEmpty && hecho == null) return null;
    final t = ahora ?? DateTime.now();
    final grupo = 'cocina-${t.microsecondsSinceEpoch}';
    InventoryMovement mov(
      CookedAmount a,
      InventoryMovementType tipo,
      double signo,
    ) => InventoryMovement(
      alimentoId: a.alimentoId,
      fecha: dateOnly(t),
      creado: t,
      tipo: tipo,
      cantidad: a.cantidad * signo,
      unidad: a.unidad,
      recetaId: recetaId,
      grupo: grupo,
    );
    await tx(() async {
      for (final i in usados) {
        await repository.addMovement(mov(i, InventoryMovementType.receta, -1));
      }
      if (hecho != null) {
        await repository.addMovement(
          mov(hecho, InventoryMovementType.cocinado, 1),
        );
      }
    });
    return grupo;
  }
}

/// Deshace una preparación registrada con [RegisterCooking].
class UndoCooking {
  final InventoryRepository repository;

  UndoCooking(this.repository);

  Future<void> call(String grupo) => repository.deleteGroup(grupo);
}

/// Consolida el inventario antes de purgar el historial de compras: lo de
/// antes de [corte] se resume en un `saldo` a ese día (lo que se estima que
/// había) y sus movimientos se borran. Así, aunque se borren las compras
/// antiguas, lo que queda no cambia. Lo que ya quedó atrás de un recuento solo
/// se borra. Devuelve cuántos alimentos se consolidaron.
class ConsolidateInventory {
  final InventoryRepository repository;
  final TransactionRunner tx;

  ConsolidateInventory(this.repository, this.tx);

  Future<int> call(DateTime corte) {
    final c = dateOnly(corte);
    return tx(() async {
      var n = 0;
      for (final d in await repository.getAll()) {
        DateTime? anclaDia;
        for (final m in d.movimientos) {
          if (!m.tipo.esAbsoluto) continue;
          final dia = dateOnly(m.fecha);
          if (anclaDia == null || dia.isAfter(anclaDia)) anclaDia = dia;
        }
        bool vigente(DateTime f) {
          final dia = dateOnly(f);
          return dia.isBefore(c) &&
              (anclaDia == null || !dia.isBefore(anclaDia));
        }

        final pendiente =
            d.compras.any((x) => vigente(x.fecha)) ||
            d.comido.any((x) => vigente(x.fecha)) ||
            d.movimientos.any((m) => !m.tipo.esAbsoluto && vigente(m.fecha));
        if (pendiente && (anclaDia == null || anclaDia.isBefore(c))) {
          final conDatos =
              d.compras.any((x) => dateOnly(x.fecha).isBefore(c)) ||
              d.movimientos.any(
                (m) =>
                    dateOnly(m.fecha).isBefore(c) &&
                    (m.tipo.esAbsoluto ||
                        m.tipo == InventoryMovementType.cocinado),
              );
          if (conDatos) {
            final e = estimateStock(d, hoy: c, hasta: c);
            await repository.addMovement(
              InventoryMovement(
                alimentoId: d.alimentoId,
                fecha: c,
                creado: c,
                tipo: InventoryMovementType.saldo,
                cantidad: e.cantidad,
                unidad: e.unidad,
              ),
            );
          }
          await repository.deleteMovementsBefore(d.alimentoId, c);
          n++;
        } else if (anclaDia != null) {
          // Lo anterior al ancla ya no cuenta.
          final hasta = anclaDia.isBefore(c) ? anclaDia : c;
          if (d.movimientos.any((m) => dateOnly(m.fecha).isBefore(hasta))) {
            await repository.deleteMovementsBefore(d.alimentoId, hasta);
          }
        }
      }
      return n;
    });
  }
}

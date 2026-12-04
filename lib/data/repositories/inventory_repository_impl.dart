import 'package:drift/drift.dart';

import '../../domain/entities/food.dart';
import '../../domain/entities/inventory.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../db/app_database.dart';
import '../db/mappers.dart';

InventoryMovement movementFromRow(MovimientoInventarioRow r) =>
    InventoryMovement(
      id: r.id,
      alimentoId: r.alimentoId,
      fecha: parseDay(r.fecha),
      creado: parseIso(r.creado),
      tipo: InventoryMovementType.fromClave(r.tipo),
      cantidad: r.cantidad,
      unidad: ContentUnit.fromClave(r.unidad) ?? ContentUnit.g,
      previoDia: r.previoDia,
      recetaId: r.recetaId,
      grupo: r.grupo,
    );

InventorySettings settingsFromRow(InventarioAlimentoRow r) => InventorySettings(
  alimentoId: r.alimentoId,
  seguir: r.seguir,
  minimo: r.minimo,
  unidadMinimo: ContentUnit.fromClave(r.unidadMinimo),
);

/// Inventario de casa sobre Drift. Las compras y lo comido se leen de sus
/// tablas en cada consulta (nada se copia), así editar o quitar algo del
/// carrito o del contador se refleja solo.
class InventoryRepositoryImpl implements InventoryRepository {
  final AppDatabase db;

  InventoryRepositoryImpl(this.db);

  /// Tablas de las que depende la estimación.
  List<TableInfo> get _fuentes => [
    db.alimentos,
    db.presentaciones,
    db.porciones,
    db.compras,
    db.comidas,
    db.itemsComida,
    db.recetas,
    db.movimientosInventario,
    db.inventarioAlimentos,
  ];

  Stream<void> _cambios() async* {
    yield null;
    yield* db.tableUpdates(TableUpdateQuery.onAllTables(_fuentes)).map((_) {});
  }

  @override
  Stream<List<FoodStockData>> watchAll() =>
      _cambios().asyncMap((_) => getAll());

  @override
  Stream<FoodStockData?> watchFor(int alimentoId) =>
      _cambios().asyncMap((_) => getFor(alimentoId));

  @override
  Future<List<FoodStockData>> getAll() async {
    final rows = await db
        .customSelect(
          'SELECT p.alimento_id AS id FROM compras c '
          'JOIN presentaciones p ON p.id = c.presentacion_id '
          'UNION SELECT alimento_id FROM movimientos_inventario '
          'UNION SELECT alimento_id FROM inventario_alimentos',
        )
        .get();
    return _cargar({for (final r in rows) r.read<int>('id')});
  }

  @override
  Future<FoodStockData?> getFor(int alimentoId) async {
    final l = await _cargar({alimentoId});
    return l.isEmpty ? null : l.single;
  }

  Future<List<FoodStockData>> _cargar(Set<int> ids) async {
    if (ids.isEmpty) return const [];
    final foods = await (db.select(
      db.alimentos,
    )..where((a) => a.id.isIn(ids))).get();
    if (foods.isEmpty) return const [];
    final paquetes = await (db.select(
      db.presentaciones,
    )..where((p) => p.alimentoId.isIn(ids))).get();
    final porciones = await (db.select(
      db.porciones,
    )..where((p) => p.alimentoId.isIn(ids))).get();
    final movimientos =
        await (db.select(db.movimientosInventario)
              ..where((m) => m.alimentoId.isIn(ids))
              ..orderBy([(m) => OrderingTerm.asc(m.id)]))
            .get();
    final ajustes = await (db.select(
      db.inventarioAlimentos,
    )..where((a) => a.alimentoId.isIn(ids))).get();
    final lista = ids.join(',');
    final compras = await db
        .customSelect(
          'SELECT c.id, c.fecha, c.presentacion_id, c.unidades, c.peso_g, '
          'p.alimento_id FROM compras c '
          'JOIN presentaciones p ON p.id = c.presentacion_id '
          'WHERE p.alimento_id IN ($lista)',
        )
        .get();
    final comido = await db
        .customSelect(
          'SELECT ic.alimento_id, ic.cantidad, co.fecha FROM items_comida ic '
          'JOIN comidas co ON co.id = ic.comida_id '
          'WHERE ic.alimento_id IN ($lista)',
        )
        .get();
    final platos = await db
        .customSelect(
          'SELECT DISTINCT alimento_id AS id FROM recetas '
          'WHERE alimento_id IN ($lista)',
        )
        .get();
    final esPlato = {for (final r in platos) r.read<int>('id')};

    Map<int, List<T>> agrupar<T>(Iterable<(int, T)> pares) {
      final m = <int, List<T>>{};
      for (final (id, v) in pares) {
        (m[id] ??= []).add(v);
      }
      return m;
    }

    final paquetesPor = agrupar(
      paquetes.map((p) => (p.alimentoId, packageFromRow(p))),
    );
    final porcionesPor = agrupar(
      porciones.map((p) => (p.alimentoId, portionFromRow(p))),
    );
    final movimientosPor = agrupar(
      movimientos.map((m) => (m.alimentoId, movementFromRow(m))),
    );
    final comprasPor = agrupar(
      compras.map(
        (r) => (
          r.read<int>('alimento_id'),
          StockPurchase(
            id: r.read<int>('id'),
            fecha: parseDay(r.read<String>('fecha')),
            presentacionId: r.read<int>('presentacion_id'),
            unidades: r.read<int>('unidades'),
            pesoG: r.readNullable<double>('peso_g'),
          ),
        ),
      ),
    );
    final comidoPor = agrupar(
      comido.map(
        (r) => (
          r.read<int>('alimento_id'),
          StockIntake(
            fecha: parseDay(r.read<String>('fecha')),
            cantidad: r.read<double>('cantidad'),
          ),
        ),
      ),
    );
    final ajustesPor = {
      for (final a in ajustes) a.alimentoId: settingsFromRow(a),
    };
    return [
      for (final f in foods)
        FoodStockData(
          alimento: foodFromRow(f),
          presentaciones: paquetesPor[f.id] ?? const [],
          porciones: porcionesPor[f.id] ?? const [],
          compras: comprasPor[f.id] ?? const [],
          comido: comidoPor[f.id] ?? const [],
          movimientos: movimientosPor[f.id] ?? const [],
          ajustes: ajustesPor[f.id],
          esPlato: esPlato.contains(f.id),
        ),
    ];
  }

  @override
  Future<int> addMovement(InventoryMovement m) => db
      .into(db.movimientosInventario)
      .insert(
        MovimientosInventarioCompanion.insert(
          alimentoId: m.alimentoId,
          fecha: dayKey(m.fecha),
          creado: (m.creado ?? DateTime.now()).toIso8601String(),
          tipo: m.tipo.clave,
          cantidad: m.cantidad,
          unidad: m.unidad.clave,
          previoDia: Value(m.previoDia),
          recetaId: Value(m.recetaId),
          grupo: Value(m.grupo),
        ),
      );

  @override
  Future<void> deleteMovement(int id) =>
      (db.delete(db.movimientosInventario)..where((m) => m.id.equals(id))).go();

  @override
  Future<void> deleteGroup(String grupo) => (db.delete(
    db.movimientosInventario,
  )..where((m) => m.grupo.equals(grupo))).go();

  @override
  Future<int> deleteMovementsBefore(int alimentoId, DateTime fecha) =>
      (db.delete(db.movimientosInventario)..where(
            (m) =>
                m.alimentoId.equals(alimentoId) &
                m.fecha.isSmallerThanValue(dayKey(fecha)),
          ))
          .go();

  @override
  Future<void> saveSettings(InventorySettings a) => db
      .into(db.inventarioAlimentos)
      .insertOnConflictUpdate(
        InventarioAlimentosCompanion.insert(
          alimentoId: Value(a.alimentoId),
          seguir: Value(a.seguir),
          minimo: Value(a.minimo),
          unidadMinimo: Value(a.minimo == null ? null : a.unidadMinimo?.clave),
        ),
      );
}

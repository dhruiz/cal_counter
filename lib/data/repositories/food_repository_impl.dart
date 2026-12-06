import 'package:drift/drift.dart';

import '../../domain/entities/food.dart';
import '../../domain/errors/domain_errors.dart';
import '../../domain/repositories/food_repository.dart';
import '../../domain/services/barcode.dart';
import '../../domain/services/category_guesser.dart';
import '../../domain/services/ingredient_matcher.dart';
import '../../domain/services/text_filter.dart';
import '../db/app_database.dart';
import '../db/mappers.dart';

/// Condición SQL (sobre el alias `a`) de un alimento pendiente de completar
/// (como `Food.pendiente`). Un artículo que no es un alimento o un alimento
/// sin tabla nunca está pendiente.
const String kPendienteSql =
    '(a.es_alimento = 1 AND a.sin_tabla = 0 AND (a.kcal IS NULL '
    'OR a.proteinas IS NULL OR a.grasas IS NULL OR a.carbohidratos IS NULL))';

/// Repertorio de alimentos sobre Drift.
class FoodRepositoryImpl implements FoodRepository {
  final AppDatabase db;

  FoodRepositoryImpl(this.db);

  // Búsqueda ------------------------------------------------------------------

  static String _filterSql(FoodFilter f) => switch (f) {
    FoodFilter.todos => 'a.archivado = 0',
    FoodFilter.pendientes => 'a.archivado = 0 AND $kPendienteSql',
    FoodFilter.envasados => "a.archivado = 0 AND a.tipo = 'envasado'",
    FoodFilter.genericos => "a.archivado = 0 AND a.tipo = 'generico'",
    FoodFilter.preparados => "a.archivado = 0 AND a.tipo = 'preparado'",
    FoodFilter.otrosProductos => 'a.archivado = 0 AND a.es_alimento = 0',
    FoodFilter.archivados => 'a.archivado = 1',
  };

  /// Expresión MATCH de FTS5: cada palabra por prefijo, con su singular y
  /// sus sinónimos ("papas fritas" → ("papas"* OR "papa"* OR "patata"*)
  /// AND ("fritas"* OR "frita"*)). Null si no queda ninguna palabra.
  ///
  /// La normalización convierte la ß en "ss", pero el índice FTS guarda el
  /// nombre tal cual ("weißkohl"): cada variante con "ss" se busca también
  /// con ß, así "Weißkohl" y "Weisskohl" encuentran lo mismo.
  static String? ftsQuery(String query) {
    final words = normalizeText(query).split(' ').where((w) => w.isNotEmpty);
    final parts = <String>[];
    for (final w in words) {
      final variants = {
        for (final v in searchVariants(w))
          if (v.isNotEmpty) ...[
            v,
            if (v.contains('ss')) v.replaceAll('ss', 'ß'),
          ],
      }.toList()..sort();
      if (variants.isEmpty) continue;
      final ors = variants
          .map((v) => '"${v.replaceAll('"', '')}"*')
          .join(' OR ');
      parts.add(variants.length == 1 ? ors : '($ors)');
    }
    return parts.isEmpty ? null : parts.join(' AND ');
  }

  /// Búsqueda de texto (o de código de barras) lista para leerla una vez o
  /// para observarla.
  ///
  /// Con [dentroDePalabras] salen primero los alimentos que empiezan por lo
  /// escrito (índice FTS, con su orden de siempre) y después los que lo
  /// contienen dentro de una palabra («hack» → «Rinderhackfleisch»), solo
  /// para las palabras de [FoodSearchRules.letrasParaBuscarDentro] letras o
  /// más. Sin él (detección de duplicados), solo por principio de palabra.
  _Busqueda _searchQuery(
    String query,
    FoodFilter filter,
    int limit, {
    int? categoriaId,
    bool soloAlimentos = false,
    bool dentroDePalabras = true,
  }) {
    var where = _filterSql(filter);
    if (soloAlimentos) where += ' AND a.es_alimento = 1';
    if (categoriaId == kSinCategoria) {
      where += ' AND a.categoria_id IS NULL';
    } else if (categoriaId != null) {
      where += ' AND a.categoria_id = ${categoriaId.toInt()}';
    }
    final q = query.trim();

    if (q.isEmpty) {
      return _Busqueda.todas(
        db,
        db.customSelect(
          'SELECT a.* FROM alimentos a WHERE $where '
          'ORDER BY a.uso_count DESC, a.nombre COLLATE NOCASE ASC LIMIT ?',
          variables: [Variable.withInt(limit)],
          readsFrom: {db.alimentos},
        ),
      );
    }

    // Parece un código de barras: búsqueda exacta por presentación.
    final code = looksLikeBarcode(q) ? normalizeBarcode(q) : null;
    if (code != null) {
      return _Busqueda.todas(
        db,
        db.customSelect(
          'SELECT DISTINCT a.* FROM alimentos a '
          'JOIN presentaciones p ON p.alimento_id = a.id '
          'WHERE p.codigo_barras = ? AND $where LIMIT ?',
          variables: [Variable.withString(code), Variable.withInt(limit)],
          readsFrom: {db.alimentos, db.presentaciones},
        ),
      );
    }

    final match = ftsQuery(q);
    if (match == null) {
      return _Busqueda.todas(
        db,
        db.customSelect(
          'SELECT * FROM alimentos WHERE 0',
          readsFrom: {db.alimentos},
        ),
      );
    }

    final filtro = TextFilter(
      q,
      dentroDesde: FoodSearchRules.letrasParaBuscarDentro,
    );
    if (!dentroDePalabras || !filtro.buscaDentro) {
      // bm25: el nombre pesa más que la marca; a igualdad, lo más usado.
      return _Busqueda.todas(
        db,
        db.customSelect(
          'SELECT a.* FROM alimentos_fts '
          'JOIN alimentos a ON a.id = alimentos_fts.rowid '
          'WHERE alimentos_fts MATCH ? AND $where '
          'ORDER BY bm25(alimentos_fts, 10.0, 2.0), a.uso_count DESC, '
          'a.nombre COLLATE NOCASE LIMIT ?',
          variables: [Variable.withString(match), Variable.withInt(limit)],
          readsFrom: {db.alimentos},
        ),
      );
    }

    // Todos los candidatos del filtro: primero los que encuentra el índice,
    // en el mismo orden; después el resto (los más usados primero), que se
    // quedan si contienen cada palabra dentro de otra.
    return _Busqueda(
      db.customSelect(
        'SELECT a.*, f.rango AS rango_fts FROM alimentos a '
        'LEFT JOIN (SELECT rowid AS fid, bm25(alimentos_fts, 10.0, 2.0) '
        'AS rango FROM alimentos_fts WHERE alimentos_fts MATCH ?) f '
        'ON f.fid = a.id '
        'WHERE $where '
        'ORDER BY f.rango IS NULL, f.rango, a.uso_count DESC, '
        'a.nombre COLLATE NOCASE',
        variables: [Variable.withString(match)],
        readsFrom: {db.alimentos},
      ),
      (rows) {
        final out = <Food>[];
        for (final r in rows) {
          if (out.length >= limit) break;
          final porPrefijo = r.data['rango_fts'] != null;
          if (porPrefijo ||
              filtro.coincide(
                '${r.read<String>('nombre')} ${r.read<String>('marca')}',
              )) {
            out.add(foodFromRow(db.alimentos.map(r.data)));
          }
        }
        return out;
      },
    );
  }

  @override
  Stream<List<Food>> watchSearch(
    String query, {
    FoodFilter filter = FoodFilter.todos,
    int? categoriaId,
    int limit = 200,
    bool soloAlimentos = false,
  }) => _searchQuery(
    query,
    filter,
    limit,
    categoriaId: categoriaId,
    soloAlimentos: soloAlimentos,
  ).watch();

  @override
  Future<List<Food>> search(
    String query, {
    FoodFilter filter = FoodFilter.todos,
    int? categoriaId,
    int limit = 200,
    bool soloAlimentos = false,
  }) => _searchQuery(
    query,
    filter,
    limit,
    categoriaId: categoriaId,
    soloAlimentos: soloAlimentos,
  ).get();

  // Lectura -------------------------------------------------------------------

  @override
  Future<Food?> getFood(int id) async {
    final row = await (db.select(
      db.alimentos,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
    return row == null ? null : foodFromRow(row);
  }

  @override
  Stream<Food?> watchFood(int id) =>
      (db.select(db.alimentos)..where((a) => a.id.equals(id)))
          .watchSingleOrNull()
          .map((r) => r == null ? null : foodFromRow(r));

  @override
  Future<Map<int, Food>> getFoodsByIds(Iterable<int> ids) async {
    final set = ids.toSet();
    if (set.isEmpty) return const {};
    final rows = await (db.select(
      db.alimentos,
    )..where((a) => a.id.isIn(set))).get();
    return {for (final r in rows) r.id: foodFromRow(r)};
  }

  @override
  Stream<FoodsWithPortions> watchFoodsWithPortions(Set<int> ids) {
    if (ids.isEmpty) return Stream.value(FoodsWithPortions.vacio);
    final marks = List.filled(ids.length, '?').join(', ');
    return db
        .customSelect(
          'SELECT * FROM alimentos WHERE id IN ($marks)',
          variables: [for (final id in ids) Variable.withInt(id)],
          readsFrom: {db.alimentos, db.porciones},
        )
        .watch()
        .asyncMap((rows) async {
          final foods = {
            for (final r in rows)
              r.read<int>('id'): foodFromRow(db.alimentos.map(r.data)),
          };
          return FoodsWithPortions(foods, await getPortionsFor(foods.keys));
        });
  }

  @override
  Future<List<Food>> getAllFoods({bool incluirArchivados = false}) async {
    final q = db.select(db.alimentos)
      ..orderBy([(a) => OrderingTerm.asc(a.nombre)]);
    if (!incluirArchivados) q.where((a) => a.archivado.equals(false));
    return (await q.get()).map(foodFromRow).toList();
  }

  @override
  Future<BarcodeMatch?> findByBarcode(String codigo) async {
    final code = normalizeBarcode(codigo);
    if (code == null) return null;
    final row =
        await (db.select(db.presentaciones).join([
                innerJoin(
                  db.alimentos,
                  db.alimentos.id.equalsExp(db.presentaciones.alimentoId),
                ),
              ])
              ..where(db.presentaciones.codigoBarras.equals(code))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return null;
    return BarcodeMatch(
      foodFromRow(row.readTable(db.alimentos)),
      packageFromRow(row.readTable(db.presentaciones)),
    );
  }

  @override
  Future<Food?> findByUuid(String uuid) async {
    final row = await (db.select(
      db.alimentos,
    )..where((a) => a.uuid.equals(uuid))).getSingleOrNull();
    return row == null ? null : foodFromRow(row);
  }

  @override
  Future<Food?> findByNameAndBrand(String nombre, String marca) async {
    final n = normalizeText(nombre);
    final m = normalizeText(marca);
    if (n.isEmpty) return null;
    final exacta =
        await (db.select(db.alimentos)..where(
              (a) =>
                  a.nombre.equals(nombre.trim()) & a.marca.equals(marca.trim()),
            ))
            .getSingleOrNull();
    if (exacta != null) return foodFromRow(exacta);
    for (final filter in [FoodFilter.todos, FoodFilter.archivados]) {
      // Solo por principio de palabra: buscar dentro no añade candidatos
      // con el mismo nombre y, al importar cientos de alimentos, costaría.
      final candidatos = await _searchQuery(
        nombre,
        filter,
        50,
        dentroDePalabras: false,
      ).get();
      for (final f in candidatos) {
        if (normalizeText(f.nombre) == n && normalizeText(f.marca) == m) {
          return f;
        }
      }
    }
    return null;
  }

  @override
  Future<List<Food>> findSimilar(String nombre, {String marca = ''}) async {
    final key = normalizeText(nombre);
    if (key.isEmpty) return const [];
    final marcaKey = normalizeText(marca);
    final tokens = keyTokens(nombre);
    final candidatos = await _searchQuery(
      nombre,
      FoodFilter.todos,
      50,
      dentroDePalabras: false,
    ).get();
    return candidatos.where((f) {
      final mk = normalizeText(f.marca);
      if (marcaKey.isNotEmpty && mk.isNotEmpty && mk != marcaKey) return false;
      final fk = normalizeText(f.nombre);
      if (fk == key) return true;
      final ft = keyTokens(f.nombre);
      return tokens.isNotEmpty &&
          ft.isNotEmpty &&
          tokens.length == ft.length &&
          tokens.containsAll(ft);
    }).toList();
  }

  // Escritura -----------------------------------------------------------------

  Future<Food?> _duplicado(Food food) async {
    final f = await findByNameAndBrand(food.nombre, food.marca);
    return (f == null || f.id == food.id) ? null : f;
  }

  /// Id de la categoría que sugiere el nombre, si existe esa categoría.
  Future<int?> _categoriaSugerida(String nombre) async {
    final guess = guessCategoryName(nombre);
    if (guess == null) return null;
    final row = await (db.select(
      db.categorias,
    )..where((c) => c.nombre.equals(guess))).getSingleOrNull();
    return row?.id;
  }

  @override
  Future<int> saveFood(Food food, {bool adivinarCategoria = true}) async {
    if (food.nombre.trim().isEmpty) {
      throw const ValidationException('El nombre no puede estar vacío.');
    }
    return db.transaction(() async {
      final dup = await _duplicado(food);
      if (dup != null) throw DuplicateFoodException(dup);
      final values = foodToCompanion(food);
      final now = nowIso();
      if (food.id == null) {
        final categoria =
            food.categoriaId ??
            (adivinarCategoria ? await _categoriaSugerida(food.nombre) : null);
        return db
            .into(db.alimentos)
            .insert(
              values.copyWith(
                categoriaId: Value(categoria),
                uuid: Value(food.uuid ?? newUuid()),
                usoCount: Value(food.usoCount),
                ultimoUso: Value(food.ultimoUso?.toIso8601String()),
                creado: Value(now),
                actualizado: Value(now),
              ),
            );
      }
      await (db.update(db.alimentos)..where((a) => a.id.equals(food.id!)))
          .write(values.copyWith(actualizado: Value(now)));
      return food.id!;
    });
  }

  Future<bool> _tieneCompras(int alimentoId) async {
    final res = await db
        .customSelect(
          'SELECT EXISTS(SELECT 1 FROM compras c JOIN presentaciones p '
          'ON p.id = c.presentacion_id WHERE p.alimento_id = ?) AS hay',
          variables: [Variable.withInt(alimentoId)],
        )
        .getSingle();
    return res.read<bool>('hay');
  }

  @override
  Future<FoodDeletion> deleteFood(int id) {
    return db.transaction(() async {
      if (await _tieneCompras(id)) {
        await setArchived(id, true);
        return FoodDeletion.archivado;
      }
      await (db.delete(db.alimentos)..where((a) => a.id.equals(id))).go();
      return FoodDeletion.borrado;
    });
  }

  @override
  Future<void> setArchived(int id, bool archivado) async {
    await (db.update(db.alimentos)..where((a) => a.id.equals(id))).write(
      AlimentosCompanion(
        archivado: Value(archivado),
        actualizado: Value(nowIso()),
      ),
    );
  }

  @override
  Future<void> incrementUsage(int id) async {
    await db.customUpdate(
      'UPDATE alimentos SET uso_count = uso_count + 1, ultimo_uso = ? '
      'WHERE id = ?',
      variables: [Variable.withString(nowIso()), Variable.withInt(id)],
      updates: {db.alimentos},
    );
  }

  @override
  Future<void> resetUsage(int id) async {
    await (db.update(db.alimentos)..where((a) => a.id.equals(id))).write(
      const AlimentosCompanion(usoCount: Value(0), ultimoUso: Value(null)),
    );
  }

  @override
  Future<void> setUsage(int id, int count, DateTime? ultimoUso) async {
    await (db.update(db.alimentos)..where((a) => a.id.equals(id))).write(
      AlimentosCompanion(
        usoCount: Value(count),
        ultimoUso: Value(ultimoUso?.toIso8601String()),
      ),
    );
  }

  @override
  Stream<List<Food>> watchMostUsed({int limit = 20}) {
    final q = db.select(db.alimentos)
      ..where(
        (a) =>
            a.usoCount.isBiggerThanValue(0) &
            a.archivado.equals(false) &
            a.esAlimento.equals(true),
      )
      ..orderBy([
        (a) => OrderingTerm.desc(a.usoCount),
        (a) => OrderingTerm.desc(a.ultimoUso),
      ])
      ..limit(limit);
    return q.watch().map((rows) => rows.map(foodFromRow).toList());
  }

  @override
  Stream<List<Food>> watchPending() {
    return db
        .customSelect(
          'SELECT a.*, '
          '(SELECT COUNT(*) FROM ingredientes_receta i '
          ' WHERE i.alimento_id = a.id) AS en_recetas, '
          '(SELECT MAX(c.fecha) FROM compras c JOIN presentaciones p '
          ' ON p.id = c.presentacion_id WHERE p.alimento_id = a.id) '
          ' AS ultima_compra '
          'FROM alimentos a WHERE a.archivado = 0 AND $kPendienteSql '
          'ORDER BY en_recetas > 0 DESC, ultima_compra IS NULL, '
          'ultima_compra DESC, a.actualizado DESC',
          readsFrom: {
            db.alimentos,
            db.ingredientesReceta,
            db.compras,
            db.presentaciones,
          },
        )
        .watch()
        .map(
          (rows) =>
              rows.map((r) => foodFromRow(db.alimentos.map(r.data))).toList(),
        );
  }

  @override
  Stream<int> watchPendingCount() => db
      .customSelect(
        'SELECT COUNT(*) AS n FROM alimentos a '
        'WHERE a.archivado = 0 AND $kPendienteSql',
        readsFrom: {db.alimentos},
      )
      .watchSingle()
      .map((r) => r.read<int>('n'));

  // Porciones -----------------------------------------------------------------

  @override
  Stream<List<FoodPortion>> watchPortions(int alimentoId) =>
      (db.select(db.porciones)
            ..where((p) => p.alimentoId.equals(alimentoId))
            ..orderBy([(p) => OrderingTerm.asc(p.gramos)]))
          .watch()
          .map((rows) => rows.map(portionFromRow).toList());

  @override
  Future<Map<int, List<FoodPortion>>> getPortionsFor(Iterable<int> ids) async {
    final set = ids.toSet();
    if (set.isEmpty) return const {};
    final rows = await (db.select(
      db.porciones,
    )..where((p) => p.alimentoId.isIn(set))).get();
    final out = <int, List<FoodPortion>>{};
    for (final r in rows) {
      out.putIfAbsent(r.alimentoId, () => []).add(portionFromRow(r));
    }
    return out;
  }

  @override
  Future<int> savePortion(FoodPortion portion) async {
    final nombre = portion.nombre.trim();
    if (nombre.isEmpty) {
      throw const ValidationException('Escribe el nombre de la porción.');
    }
    if (portion.gramos <= 0 || portion.gramos.isNaN) {
      throw const ValidationException('Los gramos deben ser mayores que 0.');
    }
    final alimentoId = portion.alimentoId;
    if (alimentoId == null) {
      throw const ValidationException('La porción no tiene alimento.');
    }
    final dup =
        await (db.select(db.porciones)..where(
              (p) => p.alimentoId.equals(alimentoId) & p.nombre.equals(nombre),
            ))
            .getSingleOrNull();
    if (dup != null && dup.id != portion.id) {
      throw ValidationException('Ya hay una porción "$nombre".');
    }
    final values = PorcionesCompanion(
      alimentoId: Value(alimentoId),
      nombre: Value(nombre),
      gramos: Value(portion.gramos),
    );
    if (portion.id == null) return db.into(db.porciones).insert(values);
    await (db.update(
      db.porciones,
    )..where((p) => p.id.equals(portion.id!))).write(values);
    return portion.id!;
  }

  @override
  Future<void> deletePortion(int id) async {
    await (db.delete(db.porciones)..where((p) => p.id.equals(id))).go();
  }

  // Presentaciones ------------------------------------------------------------

  @override
  Stream<List<FoodPackage>> watchPackages(int alimentoId) =>
      (db.select(db.presentaciones)
            ..where((p) => p.alimentoId.equals(alimentoId))
            ..orderBy([
              (p) => OrderingTerm.asc(p.archivado),
              (p) => OrderingTerm.asc(p.id),
            ]))
          .watch()
          .map((rows) => rows.map(packageFromRow).toList());

  @override
  Future<List<FoodPackage>> getPackages(int alimentoId) async {
    final rows =
        await (db.select(db.presentaciones)
              ..where((p) => p.alimentoId.equals(alimentoId))
              ..orderBy([(p) => OrderingTerm.asc(p.id)]))
            .get();
    return rows.map(packageFromRow).toList();
  }

  @override
  Future<Map<int, List<FoodPackage>>> getPackagesFor(Iterable<int> ids) async {
    final set = ids.toSet();
    if (set.isEmpty) return const {};
    final rows =
        await (db.select(db.presentaciones)
              ..where((p) => p.alimentoId.isIn(set))
              ..orderBy([(p) => OrderingTerm.asc(p.id)]))
            .get();
    final out = <int, List<FoodPackage>>{};
    for (final r in rows) {
      out.putIfAbsent(r.alimentoId, () => []).add(packageFromRow(r));
    }
    return out;
  }

  @override
  Future<FoodPackage?> getPackage(int id) async {
    final r = await (db.select(
      db.presentaciones,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    return r == null ? null : packageFromRow(r);
  }

  @override
  Future<int> savePackage(FoodPackage package) {
    return db.transaction(() async {
      final code = normalizeBarcode(package.codigoBarras);
      if (code != null) {
        final otro = await findByBarcode(code);
        if (otro != null && otro.package.id != package.id) {
          throw DuplicateBarcodeException(code, otro.food);
        }
      }
      final now = nowIso();
      final values = PresentacionesCompanion(
        alimentoId: Value(package.alimentoId),
        codigoBarras: Value(code),
        descripcion: Value(package.descripcion.trim()),
        contenido: Value(
          (package.contenido ?? 0) > 0 ? package.contenido : null,
        ),
        unidad: Value(package.unidad?.clave),
        archivado: Value(package.archivado),
        actualizado: Value(now),
      );
      if (package.id == null) {
        return db
            .into(db.presentaciones)
            .insert(
              values.copyWith(
                uuid: Value(package.uuid ?? newUuid()),
                creado: Value(now),
              ),
            );
      }
      await (db.update(
        db.presentaciones,
      )..where((p) => p.id.equals(package.id!))).write(values);
      return package.id!;
    });
  }

  @override
  Future<void> deletePackage(int id) {
    return db.transaction(() async {
      final hay = await db
          .customSelect(
            'SELECT EXISTS(SELECT 1 FROM compras WHERE presentacion_id = ?) '
            'AS hay',
            variables: [Variable.withInt(id)],
          )
          .getSingle();
      if (hay.read<bool>('hay')) {
        // Conserva el historial; el código queda libre para otro alimento.
        await (db.update(
          db.presentaciones,
        )..where((p) => p.id.equals(id))).write(
          PresentacionesCompanion(
            archivado: const Value(true),
            codigoBarras: const Value(null),
            actualizado: Value(nowIso()),
          ),
        );
      } else {
        await (db.delete(
          db.presentaciones,
        )..where((p) => p.id.equals(id))).go();
      }
    });
  }

  @override
  Future<int> defaultPackageId(int alimentoId) {
    return db.transaction(() async {
      final existing =
          await (db.select(db.presentaciones)
                ..where(
                  (p) =>
                      p.alimentoId.equals(alimentoId) &
                      p.codigoBarras.isNull() &
                      p.descripcion.equals('') &
                      p.archivado.equals(false),
                )
                ..limit(1))
              .getSingleOrNull();
      if (existing != null) return existing.id;
      final now = nowIso();
      return db
          .into(db.presentaciones)
          .insert(
            PresentacionesCompanion.insert(
              uuid: newUuid(),
              alimentoId: alimentoId,
              creado: now,
              actualizado: now,
            ),
          );
    });
  }
}

/// Una búsqueda: la consulta SQL y cómo convertir sus filas en alimentos.
class _Busqueda {
  final Selectable<QueryRow> consulta;
  final List<Food> Function(List<QueryRow> filas) resultado;

  _Busqueda(this.consulta, this.resultado);

  /// Cada fila es un alimento del resultado.
  _Busqueda.todas(AppDatabase db, this.consulta)
    : resultado = ((filas) => [
        for (final r in filas) foodFromRow(db.alimentos.map(r.data)),
      ]);

  Future<List<Food>> get() => consulta.get().then(resultado);

  Stream<List<Food>> watch() => consulta.watch().map(resultado);
}

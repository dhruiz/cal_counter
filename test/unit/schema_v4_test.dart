import 'dart:io';

import 'package:cal_counter/data/db/app_database.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

/// Ejecuta un archivo de esquema con sentencias separadas por líneas '--'.
void _ejecutarEsquema(dynamic raw, String sql) {
  for (final stmt in sql.split(RegExp(r'^--\s*$', multiLine: true))) {
    final s = stmt
        .split('\n')
        .where((l) => !l.startsWith('--'))
        .join('\n')
        .trim();
    if (s.isNotEmpty) raw.execute(s);
  }
}

/// Tablas, índices y triggers, y las columnas de cada tabla.
Future<Map<String, Object>> _esquema(AppDatabase d) async {
  final out = <String, Object>{};
  final objetos = await d
      .customSelect(
        "SELECT type, name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
      )
      .get();
  for (final r in objetos) {
    final type = r.read<String>('type');
    final name = r.read<String>('name');
    if (type == 'table' && !name.startsWith('alimentos_fts')) {
      final cols = await d.customSelect("PRAGMA table_info('$name')").get();
      out['$type:$name'] = {
        for (final c in cols)
          '${c.read<String>('name')} ${c.read<String>('type')} '
              'notnull=${c.read<int>('notnull')} '
              'def=${c.readNullable<String>('dflt_value')}',
      };
    } else {
      out['$type:$name'] = true;
    }
  }
  return out;
}

void main() {
  test('migración v3 → v4 conserva los datos y rellena lo comido', () async {
    final sql = File('test/fixtures/schema_v3.sql').readAsStringSync();
    final executor = NativeDatabase.memory(
      setup: (raw) {
        _ejecutarEsquema(raw, sql);
        raw.execute(
          "INSERT INTO categorias (nombre, orden) VALUES ('Despensa', 0)",
        );
        // Yogur con saturadas y azúcares pero sin sal; pan sin ninguno.
        raw.execute(
          "INSERT INTO alimentos (uuid, nombre, marca, tipo, unidad, kcal, "
          "proteinas, grasas, grasas_saturadas, carbohidratos, azucares, "
          "creado, actualizado) VALUES ('u1', 'Yogur', '', 'envasado', 'g', "
          "60, 4, 3, 2, 5, 4.5, 'x', 'x')",
        );
        raw.execute(
          "INSERT INTO alimentos (uuid, nombre, marca, tipo, unidad, kcal, "
          "proteinas, grasas, carbohidratos, creado, actualizado) VALUES "
          "('u2', 'Pan', '', 'generico', 'g', 250, 8, 1, 50, 'x', 'x')",
        );
        raw.execute(
          "INSERT INTO presentaciones (uuid, alimento_id, descripcion, "
          "contenido, creado, actualizado) VALUES ('p1', 1, 'Pack 4', 500, "
          "'x', 'x')",
        );
        raw.execute(
          "INSERT INTO comidas (nombre, fecha) VALUES ('Comida_1', "
          "'2026-11-29')",
        );
        raw.execute(
          "INSERT INTO items_comida (comida_id, alimento_id, nombre, "
          "cantidad, kcal, proteinas, grasas, carbohidratos) VALUES "
          "(1, 1, 'Yogur', 125, 75, 5, 3.75, 6.25)",
        );
        raw.execute(
          "INSERT INTO items_comida (comida_id, alimento_id, nombre, "
          "cantidad, kcal, proteinas, grasas, carbohidratos) VALUES "
          "(1, 2, 'Pan', 50, 125, 4, 0.5, 25)",
        );
        raw.execute(
          "INSERT INTO items_comida (comida_id, alimento_id, nombre, "
          "cantidad, kcal, proteinas, grasas, carbohidratos) VALUES "
          "(1, NULL, 'Borrado', 10, 10, 1, 1, 1)",
        );
        raw.execute('PRAGMA user_version = 3');
      },
    );
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(executor);

    final items = await db
        .customSelect(
          'SELECT nombre, kcal, grasas_saturadas, azucares, sal '
          'FROM items_comida ORDER BY id',
        )
        .get();
    expect(items.map((r) => r.read<String>('nombre')), [
      'Yogur',
      'Pan',
      'Borrado',
    ]);
    // Los valores de antes no cambian.
    expect(items[0].read<double>('kcal'), 75);
    // Yogur: 125 g → 2,5 g de saturadas y 5,625 g de azúcares; sin sal.
    expect(items[0].read<double>('grasas_saturadas'), closeTo(2.5, 1e-9));
    expect(items[0].read<double>('azucares'), closeTo(5.625, 1e-9));
    expect(items[0].readNullable<double>('sal'), isNull);
    // Sin dato en el alimento o sin alimento: NULL, no 0.
    expect(items[1].readNullable<double>('grasas_saturadas'), isNull);
    expect(items[2].readNullable<double>('azucares'), isNull);

    final pres = await db
        .customSelect('SELECT contenido, unidad FROM presentaciones')
        .getSingle();
    expect(pres.read<double>('contenido'), 500);
    expect(pres.readNullable<String>('unidad'), isNull);

    // La unidad nueva solo admite g, ml o ud.
    await db.customStatement(
      "UPDATE presentaciones SET unidad = 'ud', contenido = 18",
    );
    expect(
      () => db.customStatement("UPDATE presentaciones SET unidad = 'kg'"),
      throwsA(anything),
    );

    // Mismo esquema (tablas, columnas, índices y triggers) que una
    // instalación nueva.
    final nueva = memoryDb();
    expect(await _esquema(db), await _esquema(nueva));
    await nueva.close();
    await db.close();
  });
}

import 'dart:io';

import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/inventory_repository_impl.dart';
import 'package:cal_counter/domain/services/stock_estimate.dart';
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
  test(
    'migración v5 → v6: crea el inventario y lo comprado ya cuenta',
    () async {
      final sql = File('test/fixtures/schema_v5.sql').readAsStringSync();
      final executor = NativeDatabase.memory(
        setup: (raw) {
          _ejecutarEsquema(raw, sql);
          raw.execute(
            "INSERT INTO alimentos (uuid, nombre, creado, actualizado) VALUES "
            "('a1', 'Frijoles', 'x', 'x')",
          );
          raw.execute(
            "INSERT INTO presentaciones (uuid, alimento_id, descripcion, "
            "contenido, creado, actualizado) VALUES "
            "('p1', 1, 'Bote', 400, 'x', 'x')",
          );
          raw.execute("INSERT INTO establecimientos (nombre) VALUES ('Súper')");
          raw.execute(
            "INSERT INTO compras (presentacion_id, establecimiento_id, fecha, "
            "precio_cent, unidades) VALUES (1, 1, '2026-12-01', 120, 2)",
          );
          raw.execute('PRAGMA user_version = 5');
        },
      );
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase(executor);

      final d = (await InventoryRepositoryImpl(db).getFor(1))!;
      final e = estimateStock(d, hoy: DateTime(2026, 12, 4));
      expect(e.seguido, isTrue);
      expect(e.cantidad, 800);
      expect(d.movimientos, isEmpty);
      expect(d.ajustes, isNull);

      // Mismo esquema (tablas, columnas, índices y triggers) que una
      // instalación nueva.
      final nueva = memoryDb();
      expect(await _esquema(db), await _esquema(nueva));
      await nueva.close();
      await db.close();
    },
  );
}

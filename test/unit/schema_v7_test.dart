import 'dart:io';

import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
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
    'migración v6 → v7: los alimentos existentes siguen con su tabla',
    () async {
      final sql = File('test/fixtures/schema_v6.sql').readAsStringSync();
      final executor = NativeDatabase.memory(
        setup: (raw) {
          _ejecutarEsquema(raw, sql);
          raw.execute(
            "INSERT INTO alimentos (uuid, nombre, creado, actualizado) VALUES "
            "('a1', 'Romero seco', 'x', 'x')",
          );
          raw.execute(
            "INSERT INTO alimentos (uuid, nombre, kcal, proteinas, grasas, "
            "carbohidratos, creado, actualizado) VALUES "
            "('a2', 'Arroz', 350, 7, 1, 78, 'x', 'x')",
          );
          raw.execute('PRAGMA user_version = 6');
        },
      );
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = AppDatabase(executor);
      final foods = FoodRepositoryImpl(db);

      final romero = (await foods.findByNameAndBrand('Romero seco', ''))!;
      expect(romero.sinTabla, isFalse);
      expect(romero.pendiente, isTrue);
      expect(await foods.watchPendingCount().first, 1);

      // Marcarlo sin tabla lo saca de los pendientes.
      await foods.saveFood(romero.copyWith(sinTabla: true));
      expect(await foods.watchPendingCount().first, 0);

      // Mismo esquema (tablas, columnas, índices y triggers) que una
      // instalación nueva.
      final nueva = memoryDb();
      expect(await _esquema(db), await _esquema(nueva));
      await nueva.close();
      await db.close();
    },
  );
}

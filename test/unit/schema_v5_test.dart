import 'dart:io';

import 'package:cal_counter/data/backup/repertoire_codec.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/domain/usecases/repertoire_exchange.dart';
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

const _arroz = NutritionFacts(
  kcal: 350,
  proteinas: 7,
  grasas: 1,
  carbohidratos: 78,
);

void main() {
  test('migración v4 → v5 conserva los ingredientes, que cuentan', () async {
    final sql = File('test/fixtures/schema_v4.sql').readAsStringSync();
    final executor = NativeDatabase.memory(
      setup: (raw) {
        _ejecutarEsquema(raw, sql);
        raw.execute(
          "INSERT INTO recetas (uuid, nombre, creada, actualizada) VALUES "
          "('r1', 'Hallacas', 'x', 'x')",
        );
        raw.execute(
          "INSERT INTO ingredientes_receta (receta_id, orden, texto, "
          "opcional) VALUES (1, 0, 'Sal al gusto', 0)",
        );
        raw.execute(
          "INSERT INTO ingredientes_receta (receta_id, orden, texto, "
          "opcional) VALUES (1, 1, 'Alcaparras (opcional)', 1)",
        );
        raw.execute('PRAGMA user_version = 4');
      },
    );
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(executor);

    final receta = (await RecipeRepositoryImpl(db).getAll()).single;
    expect(receta.ingredientes.map((i) => i.texto), [
      'Sal al gusto',
      'Alcaparras (opcional)',
    ]);
    expect(receta.ingredientes.map((i) => i.ignorado), [false, false]);
    expect(receta.ingredientes.map((i) => i.opcional), [false, true]);

    // Mismo esquema (tablas, columnas, índices y triggers) que una
    // instalación nueva.
    final nueva = memoryDb();
    expect(await _esquema(db), await _esquema(nueva));
    await nueva.close();
    await db.close();
  });

  group('ingredientes ignorados en el cálculo', () {
    late AppDatabase db;
    late FoodRepositoryImpl foods;
    late RecipeRepositoryImpl recipes;
    late SaveRecipe save;

    setUp(() {
      db = memoryDb();
      foods = FoodRepositoryImpl(db);
      recipes = RecipeRepositoryImpl(db);
      final tx = DriftTransactionRunner(db);
      save = SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx);
    });

    tearDown(() => db.close());

    test(
      'se guardan, no piden vincular y la receta tiene su alimento',
      () async {
        final arroz = await foods.saveFood(
          const Food(nombre: 'Arroz', nutricion: _arroz),
        );
        // Hay un alimento «Sal», pero la línea ignorada no lo propone.
        await foods.saveFood(
          const Food(nombre: 'Sal', nutricion: NutritionFacts(kcal: 0)),
        );
        final id = await save(
          Recipe(
            nombre: 'Arroz blanco',
            ingredientes: [
              RecipeIngredient(
                texto: '200 g de arroz',
                alimentoId: arroz,
                cantidad: 200,
                unidad: 'g',
              ),
              const RecipeIngredient(texto: '10 g de sal', ignorado: true),
              const RecipeIngredient(texto: '1 L de agua', ignorado: true),
              const RecipeIngredient(texto: '1 hoja de laurel'),
            ],
          ),
        );
        final receta = (await recipes.get(id))!;
        expect(receta.ingredientes.map((i) => i.ignorado), [
          false,
          true,
          true,
          false,
        ]);
        expect(receta.ingredientes.map((i) => i.porVincular), [
          false,
          false,
          false,
          true,
        ]);

        final sug = await SuggestIngredientLinks(foods)(receta);
        expect(sug.map((s) => s.indice), isNot(contains(1)));

        // Ignorar también el laurel deja la receta completa: su alimento existe
        // y solo suma el arroz.
        final todo = receta.copyWith(
          ingredientes: [
            for (final i in receta.ingredientes)
              i.porVincular ? i.copyWith(ignorado: true) : i,
          ],
        );
        await save(todo);
        final r = (await recipes.get(id))!;
        expect(r.alimentoId, isNotNull);
        final alimento = (await foods.getFood(r.alimentoId!))!;
        expect(alimento.nutricion.kcal, closeTo(350, 1e-9)); // por 100 g
      },
    );

    test('el repertorio los lleva (solo si están ignorados)', () async {
      final arroz = await foods.saveFood(
        const Food(nombre: 'Arroz', nutricion: _arroz),
      );
      await recipes.save(
        Recipe(
          nombre: 'Arroz blanco',
          ingredientes: [
            RecipeIngredient(
              texto: '200 g de arroz',
              alimentoId: arroz,
              cantidad: 200,
              unidad: 'g',
            ),
            const RecipeIngredient(texto: 'Agua', ignorado: true),
          ],
        ),
      );
      final json = RepertoireCodec.encode(
        await ExportRepertoire(foods, recipes)(incluirRecetas: true),
      );
      expect('"ignorado"'.allMatches(json), hasLength(1));
      expect(json, contains('"ignorado": true'));

      final otra = memoryDb();
      final r2 = RecipeRepositoryImpl(otra);
      await ImportRepertoire(
        FoodRepositoryImpl(otra),
        r2,
        DriftTransactionRunner(otra),
      )(RepertoireCodec.decode(json));
      final copia = (await r2.getAll()).single;
      expect(copia.ingredientes.map((i) => i.ignorado), [false, true]);
      await otra.close();
    });
  });
}

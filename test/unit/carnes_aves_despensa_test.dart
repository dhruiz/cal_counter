import 'dart:io';

import 'package:cal_counter/data/backup/repertoire_codec.dart';
import 'package:cal_counter/data/repositories/category_repository_impl.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/repertoire.dart';
import 'package:cal_counter/domain/services/ingredient_matcher.dart';
import 'package:cal_counter/domain/usecases/repertoire_exchange.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

Repertoire _leer(String ruta) =>
    RepertoireCodec.decode(File(ruta).readAsStringSync());

void main() {
  final carnes = _leer('docs/alimentos/carnes_aves_y_despensa.json');
  final frutas = _leer('assets/semilla/frutas_verduras.json');
  final base = _leer('test/fixtures/alimentos_base_v1.json');

  RepertoireFood buscar(String inicio) =>
      carnes.alimentos.firstWhere((f) => f.alimento.nombre.startsWith(inicio));

  group('repertorio importable de carnes, aves y despensa', () {
    test('42 alimentos completos, con uuid, categoría y fuente', () {
      expect(carnes.alimentos.length, 42);
      for (final rf in carnes.alimentos) {
        final f = rf.alimento;
        expect(f.uuid, isNotNull, reason: f.nombre);
        expect(f.pendiente, isFalse, reason: f.nombre);
        expect(f.origenNutricion, NutritionSource.importado);
        expect(f.nombre.split(' / '), hasLength(2), reason: f.nombre);
        expect(
          rf.categoria,
          anyOf('Carnicería', 'Charcutería y quesos', 'Despensa', 'Bebidas'),
        );
        expect(
          f.notas,
          anyOf(
            startsWith('Fuente: Anses. 2025. Ciqual French food composition '),
            startsWith('Fuente: USDA FoodData Central, SR Legacy, FDC ID '),
          ),
        );
      }
    });

    test('incluye los ingredientes pedidos con su nombre', () {
      final nombres = [
        for (final f in carnes.alimentos) normalizeText(f.alimento.nombre),
      ].join('\n');
      for (final pedido in [
        'carne de res para guiso',
        'para sopa',
        'costilla de res con o sin hueso',
        'osobuco pierna de res',
        'panceta de cerdo cochino',
        'vino tinto para el guiso',
        'alcaparras',
        'harina de maiz',
        'aceite de girasol',
      ]) {
        expect(nombres, contains(pedido), reason: pedido);
      }
    });

    test('sin duplicar nada de las otras listas (salvo las alcaparras)', () {
      final alcaparras = buscar('Alcaparras').alimento;
      final deFrutas = frutas.alimentos
          .firstWhere((f) => f.alimento.uuid == alcaparras.uuid)
          .alimento;
      expect(deFrutas.nombre, alcaparras.nombre); // la misma entrada

      final otros = [
        ...frutas.alimentos,
        ...base.alimentos,
      ].where((f) => f.alimento.uuid != alcaparras.uuid).toList();
      final uuids = {for (final f in otros) f.alimento.uuid};
      final nombres = {for (final f in otros) normalizeText(f.alimento.nombre)};
      final propios = carnes.alimentos.where(
        (f) => f.alimento.uuid != alcaparras.uuid,
      );
      expect({
        for (final f in carnes.alimentos) f.alimento.uuid,
      }, hasLength(42));
      for (final f in propios) {
        expect(
          uuids.contains(f.alimento.uuid),
          isFalse,
          reason: f.alimento.nombre,
        );
        expect(
          nombres.contains(normalizeText(f.alimento.nombre)),
          isFalse,
          reason: f.alimento.nombre,
        );
      }
    });

    test('valores de control idénticos a la fuente', () {
      // CIQUAL 6231 «Boeuf, à bourguignon ou pot-au-feu, cru».
      final guiso = buscar('Carne de res para guiso').alimento.nutricion;
      expect(guiso.kcal, 164);
      expect(guiso.proteinas, 24);
      expect(guiso.grasas, 7.5);
      expect(guiso.grasasSaturadas, 2.7);
      expect(guiso.sal, 0.1);
      // Osobuco: CIQUAL 6150 sin kcal → entero de USDA, NDB 13227.
      final osobuco = buscar('Osobuco').alimento;
      expect(osobuco.nutricion.kcal, 128);
      expect(osobuco.nutricion.proteinas, 21.75);
      expect(osobuco.notas, contains('FDC ID 169441'));
      // Vino: CIQUAL 5214 con las grasas completadas con USDA (0).
      final vino = buscar('Vino tinto').alimento;
      expect(vino.nutricion.kcal, 75.7);
      expect(vino.nutricion.grasas, 0);
      expect(vino.notas, contains('Completado con USDA'));
    });

    test('un dato que no casa entre fuentes queda vacío', () {
      // Pernil: CIQUAL sin saturadas y la muestra de USDA es mucho más grasa.
      final pernil = buscar('Pernil de cerdo').alimento;
      expect(pernil.nutricion.grasasSaturadas, isNull);
      expect(pernil.notas, contains('no son comparables'));
    });

    test(
      'se importa sobre la lista de frutas y verduras sin duplicar',
      () async {
        final db = memoryDb();
        try {
          final foods = FoodRepositoryImpl(db);
          final importar = ImportRepertoire(
            foods,
            RecipeRepositoryImpl(db),
            DriftTransactionRunner(db),
            CategoryRepositoryImpl(db),
          );
          expect((await importar(frutas)).nuevos, 229);
          expect(
            (await importar(carnes)).nuevos,
            41,
          ); // las alcaparras ya estaban
          expect((await importar(carnes)).nuevos, 0);
          expect((await foods.search('', limit: 2000)).length, 229 + 41);
          final panceta = (await foods.search('panceta cochino')).single;
          expect(panceta.nutricion.kcal, 253);
          expect(
            (await foods.search('ossobuco')).single.nombre,
            startsWith('Osobuco'),
          );

          // Las palabras compuestas alemanas se encuentran por dentro, después
          // de lo que empieza por lo escrito.
          Future<List<String>> nombres(String q) async => [
            for (final f in await foods.search(q)) f.nombre,
          ];
          expect(await nombres('hack'), hasLength(4));
          expect(
            await nombres('hack'),
            everyElement(contains('Rinderhackfleisch')),
          );
          final kohl = await nombres('kohl');
          expect(kohl, hasLength(13));
          expect(kohl.take(2), everyElement(contains('Kohlrabi')));
          expect(kohl, contains('Repollo blanco (col), crudo / Weißkohl, roh'));
          expect(await nombres('salat'), hasLength(6));
          // «sal» (3 letras) no trae la uchuva (Physalis).
          expect(await nombres('sal'), isNot(contains(contains('Physalis'))));
        } finally {
          await db.close();
        }
      },
    );
  });
}

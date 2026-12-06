import 'package:cal_counter/data/backup/foods_tsv_codec.dart';
import 'package:cal_counter/data/backup/full_backup.dart';
import 'package:cal_counter/data/backup/repertoire_codec.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/meal_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/entities/repertoire.dart';
import 'package:cal_counter/domain/errors/domain_errors.dart';
import 'package:cal_counter/domain/repositories/food_repository.dart';
import 'package:cal_counter/domain/services/nutrition_calculator.dart';
import 'package:cal_counter/domain/usecases/add_food_to_meal.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/domain/usecases/repertoire_exchange.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

const _arrozN = NutritionFacts(
  kcal: 350,
  proteinas: 7,
  grasas: 1,
  carbohidratos: 78,
);

/// Alimentos sin tabla nutricional (v7): nunca pendientes, fuera del
/// contador y fuera del cálculo de las recetas, y su marca viaja en los
/// formatos de intercambio.
void main() {
  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late RecipeRepositoryImpl recipes;
  late DriftTransactionRunner tx;

  setUp(() {
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    recipes = RecipeRepositoryImpl(db);
    tx = DriftTransactionRunner(db);
  });

  tearDown(() => db.close());

  test('un alimento sin tabla no está pendiente; uno vacío sí', () {
    const romero = Food(nombre: 'Romero seco', sinTabla: true);
    expect(romero.pendiente, isFalse);
    expect(romero.conTabla, isFalse);
    const vacio = Food(nombre: 'Romero seco');
    expect(vacio.pendiente, isTrue);
    expect(vacio.conTabla, isTrue);
    expect(romero, isNot(vacio));
    expect(vacio.copyWith(sinTabla: true), romero);
  });

  test('se guarda y no cuenta en los pendientes ni en su filtro', () async {
    final id = await foods.saveFood(
      const Food(nombre: 'Romero seco', sinTabla: true),
    );
    await foods.saveFood(const Food(nombre: 'Tomillo seco'));
    expect((await foods.getFood(id))!.sinTabla, isTrue);
    expect(await foods.watchPendingCount().first, 1);
    expect((await foods.watchPending().first).map((f) => f.nombre), [
      'Tomillo seco',
    ]);
    expect(
      (await foods.search(
        '',
        filter: FoodFilter.pendientes,
      )).map((f) => f.nombre),
      ['Tomillo seco'],
    );
    // Sigue siendo un alimento: sale entre los ingredientes posibles.
    expect((await foods.search('romero', soloAlimentos: true)).single.id, id);

    // Editar sin tocar la marca la conserva; quitarla lo vuelve pendiente.
    final romero = (await foods.getFood(id))!;
    await foods.saveFood(romero.copyWith(notas: 'En frasco'));
    expect((await foods.getFood(id))!.sinTabla, isTrue);
    await foods.saveFood(romero.copyWith(sinTabla: false));
    expect(await foods.watchPendingCount().first, 2);
  });

  test('no se registra en el contador', () async {
    final meals = MealRepositoryImpl(db);
    final comida = await meals.createMeal('Comida_1', DateTime(2026, 12, 6));
    final add = AddFoodToMeal(meals);
    await expectLater(
      add(
        mealId: comida,
        food: const Food(id: 1, nombre: 'Romero seco', sinTabla: true),
        quantity: 2,
      ),
      throwsA(
        isA<ValidationException>().having(
          (e) => e.mensaje,
          'mensaje',
          contains('no tiene tabla nutricional'),
        ),
      ),
    );
    // Aunque trajera datos (importados), la marca manda.
    await expectLater(
      add(
        mealId: comida,
        food: const Food(
          id: 1,
          nombre: 'Romero seco',
          sinTabla: true,
          nutricion: _arrozN,
        ),
        quantity: 2,
      ),
      throwsA(isA<ValidationException>()),
    );
  });

  group('recetas', () {
    const arroz = Food(id: 1, nombre: 'Arroz', nutricion: _arrozN);
    const romero = Food(id: 2, nombre: 'Romero seco', sinTabla: true);
    const tomillo = Food(id: 3, nombre: 'Tomillo seco');

    test('no cuenta en el cálculo ni pide datos, como uno ignorado', () {
      final receta = Recipe(
        nombre: 'Arroz al romero',
        pesoFinalG: 400,
        ingredientes: [
          const RecipeIngredient(
            texto: '200 g de arroz',
            alimentoId: 1,
            cantidad: 200,
            unidad: 'g',
          ),
          // Con cantidad y sin ella: ninguna de las dos pide nada.
          const RecipeIngredient(
            texto: '2 g de romero seco',
            alimentoId: 2,
            cantidad: 2,
            unidad: 'g',
          ),
          const RecipeIngredient(texto: 'Romero seco al gusto', alimentoId: 2),
        ],
      );
      final n = calculateRecipeNutrition(
        receta,
        alimentos: {1: arroz, 2: romero},
      );
      expect(n.issues, isEmpty);
      expect(n.exacta, isTrue);
      expect(n.pesoIngredientes, 200);
      expect(n.total.kcal, 700);
    });

    test('un alimento pendiente sí pide su tabla', () {
      final receta = Recipe(
        nombre: 'Arroz al tomillo',
        pesoFinalG: 400,
        ingredientes: [
          const RecipeIngredient(
            texto: '200 g de arroz',
            alimentoId: 1,
            cantidad: 200,
            unidad: 'g',
          ),
          const RecipeIngredient(
            texto: '2 g de tomillo seco',
            alimentoId: 3,
            cantidad: 2,
            unidad: 'g',
          ),
        ],
      );
      final n = calculateRecipeNutrition(
        receta,
        alimentos: {1: arroz, 3: tomillo},
      );
      expect(n.issues.single.tipo, IngredientIssueKind.alimentoPendiente);
      expect(n.exacta, isFalse);
    });

    test('su alimento sale exacto y nunca se marca sin tabla', () async {
      final sync = SyncRecipeFoods(recipes, foods, tx);
      final save = SaveRecipe(recipes, sync, tx);
      final arrozId = await foods.saveFood(
        const Food(nombre: 'Arroz', nutricion: _arrozN),
      );
      final romeroId = await foods.saveFood(
        const Food(nombre: 'Romero seco', sinTabla: true),
      );
      final id = await save(
        Recipe(
          nombre: 'Arroz al romero',
          pesoFinalG: 400,
          ingredientes: [
            RecipeIngredient(
              texto: '200 g de arroz',
              alimentoId: arrozId,
              cantidad: 200,
              unidad: 'g',
            ),
            RecipeIngredient(texto: 'Romero al gusto', alimentoId: romeroId),
          ],
        ),
      );
      final alimentoId = (await recipes.get(id))!.alimentoId!;
      final plato = (await foods.getFood(alimentoId))!;
      expect(plato.aproximado, isFalse);
      expect(plato.nutricion.kcal, 175);

      // Aunque alguien lo marque a mano, la receta lo corrige.
      await foods.saveFood(plato.copyWith(sinTabla: true));
      await sync();
      expect((await foods.getFood(alimentoId))!.sinTabla, isFalse);
    });
  });

  group('intercambio', () {
    test('el repertorio lo lleva solo si es verdad', () async {
      await foods.saveFood(const Food(nombre: 'Romero seco', sinTabla: true));
      await foods.saveFood(const Food(nombre: 'Arroz', nutricion: _arrozN));
      await foods.saveFood(
        const Food(nombre: 'Lejía', esAlimento: false, sinTabla: true),
      );
      final rep = await ExportRepertoire(foods, recipes)();
      final json = RepertoireCodec.encode(rep);
      expect('"sin_tabla": true'.allMatches(json).length, 1);

      final back = {
        for (final rf in RepertoireCodec.decode(json).alimentos)
          rf.alimento.nombre: rf.alimento,
      };
      expect(back['Romero seco']!.sinTabla, isTrue);
      expect(back['Romero seco']!.pendiente, isFalse);
      expect(back['Arroz']!.sinTabla, isFalse);
      expect(back['Lejía']!.sinTabla, isFalse);

      // Un archivo anterior no lo trae: queda pendiente como siempre.
      final viejo = RepertoireCodec.decode(
        '{"formato": "cal_counter/repertorio", "version": 1, '
        '"alimentos": [{"nombre": "Romero seco"}]}',
      );
      expect(viejo.alimentos.single.alimento.sinTabla, isFalse);
      expect(viejo.alimentos.single.alimento.pendiente, isTrue);
    });

    test('al importar rellena el hueco, pero no pisa la marca', () async {
      // Local: «Romero seco» vacío (pendiente) y «Orégano» marcado sin tabla.
      final romeroId = await foods.saveFood(const Food(nombre: 'Romero seco'));
      final oreganoId = await foods.saveFood(
        const Food(nombre: 'Orégano', sinTabla: true),
      );
      final perejilId = await foods.saveFood(
        const Food(nombre: 'Perejil', nutricion: NutritionFacts(kcal: 36)),
      );
      const rep = Repertoire(
        alimentos: [
          RepertoireFood(alimento: Food(nombre: 'Romero seco', sinTabla: true)),
          RepertoireFood(
            alimento: Food(nombre: 'Orégano', nutricion: _arrozN),
          ),
          RepertoireFood(alimento: Food(nombre: 'Perejil', sinTabla: true)),
          RepertoireFood(alimento: Food(nombre: 'Laurel', sinTabla: true)),
        ],
      );
      final import = ImportRepertoire(foods, recipes, tx);
      final vista = await import(rep, dryRun: true);
      expect(vista.nuevos, 1);
      expect(vista.completados, 1);
      expect(vista.conflictos, 0);
      expect((await foods.getFood(romeroId))!.sinTabla, isFalse);

      await import(rep);
      final romero = (await foods.getFood(romeroId))!;
      expect(romero.sinTabla, isTrue);
      expect(romero.pendiente, isFalse);
      final oregano = (await foods.getFood(oreganoId))!;
      expect(oregano.sinTabla, isTrue);
      expect(oregano.nutricion, NutritionFacts.vacia);
      // Con datos propios no se marca: sigue con su tabla (y pendiente).
      final perejil = (await foods.getFood(perejilId))!;
      expect(perejil.sinTabla, isFalse);
      expect(perejil.nutricion.kcal, 36);
      final laurel = (await foods.findByNameAndBrand('Laurel', ''))!;
      expect(laurel.sinTabla, isTrue);
      expect(await foods.watchPendingCount().first, 1); // el perejil
    });

    test('el TSV lo lleva en una columna final (y acepta los viejos)', () {
      const rep = Repertoire(
        alimentos: [
          RepertoireFood(alimento: Food(nombre: 'Romero seco', sinTabla: true)),
          RepertoireFood(
            alimento: Food(nombre: 'Arroz', nutricion: _arrozN),
          ),
        ],
      );
      final tsv = FoodsTsvCodec.encode(rep);
      final lineas = tsv.trim().split('\n');
      expect(lineas.first.split('\t').last, 'sin_tabla');
      expect(lineas[1].split('\t').last, 'sí');
      final back = FoodsTsvCodec.decode(tsv).alimentos;
      expect(back[0].alimento.sinTabla, isTrue);
      expect(back[1].alimento.sinTabla, isFalse);

      final viejo = FoodsTsvCodec.decode(
        'uuid\tnombre\tmarca\tcategoria\tes_alimento\n'
        '\tRomero seco\t\t\t\n',
      );
      expect(viejo.alimentos.single.alimento.sinTabla, isFalse);
      final aMano = FoodsTsvCodec.decode('nombre\tsin_tabla\nLaurel\tsi\n');
      expect(aMano.alimentos.single.alimento.sinTabla, isTrue);
    });

    test('el respaldo completo la conserva', () async {
      SharedPreferences.setMockInitialValues({});
      await foods.saveFood(const Food(nombre: 'Romero seco', sinTabla: true));
      final json = await FullBackupService(db).export();
      final otra = memoryDb();
      await FullBackupService(otra).restore(json);
      final romero = await FoodRepositoryImpl(
        otra,
      ).findByNameAndBrand('Romero seco', '');
      expect(romero!.sinTabla, isTrue);

      // Un respaldo anterior (sin la columna): todos con tabla.
      final viejo = json.replaceAll(RegExp(r',\s*"sin_tabla": [01]'), '');
      expect(viejo, isNot(contains('sin_tabla')));
      await FullBackupService(otra).restore(viejo);
      final restaurado = await FoodRepositoryImpl(
        otra,
      ).findByNameAndBrand('Romero seco', '');
      expect(restaurado!.sinTabla, isFalse);
      await otra.close();
    });
  });
}

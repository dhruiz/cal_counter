import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/errors/domain_errors.dart';
import 'package:cal_counter/domain/services/ingredient_text.dart';
import 'package:cal_counter/domain/services/recipe_scaling.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

/// Escalar recetas: textos de las líneas (fracciones, rangos, kg ↔ g),
/// receta escalada (cantidades, peso final y raciones) y copia escalada
/// guardada como receta nueva.
void main() {
  String t(String texto, double factor, {bool marcar = true}) =>
      scaledIngredientText(
        texto: texto,
        factor: factor,
        marcarSinCantidad: marcar,
      );

  group('texto escalado de las líneas', () {
    test('fracciones mixtas y quebrados', () {
      expect(
        t('1½ kilogramos de papelón (para el guiso)', 0.01),
        '15 g de papelón (para el guiso)',
      );
      expect(t('4½ kilogramos de pollo', 0.01), '45 g de pollo');
      expect(t('1/2 kg de carne', 0.5), '250 g de carne');
      expect(t('1 y 1/2 tazas de harina', 2), '3 tazas de harina');
      expect(t('1 1/2 tazas de harina', 2), '3 tazas de harina');
      expect(t('½ cebolla', 2), '1 cebolla');
    });

    test('kg ↔ g y L ↔ ml al cruzar 1 kg / 1 L', () {
      expect(t('1,8 kilogramos de ajoporro', 0.01), '18 g de ajoporro');
      expect(t('1,8 kilogramos de ajoporro', 2), '3,6 kilogramos de ajoporro');
      expect(t('1 kilogramo de harina', 2), '2 kilogramos de harina');
      expect(t('2 kilogramos de harina', 0.5), '1 kilogramo de harina');
      expect(t('500 gramos de arroz', 4), '2 kg de arroz');
      expect(t('500 gramos de arroz', 0.5), '250 gramos de arroz');
      expect(t('12 litros de agua', 0.01), '120 ml de agua');
      expect(t('750 ml de leche', 2), '1,5 L de leche');
      expect(t('1,5kg de patatas', 0.5), '750 g de patatas');
      expect(t('1000 gr. de harina', 0.5), '500 gr. de harina');
      expect(t('600 gr. de harina', 2), '1,2 kg de harina');
    });

    test('rangos y palabras que empiezan por «a»', () {
      expect(t('2-3 dientes de ajo', 2), '4-6 dientes de ajo');
      expect(t('2 a 3 dientes de ajo', 2), '4 a 6 dientes de ajo');
      expect(t('2 aceitunas', 2), '4 aceitunas');
    });

    test('cantidades entre paréntesis y al final', () {
      expect(
        t('120 gramos de harina de maíz (1 taza, para el guiso)', 0.5),
        '60 gramos de harina de maíz (0,5 taza, para el guiso)',
      );
      expect(
        t('Harina de maíz (120 gramos)', 2),
        'Harina de maíz (240 gramos)',
      );
      expect(t('Harina 200 g', 2), 'Harina 400 g');
      // Un paréntesis que no es una cantidad no se toca.
      expect(
        t('7,5 ml de vino (1/100 de botella de 750 ml, para el guiso)', 2),
        '15 ml de vino (1/100 de botella de 750 ml, para el guiso)',
      );
    });

    test('líneas sin cantidad y cantidades muy pequeñas', () {
      expect(t('Vinagre al gusto', 2), 'Vinagre al gusto (×2)');
      expect(t('Vinagre al gusto', 2, marcar: false), 'Vinagre al gusto');
      expect(t('Sal (×2)', 0.5), 'Sal');
      expect(t('Sal (×2)', 2), 'Sal (×4)');
      expect(t('0,2 g de azafrán', 0.01), '0,002 g de azafrán');
    });

    test('líneas vinculadas', () {
      // Texto importado y vinculado después: se conservan sus notas.
      expect(
        scaledIngredientText(
          texto: '4 kilogramos de carne de res (para el guiso)',
          factor: 0.01,
          nombreAlimento: 'Carne de res, cruda',
          cantidad: 4000,
          unidad: 'g',
        ),
        '40 g de carne de res (para el guiso)',
      );
      expect(
        scaledIngredientText(
          texto: '3 tazas de aceite de onoto (para el guiso)',
          factor: 0.01,
          nombreAlimento: 'Aceite',
          cantidad: 3,
          unidad: 'taza',
        ),
        '0,03 tazas de aceite de onoto (para el guiso)',
      );
      // El texto dice otra cantidad que la guardada: se rehace.
      expect(
        scaledIngredientText(
          texto: '4 kilogramos de carne',
          factor: 0.01,
          nombreAlimento: 'Carne de res',
          cantidad: 3000,
          unidad: 'g',
        ),
        '30 g de carne de res',
      );
      // Línea generada por la app: se rehace con el plural correcto.
      expect(
        scaledIngredientText(
          texto: '2 dientes de ajo',
          factor: 0.5,
          nombreAlimento: 'Ajo',
          cantidad: 2,
          unidad: 'diente',
        ),
        '1 diente de ajo',
      );
    });
  });

  group('receta escalada', () {
    const receta = Recipe(
      id: 7,
      nombre: 'Hallacas',
      porciones: 100,
      pesoFinalG: 45000,
      ingredientes: [
        RecipeIngredient(
          id: 1,
          texto: '4 kilogramos de carne de res (para el guiso)',
          alimentoId: 3,
          cantidad: 4000,
          unidad: 'g',
        ),
        RecipeIngredient(id: 2, texto: '1½ kilogramos de papelón'),
        RecipeIngredient(id: 3, texto: 'Sal al gusto'),
        RecipeIngredient(
          id: 4,
          texto: '12 cebollas (opcional)',
          alimentoId: 5,
          cantidad: 12,
          unidad: 'unidad',
          opcional: true,
        ),
      ],
    );

    test('cantidades, textos, peso final y raciones', () {
      final r = scaleRecipe(
        receta,
        0.01,
        nombres: {3: 'Carne de res', 5: 'Cebolla'},
      );
      expect(r.id, 7);
      expect(r.porciones, 1);
      expect(r.pesoFinalG, 450);
      expect(r.ingredientes.map((i) => i.texto), [
        '40 g de carne de res (para el guiso)',
        '15 g de papelón',
        'Sal al gusto',
        '0,12 cebollas (opcional)',
      ]);
      expect(r.ingredientes.map((i) => i.cantidad), [40, null, null, 0.12]);
      expect(r.ingredientes.map((i) => i.id), [1, 2, 3, 4]);
      expect(r.ingredientes.last.opcional, isTrue);
      expect(r.ingredientes.first.alimentoId, 3);
    });

    test('ida y vuelta sin perder nada', () {
      final ida = scaleRecipe(receta, 0.01, nombres: {3: 'Carne de res'});
      final vuelta = scaleRecipe(ida, 100, nombres: {3: 'Carne de res'});
      expect(vuelta.porciones, 100);
      expect(vuelta.pesoFinalG, 45000);
      expect(vuelta.ingredientes.first.cantidad, 4000);
      expect(
        vuelta.ingredientes.first.texto,
        '4 kg de carne de res (para el guiso)',
      );
      expect(vuelta.ingredientes[1].texto, '1,5 kg de papelón');
    });

    test('raciones indicadas y factor no válido', () {
      expect(scaleRecipe(receta, 0.5, porciones: 50).porciones, 50);
      expect(
        scaleRecipe(const Recipe(nombre: 'X'), 2).porciones,
        isNull,
        reason: 'sin raciones no se inventan',
      );
      expect(() => scaleRecipe(receta, 0), throwsArgumentError);
      expect(identical(scaleRecipe(receta, 1), receta), isTrue);
    });
  });

  group('guardar como receta nueva', () {
    late AppDatabase db;
    late FoodRepositoryImpl foods;
    late RecipeRepositoryImpl recipes;
    late SaveRecipe save;
    late SaveScaledRecipeCopy copiar;
    late int arrozId, recetaId;

    setUp(() async {
      db = memoryDb();
      foods = FoodRepositoryImpl(db);
      recipes = RecipeRepositoryImpl(db);
      final tx = DriftTransactionRunner(db);
      save = SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx);
      copiar = SaveScaledRecipeCopy(foods, save);
      arrozId = await foods.saveFood(
        const Food(
          nombre: 'Arroz redondo',
          nutricion: NutritionFacts(
            kcal: 350,
            proteinas: 7,
            grasas: 1,
            carbohidratos: 78,
          ),
        ),
      );
      recetaId = await save(
        Recipe(
          nombre: 'Arroz blanco',
          porciones: 4,
          pesoFinalG: 1000,
          favorita: true,
          ingredientes: [
            RecipeIngredient(
              texto: '400 g de arroz redondo',
              alimentoId: arrozId,
              cantidad: 400,
              unidad: 'g',
            ),
            const RecipeIngredient(texto: 'Sal al gusto'),
          ],
        ),
      );
    });

    tearDown(() => db.close());

    test('copia escalada con su alimento y la original intacta', () async {
      final original = (await recipes.get(recetaId))!;
      final id = await copiar(
        original,
        factor: 0.25,
        nombre: 'Arroz blanco (1 ración)',
      );
      expect(id, isNot(recetaId));
      final copia = (await recipes.get(id))!;
      expect(copia.porciones, 1);
      expect(copia.pesoFinalG, 250);
      expect(copia.favorita, isFalse);
      expect(copia.ultimaPreparacion, isNull);
      expect(copia.ingredientes.map((i) => i.texto), [
        '100 g de arroz redondo',
        'Sal al gusto',
      ]);
      expect(copia.ingredientes.first.cantidad, 100);
      expect(copia.ingredientes.first.alimentoId, arrozId);

      // Mismas proporciones: misma tabla por 100 g.
      final fOriginal = (await foods.getFood(original.alimentoId!))!;
      final fCopia = (await foods.getFood(copia.alimentoId!))!;
      expect(fCopia.nombre, 'Arroz blanco (1 ración)');
      expect(fCopia.marca, kMarcaReceta);
      expect(fCopia.nutricion.kcal, fOriginal.nutricion.kcal);
      expect(fCopia.nutricion.kcal, 140);

      final sinTocar = (await recipes.get(recetaId))!;
      expect(sinTocar.porciones, 4);
      expect(sinTocar.ingredientes.first.cantidad, 400);
    });

    test('nombre repetido o escala no válida', () async {
      final original = (await recipes.get(recetaId))!;
      expect(
        () => copiar(original, factor: 2, nombre: 'arroz BLANCO'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => copiar(original, factor: 0, nombre: 'Otro'),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}

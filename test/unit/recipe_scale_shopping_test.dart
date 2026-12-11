import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/entities/shopping_list.dart';
import 'package:cal_counter/domain/services/ingredient_matcher.dart';
import 'package:cal_counter/domain/services/ingredient_text.dart';
import 'package:cal_counter/domain/services/package_suggestion.dart';
import 'package:cal_counter/domain/services/shopping_quantity.dart';
import 'package:cal_counter/domain/usecases/add_ingredients_to_shopping_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

void main() {
  group('texto de los ingredientes', () {
    test('línea generada desde el alimento', () {
      expect(
        ingredientLine(
          nombreAlimento: 'Arroz redondo',
          cantidad: 200,
          unidad: 'g',
          nota: 'lavado',
        ),
        '200 g de arroz redondo, lavado',
      );
      expect(
        ingredientLine(nombreAlimento: 'Ajo', cantidad: 2, unidad: 'diente'),
        '2 dientes de ajo',
      );
      expect(
        ingredientLine(nombreAlimento: 'Ajo', cantidad: 1, unidad: 'diente'),
        '1 diente de ajo',
      );
      expect(
        ingredientLine(
          nombreAlimento: 'AOVE',
          cantidad: 1.5,
          unidad: 'cucharada',
        ),
        '1,5 cucharadas de AOVE',
      );
      expect(
        ingredientLine(nombreAlimento: 'Sal', opcional: true),
        'Sal (opcional)',
      );
      expect(pluralize('nuez'), 'nueces');
      expect(pluralize('unidad'), 'unidades');
      expect(humanQuantity(1250, 'g'), '1,25 kg');
      expect(humanQuantity(1500, 'ml'), '1,5 L');
      expect(humanQuantity(750, 'g'), '750 g');
    });

    test('líneas escaladas', () {
      expect(
        scaledIngredientText(
          texto: '200 g de arroz redondo',
          factor: 1.5,
          nombreAlimento: 'Arroz redondo',
          cantidad: 200,
          unidad: 'g',
        ),
        '300 g de arroz redondo',
      );
      expect(scaledIngredientText(texto: '4 huevos', factor: 1.5), '6 huevos');
      expect(scaledIngredientText(texto: '½ cebolla', factor: 2), '1 cebolla');
      expect(scaledIngredientText(texto: 'Sal', factor: 2), 'Sal (×2)');
      expect(scaledIngredientText(texto: '4 huevos', factor: 1), '4 huevos');
    });
  });

  group('envase sugerido', () {
    const kilo = FoodPackage(
      alimentoId: 1,
      descripcion: '1 kg',
      contenido: 1000,
    );
    const medio = FoodPackage(
      alimentoId: 1,
      descripcion: '500 g',
      contenido: 500,
    );

    test('el que menos sobra; a igualdad, menos unidades', () {
      final a = suggestPackage(750, [medio, kilo])!;
      expect(a.presentacion, kilo);
      expect(a.unidades, 1);
      final b = suggestPackage(1200, [medio, kilo])!;
      expect(b.presentacion, medio);
      expect(b.unidades, 3);
      expect(suggestPackage(100, const [FoodPackage(alimentoId: 1)]), isNull);
    });
  });

  group('lista de compra desde recetas', () {
    late AppDatabase db;
    late FoodRepositoryImpl foods;
    late ShoppingListRepositoryImpl shopping;
    late AddIngredientsToShoppingList add;
    late int listaId;

    setUp(() async {
      db = memoryDb();
      foods = FoodRepositoryImpl(db);
      shopping = ShoppingListRepositoryImpl(db);
      add = AddIngredientsToShoppingList(shopping, foods);
      listaId = await shopping.createList('Semana');
    });

    tearDown(() => db.close());

    test('cantidades escaladas como mínimo y sumadas entre recetas', () async {
      final arroz = await foods.saveFood(
        const Food(nombre: 'Arroz', nutricion: NutritionFacts(kcal: 350)),
      );
      final ajo = await foods.saveFood(const Food(nombre: 'Ajo'));
      await foods.savePortion(
        FoodPortion(alimentoId: ajo, nombre: 'diente', gramos: 5),
      );
      final perejil = await foods.saveFood(const Food(nombre: 'Perejil'));

      var r = await add(
        listaId: listaId,
        factor: 2,
        ingredientes: [
          RecipeIngredient(
            texto: '200 g de arroz',
            alimentoId: arroz,
            cantidad: 200,
            unidad: 'g',
          ),
          RecipeIngredient(
            texto: '2 dientes de ajo',
            alimentoId: ajo,
            cantidad: 2,
            unidad: 'diente',
          ),
          RecipeIngredient(
            texto: '1 ramillete de perejil',
            alimentoId: perejil,
            cantidad: 1,
            unidad: 'ramillete',
          ),
          const RecipeIngredient(texto: '4 huevos'),
        ],
      );
      expect(r.anadidos, 4);
      var items = await shopping.getItems(listaId);
      final byName = {for (final i in items) i.texto: i};
      expect(byName['Arroz']!.cantidad, '400 g');
      expect(byName['Arroz']!.cantidadMinima, 400);
      expect(byName['Ajo']!.cantidadMinima, 20);
      // Sin el peso de la porción: solo texto.
      expect(byName['Perejil']!.cantidad, '2 ramilletes');
      expect(byName['Perejil']!.cantidadMinima, isNull);
      expect(byName['Huevos']!.cantidad, '8 unidades');

      // Otra receta con arroz: se suma al que ya estaba.
      r = await add(
        listaId: listaId,
        ingredientes: [
          RecipeIngredient(
            texto: '700 g de arroz',
            alimentoId: arroz,
            cantidad: 700,
            unidad: 'g',
          ),
        ],
      );
      expect(r.anadidos, 0);
      expect(r.actualizados, 1);
      items = await shopping.getItems(listaId);
      final a = items.singleWhere((i) => i.alimentoId == arroz);
      expect(a.cantidadMinima, 1100);
      expect(a.cantidad, '1,1 kg');
    });

    Future<Map<String, ShoppingItem>> porNombre() async => {
      for (final i in await shopping.getItems(listaId)) i.texto: i,
    };

    test('los ingredientes repetidos se suman en un artículo, en medidas que '
        'se compran', () async {
      final r = await add(
        listaId: listaId,
        ingredientes: const [
          RecipeIngredient(
            texto: '3 tazas de aceite de girasol (para la masa)',
          ),
          RecipeIngredient(texto: '1 kg de harina de maíz'),
          RecipeIngredient(texto: '2 cucharadas soperas de onoto'),
          RecipeIngredient(texto: '3 dientes de ajo'),
          RecipeIngredient(texto: '1 pizca de sal'),
          RecipeIngredient(texto: '1 libra de carne de cerdo'),
          RecipeIngredient(texto: '1 lata de alcaparras'),
          RecipeIngredient(
            texto: '6 tazas de aceite de girasol, para el sofrito',
          ),
          RecipeIngredient(texto: '500 g de harina de maíz para la masa'),
          RecipeIngredient(texto: '1 cucharada de onoto'),
          RecipeIngredient(texto: '2 dientes de ajo'),
          RecipeIngredient(texto: 'Sal al gusto'),
        ],
      );
      expect(r.anadidos, 7);
      expect(r.actualizados, 0);
      final items = await porNombre();
      expect(items.keys, {
        'Aceite de girasol',
        'Harina de maíz',
        'Onoto',
        'Ajo',
        'Sal',
        'Carne de cerdo',
        'Alcaparras',
      });
      // 9 tazas × 250 ml.
      expect(items['Aceite de girasol']!.cantidad, '2,25 L');
      expect(items['Aceite de girasol']!.cantidadMinima, 2250);
      expect(items['Harina de maíz']!.cantidad, '1,5 kg');
      expect(items['Harina de maíz']!.cantidadMinima, 1500);
      // 3 cucharadas × 15 ml.
      expect(items['Onoto']!.cantidad, '45 ml');
      // Lo que no se puede pasar a una medida de la tienda se suma igual.
      expect(items['Ajo']!.cantidad, '5 dientes');
      expect(items['Ajo']!.cantidadMinima, isNull);
      expect(items['Sal']!.cantidad, '1 pizca');
      // Una sola línea también se pasa a la medida de la tienda...
      expect(items['Carne de cerdo']!.cantidad, '453,6 g');
      // ... salvo si no tiene equivalencia.
      expect(items['Alcaparras']!.cantidad, '1 lata');
    });

    test('medidas de cocina sueltas y escaladas', () async {
      await add(
        listaId: listaId,
        factor: 2,
        ingredientes: const [
          RecipeIngredient(texto: '½ taza de vinagre'),
          RecipeIngredient(texto: '1 cdta de comino'),
          RecipeIngredient(texto: '1 galón de agua'),
          RecipeIngredient(texto: '8 onzas de queso'),
          RecipeIngredient(texto: '3 huevos'),
          RecipeIngredient(texto: '2 huevos'),
        ],
      );
      final items = await porNombre();
      expect(items['Vinagre']!.cantidad, '250 ml');
      expect(items['Comino']!.cantidad, '10 ml');
      expect(items['Agua']!.cantidad, '7,57 L');
      expect(items['Queso']!.cantidad, '453,6 g');
      expect(items['Huevos']!.cantidad, '10 unidades');
    });

    test('un alimento vinculado junta sus líneas en su unidad, también las '
        'escritas a mano', () async {
      final leche = await foods.saveFood(
        const Food(nombre: 'Leche', unidad: FoodUnit.ml),
      );
      final harina = await foods.saveFood(const Food(nombre: 'Harina'));
      await foods.savePortion(
        FoodPortion(alimentoId: harina, nombre: 'taza', gramos: 130),
      );
      final r = await add(
        listaId: listaId,
        ingredientes: [
          RecipeIngredient(
            texto: '2 tazas de leche',
            alimentoId: leche,
            cantidad: 2,
            unidad: 'taza',
          ),
          const RecipeIngredient(texto: '1 taza de leche (para la crema)'),
          RecipeIngredient(
            texto: '2 tazas de harina',
            alimentoId: harina,
            cantidad: 2,
            unidad: 'taza',
          ),
          RecipeIngredient(
            texto: '100 g de harina',
            alimentoId: harina,
            cantidad: 100,
            unidad: 'g',
          ),
        ],
      );
      expect(r.anadidos, 2);
      final items = await porNombre();
      expect(items['Leche']!.alimentoId, leche);
      expect(items['Leche']!.cantidad, '750 ml');
      expect(items['Leche']!.cantidadMinima, 750);
      // Con el peso de su taza: 2 × 130 g + 100 g.
      expect(items['Harina']!.cantidad, '360 g');
      expect(items['Harina']!.cantidadMinima, 360);
    });

    test('se suma a lo que ya estaba en la lista; lo escrito a mano no se '
        'toca', () async {
      // De una versión anterior: tazas sin cantidad mínima.
      await shopping.addItem(
        ShoppingItem(
          listaId: listaId,
          texto: 'Aceite de girasol',
          cantidad: '3 tazas',
        ),
      );
      await shopping.addItem(
        ShoppingItem(listaId: listaId, texto: 'Cebollas', cantidad: 'un saco'),
      );
      await shopping.addItem(
        ShoppingItem(listaId: listaId, texto: 'Ajo', cantidad: '3 dientes'),
      );
      final r = await add(
        listaId: listaId,
        ingredientes: const [
          RecipeIngredient(texto: '1 taza de aceite de girasol'),
          RecipeIngredient(texto: '2 cebollas'),
          RecipeIngredient(texto: '200 g de ajo'),
        ],
      );
      expect(r.anadidos, 0);
      expect(r.actualizados, 2);
      final items = await porNombre();
      expect(items['Aceite de girasol']!.cantidad, '1 L');
      expect(items['Aceite de girasol']!.cantidadMinima, 1000);
      expect(items['Cebollas']!.cantidad, 'un saco');
      expect(items['Ajo']!.cantidad, '3 dientes + 200 g');
      expect(items['Ajo']!.cantidadMinima, 200);
    });
  });

  group('cantidades de la lista', () {
    test('suma por unidad y pasa las medidas de cocina', () {
      final q = const ShoppingQuantity()
          .mas(3, 'taza')
          .mas(2, 'diente')
          .mas(1, 'cucharada')
          .mas(1, 'diente');
      expect(q.texto, '765 ml + 3 dientes');
      expect(q.metrica, (cantidad: 765.0, unidad: 'ml'));
      expect(q.enUnidad('g').texto, '765 g + 3 dientes');
      expect(
        const ShoppingQuantity().mas(500, 'g').mas(2, 'taza').metrica,
        isNull,
      );
    });

    test('lee sus propios textos y no los escritos a mano', () {
      expect(ShoppingQuantity.leer('2,25 L')!.partes, {'ml': 2250});
      expect(ShoppingQuantity.leer('750 g + 3 dientes')!.partes, {
        'g': 750,
        'diente': 3,
      });
      expect(ShoppingQuantity.leer('3 tazas')!.partes, {'ml': 750});
      expect(ShoppingQuantity.leer('1/2 kg')!.partes, {'g': 500});
      expect(ShoppingQuantity.leer('4')!.partes, {'unidad': 4});
      expect(ShoppingQuantity.leer('un saco'), isNull);
      expect(ShoppingQuantity.leer('2 bandejas'), isNull);
      expect(ShoppingQuantity.leer('2-3 dientes'), isNull);
    });

    test('nombre del artículo sin las notas de la receta', () {
      expect(
        shoppingItemName('Aceite de girasol, para el sofrito'),
        'Aceite de girasol',
      );
      expect(shoppingItemName('Cebolla para la masa'), 'Cebolla');
      expect(
        shoppingItemName('Aceite de girasol para freír'),
        'Aceite de girasol',
      );
      expect(shoppingItemName('Perejil para decorar'), 'Perejil');
      // Sin artículo es parte del producto.
      expect(shoppingItemName('Harina para arepas'), 'Harina para arepas');
      expect(shoppingItemKey('Huevos'), shoppingItemKey('huevo'));
    });

    test('adjetivos de la unidad y galones', () {
      final onoto = parseIngredientLine('2 cucharadas soperas de onoto');
      expect(onoto.nombre, 'Onoto');
      expect(onoto.cantidad, '2 cucharadas soperas');
      final agua = parseIngredientLine('2 galones de agua');
      expect(agua.nombre, 'Agua');
      expect(agua.cantidad, '2 galones');
    });
  });
}

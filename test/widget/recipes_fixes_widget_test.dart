import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/cooking_pot_repository_impl.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/cooking_pot.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/cooking_pots_view.dart';
import 'package:cal_counter/presentation/views/food_detail_view.dart';
import 'package:cal_counter/presentation/views/food_form_view.dart';
import 'package:cal_counter/presentation/views/recipe_detail_view.dart';
import 'package:cal_counter/presentation/views/recipe_form_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

NutritionFacts _n(double kcal, double p, double g, double c) =>
    NutritionFacts(kcal: kcal, proteinas: p, grasas: g, carbohidratos: c);

/// Formulario de recetas que lleva al campo que falta, recipientes de cocina
/// (gestión y elección antes de cocinar) y ficha del alimento de una receta.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late RecipeRepositoryImpl recipes;
  late ShoppingListRepositoryImpl shopping;
  late int arrozId, aceiteId, recetaId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    recipes = RecipeRepositoryImpl(db);
    shopping = ShoppingListRepositoryImpl(db);
    arrozId = await foods.saveFood(
      Food(nombre: 'Arroz redondo', nutricion: _n(350, 7, 1, 78)),
    );
    aceiteId = await foods.saveFood(
      Food(
        nombre: 'Aceite de oliva',
        unidad: FoodUnit.ml,
        nutricion: _n(900, 0, 100, 0),
      ),
    );
    final tx = DriftTransactionRunner(db);
    recetaId =
        await SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx)(
          Recipe(
            nombre: 'Arroz blanco',
            porciones: 2,
            elaboracion: 'Hervir el arroz.',
            ingredientes: [
              RecipeIngredient(
                texto: '200 g de arroz redondo',
                alimentoId: arrozId,
                cantidad: 200,
                unidad: 'g',
              ),
              RecipeIngredient(
                texto: '10 ml de aceite de oliva',
                alimentoId: aceiteId,
                cantidad: 10,
                unidad: 'ml',
              ),
            ],
          ),
        );
  });

  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(393 * 3, 851 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  /// El widget está dentro de la pantalla (no tapado ni desplazado fuera).
  void expectOnScreen(WidgetTester tester, Finder f) {
    final rect = tester.getRect(f);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(851));
  }

  testWidgets('receta: guardar sin datos lleva al primer campo que falta', (
    tester,
  ) async {
    await pumpApp(tester, const RecipeFormView());
    final nombre = find.widgetWithText(TextFormField, 'Nombre de la receta *');
    // Abajo del todo, donde está «Guardar receta».
    await tester.scrollUntilVisible(
      find.text('Guardar receta'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.getRect(nombre).bottom, lessThan(0));
    await tester.tap(find.text('Guardar receta'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un nombre'), findsOneWidget);
    expect(find.text('Añade al menos un ingrediente'), findsOneWidget);
    expectOnScreen(tester, nombre);

    // Con nombre (repetido) sigue señalando el nombre.
    await tester.enterText(nombre, 'arroz BLANCO');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Guardar receta'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Guardar receta'));
    await tester.pumpAndSettle();
    expect(find.text('Ya tienes una receta con ese nombre'), findsOneWidget);
    expectOnScreen(tester, nombre);

    // Con un nombre nuevo, el primero que falta son los ingredientes.
    await tester.enterText(nombre, 'Arroz con leche');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Guardar receta'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Guardar receta'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un nombre'), findsNothing);
    expectOnScreen(tester, find.text('Añade al menos un ingrediente'));
    expect(
      (await tester.runAsync(() => recipes.getAll()))!.map((r) => r.nombre),
      ['Arroz blanco'],
    );
    await unmount(tester);
  });

  testWidgets('recipientes de cocina: añadir, editar y borrar', (tester) async {
    await pumpApp(tester, const CookingPotsView());
    expect(find.text('Sin recipientes guardados'), findsOneWidget);
    await tester.tap(find.text('Nuevo recipiente'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('olla_nombre')), 'Olla grande');
    await tester.enterText(find.byKey(const Key('olla_gramos')), '1240');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Olla grande'), findsOneWidget);
    expect(find.text('Vacío: 1240 g'), findsOneWidget);

    // Renombrar sustituye al anterior.
    await tester.tap(find.text('Olla grande'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('olla_nombre')), 'Olla roja');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Olla grande'), findsNothing);
    var pots = (await tester.runAsync(CookingPotRepositoryImpl().getAll))!;
    expect(pots, [const CookingPot(nombre: 'Olla roja', gramos: 1240)]);

    await tester.tap(find.byTooltip('Borrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();
    expect(find.text('Sin recipientes guardados'), findsOneWidget);
    pots = (await tester.runAsync(CookingPotRepositoryImpl().getAll))!;
    expect(pots, isEmpty);
    await unmount(tester);
  });

  testWidgets('cocinar: se elige la olla antes de empezar y al pesar se '
      'descuenta sola', (tester) async {
    await pumpApp(tester, RecipeDetailView(recipeId: recetaId));
    // La fuente de los tests es más ancha que la real: barra inferior del
    // modo cocina con sitio.
    tester.view.physicalSize = const Size(480 * 3, 851 * 3);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    // Primero las raciones; después, el recipiente.
    expect(find.text('¿Cuántas raciones?'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('¿En qué recipiente vas a cocinar?'), findsOneWidget);
    await tester.tap(find.text('Pesar un recipiente nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('olla_nombre')), 'Cazo');
    await tester.enterText(find.byKey(const Key('olla_gramos')), '800');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar a cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('Recipiente: Cazo · 800 g'), findsOneWidget);

    // Hasta la última página.
    for (var i = 0; i < 6 && find.text('Cerrar').evaluate().isEmpty; i++) {
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Pesar la preparación'));
    await tester.pumpAndSettle();
    final tara = tester.widget<TextField>(find.byKey(const Key('peso_olla')));
    expect(tara.controller!.text, '800');
    await tester.enterText(find.byKey(const Key('peso_total')), '1300');
    await tester.pump();
    expect(find.text('Peso de la preparación: 500 g'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final r = (await tester.runAsync(() => recipes.get(recetaId)))!;
    expect(r.pesoFinalG, 500);
    await unmount(tester);
  });

  testWidgets('receta: el peso final del formulario puede descontar la olla', (
    tester,
  ) async {
    final receta = (await recipes.get(recetaId))!;
    await pumpApp(tester, RecipeFormView(recipe: receta));
    await tester.scrollUntilVisible(
      find.byTooltip('Descontar la olla'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Descontar la olla'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('peso_total')), '1450');
    await tester.enterText(find.byKey(const Key('peso_olla')), '1000');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(TextFormField, 'Peso final ya cocinado (opcional)'),
      findsOneWidget,
    );
    expect(find.text('450'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('alimento de una receta: sin compras y sus ingredientes a la '
      'lista', (tester) async {
    final receta = (await recipes.get(recetaId))!;
    final alimentoId = receta.alimentoId!;
    await shopping.createList('Semana');
    await pumpApp(tester, FoodDetailView(foodId: alimentoId));
    await tester.scrollUntilVisible(
      find.text('Ingredientes a la lista'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Hasta el final de la ficha: ni compras ni presentaciones.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('Registrar compra'), findsNothing);
    expect(find.text('Presentaciones y códigos'), findsNothing);
    expect(find.text('Precios'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Ingredientes a la lista'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Ingredientes a la lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Añadir'));
    await tester.pumpAndSettle();
    // Van a la lista elegida (la existente o una nueva): solo ingredientes.
    final ids = (await tester.runAsync(
      () => db
          .customSelect('SELECT alimento_id FROM items_lista')
          .map((r) => r.readNullable<int>('alimento_id'))
          .get(),
    ))!;
    // El aceite es un básico: no va marcado por defecto.
    expect(ids, [arrozId]);
    expect(ids, isNot(contains(alimentoId)));
    await unmount(tester);
  });

  testWidgets('editar el alimento de una receta avisa en naranja', (
    tester,
  ) async {
    final receta = (await recipes.get(recetaId))!;
    final food = (await foods.getFood(receta.alimentoId!))!;
    await pumpApp(tester, FoodFormView(food: food));
    expect(
      find.textContaining(
        'Este alimento fue creado desde la receta '
        '«Arroz blanco»',
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    await unmount(tester);
  });
}

import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/inventory_repository_impl.dart';
import 'package:cal_counter/data/repositories/meal_repository_impl.dart';
import 'package:cal_counter/data/repositories/purchase_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/inventory.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/purchase.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/entities/shopping_list.dart';
import 'package:cal_counter/domain/services/stock_estimate.dart';
import 'package:cal_counter/domain/usecases/add_food_to_meal.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/food_detail_view.dart';
import 'package:cal_counter/presentation/views/foods_view.dart';
import 'package:cal_counter/presentation/views/home_stock_view.dart';
import 'package:cal_counter/presentation/views/recipe_detail_view.dart';
import 'package:cal_counter/presentation/views/shopping_list_detail_view.dart';
import 'package:cal_counter/presentation/views/shopping_lists_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// «En casa» en la interfaz: tarjeta de la ficha, recuento rápido (abrir y un
/// toque) con «Deshacer», la pantalla «En casa», las listas, el buscador y
/// lo que se anota al cocinar.

const _n = NutritionFacts(
  kcal: 340,
  proteinas: 21,
  grasas: 1,
  carbohidratos: 60,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late PurchaseRepositoryImpl purchases;
  late InventoryRepositoryImpl inventario;
  late int frijoles, bote;
  final hoy = DateTime.now();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    purchases = PurchaseRepositoryImpl(db);
    inventario = InventoryRepositoryImpl(db);
    frijoles = await foods.saveFood(
      const Food(nombre: 'Frijoles negros', nutricion: _n),
    );
    bote = await foods.savePackage(
      FoodPackage(alimentoId: frijoles, descripcion: 'Bote', contenido: 400),
    );
  });

  tearDown(() => db.close());

  Future<void> comprar(int pres, {int unidades = 1}) => purchases.addPurchase(
    Purchase(
      presentacionId: pres,
      fecha: hoy,
      precioCent: 120,
      unidades: unidades,
      establecimiento: 'Súper',
    ),
  );

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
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

  /// Desplaza la ficha hasta que [f] se vea entero.
  Future<void> mostrar(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  Future<StockEstimate> estimar(WidgetTester tester, int id) async =>
      estimateStock(
        (await tester.runAsync<FoodStockData?>(() => inventario.getFor(id)))!,
        hoy: DateTime.now(),
      );

  testWidgets('ficha: lo comprado está en casa y se cuenta con un toque', (
    tester,
  ) async {
    await tester.runAsync(() => comprar(bote, unidades: 2));
    await pumpApp(tester, FoodDetailView(foodId: frijoles));
    await mostrar(tester, find.text('Contar lo que queda'));
    expect(find.text('En casa'), findsOneWidget);
    expect(find.text('≈ 800 g (2 paquetes)'), findsOneWidget);
    expect(find.text('Estimado · sin recuento'), findsOneWidget);
    expect(find.text('Gasté uno'), findsOneWidget);

    await tester.tap(find.text('Contar lo que queda'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuántos paquetes de 400 g quedan?'), findsOneWidget);
    await tester.tap(find.text('½'));
    await tester.pumpAndSettle();
    expect(find.text('Anotado: quedan 200 g'), findsOneWidget);
    expect(find.text('≈ 200 g (½ paquete)'), findsOneWidget);
    expect(find.text('Contado hoy'), findsOneWidget);
    expect((await estimar(tester, frijoles)).cantidad, 200);

    // «Deshacer» quita el recuento.
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(find.text('≈ 800 g (2 paquetes)'), findsOneWidget);

    // «Gasté uno» resta un bote.
    await mostrar(tester, find.text('Gasté uno'));
    await tester.tap(find.text('Gasté uno'));
    await tester.pumpAndSettle();
    expect(find.text('≈ 400 g (1 paquete)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('ficha sin datos: una línea y se cuenta escribiendo', (
    tester,
  ) async {
    final arroz = await tester.runAsync(
      () => foods.saveFood(const Food(nombre: 'Arroz', nutricion: _n)),
    );
    await pumpApp(tester, FoodDetailView(foodId: arroz!));
    await mostrar(tester, find.text('Sin datos: cuenta lo que hay'));
    await tester.tap(find.widgetWithText(TextButton, 'Contar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuánto queda?'), findsOneWidget);
    expect(find.text('Se acabó'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('stock_otra_cantidad')),
      '750',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    await mostrar(tester, find.text('≈ 750 g'));
    expect(find.text('Contado hoy'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('«En casa»: lo que se acaba arriba y a la lista', (tester) async {
    final arroz = (await tester.runAsync(
      () => foods.saveFood(const Food(nombre: 'Arroz', nutricion: _n)),
    ))!;
    final paquete = (await tester.runAsync(
      () => foods.savePackage(
        FoodPackage(alimentoId: arroz, descripcion: 'Paquete', contenido: 1000),
      ),
    ))!;
    await tester.runAsync(() async {
      await comprar(bote);
      await comprar(paquete);
      // Los frijoles se acabaron (comidos).
      final meals = MealRepositoryImpl(db);
      final meal = await meals.createMeal('Comida_1', hoy);
      await AddFoodToMeal(meals)(
        mealId: meal,
        food: (await foods.getFood(frijoles))!,
        quantity: 400,
      );
    });
    await pumpApp(tester, const HomeStockView());
    expect(find.text('Se acaba (1)'), findsOneWidget);
    expect(find.text('Frijoles negros'), findsOneWidget);
    expect(find.textContaining('Se acabó'), findsOneWidget);
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.textContaining('≈ 1 kg (1 paquete)'), findsOneWidget);

    // Buscar.
    await tester.enterText(find.byType(TextField), 'arr');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Frijoles negros'), findsNothing);
    expect(find.text('Arroz'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Lo que se acaba, a la lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Añadir'));
    await tester.pumpAndSettle();
    final shopping = ShoppingListRepositoryImpl(db);
    final listas = (await tester.runAsync(() => shopping.watchLists().first))!;
    final items = (await tester.runAsync(
      () => shopping.getItems(listas.single.id!),
    ))!;
    expect(items.single.alimentoId, frijoles);
    await unmount(tester);
  });

  testWidgets('tocar un alimento de «En casa» lo cuenta', (tester) async {
    await tester.runAsync(() => comprar(bote, unidades: 3));
    await pumpApp(tester, const HomeStockView());
    await tester.tap(find.text('Frijoles negros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se acabó').last);
    await tester.pumpAndSettle();
    expect(find.text('Anotado: se acabó'), findsOneWidget);
    expect(find.text('Se acaba (1)'), findsOneWidget);
    expect((await estimar(tester, frijoles)).agotado, isTrue);
    await unmount(tester);
  });

  testWidgets('listas y buscador: «En casa ≈ …» si se sigue', (tester) async {
    final shopping = ShoppingListRepositoryImpl(db);
    final arroz = (await tester.runAsync(
      () => foods.saveFood(const Food(nombre: 'Arroz', nutricion: _n)),
    ))!;
    final lista = (await tester.runAsync(() async {
      await comprar(bote, unidades: 2);
      final id = await shopping.createList('Semana');
      await shopping.addItem(
        ShoppingItem(listaId: id, alimentoId: frijoles, texto: 'Frijoles'),
      );
      await shopping.addItem(
        ShoppingItem(listaId: id, alimentoId: arroz, texto: 'Arroz'),
      );
      return id;
    }))!;
    await pumpApp(tester, ShoppingListDetailView(listaId: lista));
    expect(find.text('En casa: ≈ 800 g (2 paquetes)'), findsOneWidget);
    // El arroz no se sigue (ni compras ni recuentos): sin línea.
    expect(find.textContaining('En casa:'), findsOneWidget);
    await unmount(tester);

    await pumpApp(tester, const FoodsView());
    expect(find.text('En casa: ≈ 800 g (2 paquetes)'), findsOneWidget);
    await unmount(tester);

    // La pestaña Compras resume «En casa».
    await pumpApp(tester, const ShoppingListsView());
    expect(find.text('En casa'), findsOneWidget);
    expect(find.text('1 alimentos · nada se está acabando'), findsOneWidget);
    await tester.tap(find.text('En casa'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeStockView), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('cocinar: se anota lo gastado y el plato que queda', (
    tester,
  ) async {
    final recetaId = (await tester.runAsync(() async {
      await comprar(bote, unidades: 2);
      final recipes = RecipeRepositoryImpl(db);
      final tx = DriftTransactionRunner(db);
      return SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx)(
        Recipe(
          nombre: 'Frijoles guisados',
          pesoFinalG: 900,
          ingredientes: [
            RecipeIngredient(
              texto: '400 g de frijoles negros',
              alimentoId: frijoles,
              cantidad: 400,
              unidad: 'g',
            ),
          ],
        ),
      );
    }))!;
    await pumpApp(tester, RecipeDetailView(recipeId: recetaId));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('La he preparado hoy'));
    await tester.pumpAndSettle();
    expect(find.text('Anotar en «En casa»'), findsOneWidget);
    expect(find.text('Frijoles negros'), findsOneWidget);
    expect(find.text('400 g'), findsOneWidget);
    expect(find.text('Guardar en casa: Frijoles guisados'), findsOneWidget);
    expect(find.text('900 g'), findsOneWidget);
    await tester.tap(find.text('Anotar'));
    await tester.pumpAndSettle();
    expect(find.text('Preparada hoy y anotada en «En casa»'), findsOneWidget);

    expect((await estimar(tester, frijoles)).cantidad, 400);
    final receta = (await tester.runAsync(
      () => RecipeRepositoryImpl(db).get(recetaId),
    ))!;
    final plato = await estimar(tester, receta.alimentoId!);
    expect(plato.cantidad, 900);
    expect(plato.esPlato, isTrue);
    final d = (await tester.runAsync(() => inventario.getFor(frijoles)))!;
    expect(d.movimientos.single.tipo, InventoryMovementType.receta);
    expect(d.movimientos.single.recetaId, recetaId);

    // «Deshacer» lo quita todo.
    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect((await estimar(tester, frijoles)).cantidad, 800);
    await unmount(tester);
  });
}

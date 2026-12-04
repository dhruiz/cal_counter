import 'package:cal_counter/data/backup/full_backup.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/inventory_repository_impl.dart';
import 'package:cal_counter/data/repositories/meal_repository_impl.dart';
import 'package:cal_counter/data/repositories/purchase_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/inventory.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/purchase.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/services/stock_estimate.dart';
import 'package:cal_counter/domain/usecases/add_food_to_meal.dart';
import 'package:cal_counter/domain/usecases/inventory.dart';
import 'package:cal_counter/domain/usecases/purge_old_purchases.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Inventario de casa sobre la base de datos: compras y lo comido se leen de
/// sus tablas, recuentos, gastos, recetas cocinadas, el traspaso de lo comido
/// al vaciar el día, la consolidación al purgar y el respaldo.

const _n = NutritionFacts(
  kcal: 340,
  proteinas: 21,
  grasas: 1,
  carbohidratos: 60,
);

void main() {
  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late PurchaseRepositoryImpl purchases;
  late InventoryRepositoryImpl inventario;
  late MealRepositoryImpl meals;
  late DriftTransactionRunner tx;
  late int frijoles, bote;
  final hoy = DateTime(2026, 12, 4, 18);

  setUp(() async {
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    purchases = PurchaseRepositoryImpl(db);
    inventario = InventoryRepositoryImpl(db);
    meals = MealRepositoryImpl(db);
    tx = DriftTransactionRunner(db);
    frijoles = await foods.saveFood(
      const Food(nombre: 'Frijoles negros', nutricion: _n),
    );
    bote = await foods.savePackage(
      FoodPackage(alimentoId: frijoles, descripcion: 'Bote', contenido: 400),
    );
  });

  tearDown(() => db.close());

  Future<int> comprar(DateTime fecha, {int unidades = 1, int? pres}) =>
      purchases.addPurchase(
        Purchase(
          presentacionId: pres ?? bote,
          fecha: fecha,
          precioCent: 120,
          unidades: unidades,
          establecimiento: 'Súper',
        ),
      );

  Future<StockEstimate> estimar(int id, {DateTime? en}) async =>
      estimateStock((await inventario.getFor(id))!, hoy: en ?? hoy);

  Future<void> comer(int alimentoId, double g, DateTime fecha) async {
    final meal = await meals.createMeal('Comida_1', fecha);
    final food = (await foods.getFood(alimentoId))!;
    await AddFoodToMeal(meals)(mealId: meal, food: food, quantity: g);
  }

  test('lo comprado entra solo y lo apuntado en el contador resta', () async {
    await comprar(DateTime(2026, 12, 1), unidades: 2);
    final todos = await inventario.getAll();
    expect(todos.map((d) => d.alimento.nombre), ['Frijoles negros']);
    expect((await estimar(frijoles)).cantidad, 800);

    await comer(frijoles, 150, DateTime(2026, 12, 3));
    final e = await estimar(frijoles);
    expect(e.cantidad, 650);
    expect(e.seguido, isTrue);
  });

  test('editar o borrar la compra (o lo comido) se refleja solo', () async {
    final c = await comprar(DateTime(2026, 12, 1));
    await comer(frijoles, 100, DateTime(2026, 12, 2));
    expect((await estimar(frijoles)).cantidad, 300);
    final compra = (await purchases.getPurchase(c))!;
    await purchases.updatePurchase(compra.copyWith(unidades: 3));
    expect((await estimar(frijoles)).cantidad, 1100);
    final item = (await meals.getMealItems(
      (await meals.getMealsByDate(DateTime(2026, 12, 2))).single.id!,
    )).single;
    await meals.deleteMealItem(item.id!);
    expect((await estimar(frijoles)).cantidad, 1200);
  });

  test('vaciar el día guarda lo comido; borrarlo a mano, no', () async {
    await comprar(DateTime(2026, 12, 1), unidades: 3);
    await comer(frijoles, 100, DateTime(2026, 12, 2));
    await comer(frijoles, 50, DateTime(2026, 12, 2));
    await comer(frijoles, 200, DateTime(2026, 12, 3));
    await meals.clearMealsAndItems();
    final d = (await inventario.getFor(frijoles))!;
    expect(d.comido, isEmpty);
    expect(
      d.movimientos.map((m) => (m.tipo, m.cantidad, m.fecha.day)),
      unorderedEquals([
        (InventoryMovementType.comida, -150.0, 2),
        (InventoryMovementType.comida, -200.0, 3),
      ]),
    );
    expect((await estimar(frijoles)).cantidad, 850);
  });

  test('recuento, «Gasté uno» y deshacer', () async {
    await comprar(DateTime(2026, 11, 20), unidades: 4);
    await comprar(DateTime(2026, 12, 4));
    // Hoy: comprado un bote y contados 2 (el de hoy ya está en casa).
    final rec = await RecountStock(inventario)(
      alimentoId: frijoles,
      cantidad: 800,
      ahora: hoy,
    );
    var e = await estimar(frijoles);
    expect(e.cantidad, 800);
    expect(e.fiabilidad, StockReliability.alta);
    expect(e.ultimoRecuento, DateTime(2026, 12, 4));

    // Después de contar se come algo: resta del recuento.
    await comer(frijoles, 100, DateTime(2026, 12, 4));
    expect((await estimar(frijoles)).cantidad, 700);

    final gasto = await SpendStock(inventario)(
      alimentoId: frijoles,
      ahora: hoy,
    );
    expect((await estimar(frijoles)).cantidad, 300);
    await inventario.deleteMovement(gasto);
    expect((await estimar(frijoles)).cantidad, 700);

    await inventario.deleteMovement(rec);
    e = await estimar(frijoles);
    expect(e.cantidad, 1900);
    expect(e.ultimoRecuento, isNull);

    await expectLater(
      RecountStock(inventario)(alimentoId: frijoles, cantidad: -1),
      throwsA(anything),
    );
  });

  test(
    'cocinar: restan los ingredientes, suma el plato y se deshace',
    () async {
      final recipes = RecipeRepositoryImpl(db);
      final lentejas = await foods.saveFood(
        const Food(
          nombre: 'Lentejas',
          marca: 'Receta',
          tipo: FoodType.preparado,
          nutricion: _n,
        ),
      );
      final receta = await recipes.save(
        Recipe(
          nombre: 'Lentejas',
          alimentoId: lentejas,
          ingredientes: [
            RecipeIngredient(
              texto: '400 g de frijoles',
              alimentoId: frijoles,
              cantidad: 400,
              unidad: 'g',
            ),
          ],
        ),
      );
      await comprar(DateTime(2026, 12, 1), unidades: 2);
      final grupo = await RegisterCooking(inventario, tx)(
        recetaId: receta,
        ingredientes: [
          CookedAmount(
            alimentoId: frijoles,
            cantidad: 400,
            unidad: ContentUnit.g,
          ),
        ],
        plato: CookedAmount(
          alimentoId: lentejas,
          cantidad: 1100,
          unidad: ContentUnit.g,
        ),
        ahora: hoy,
      );
      expect(grupo, isNotNull);
      expect((await estimar(frijoles)).cantidad, 400);
      final plato = await estimar(lentejas);
      expect(plato.seguido, isTrue);
      expect(plato.esPlato, isTrue);
      expect(plato.cantidad, 1100);

      // Comer el plato resta del plato, no de los frijoles.
      await comer(lentejas, 300, DateTime(2026, 12, 4));
      expect((await estimar(lentejas)).cantidad, 800);
      expect((await estimar(frijoles)).cantidad, 400);

      // Borrar la receta conserva lo cocinado (sin la receta).
      await recipes.delete(receta);
      final d = (await inventario.getFor(lentejas))!;
      expect(d.movimientos.single.recetaId, isNull);

      await UndoCooking(inventario)(grupo!);
      expect((await estimar(frijoles)).cantidad, 800);
      expect((await inventario.getFor(lentejas))!.movimientos, isEmpty);

      // Sin nada que anotar no se registra nada.
      expect(
        await RegisterCooking(inventario, tx)(ingredientes: const []),
        isNull,
      );
    },
  );

  test('ajustes: dejar de seguir y mínimo', () async {
    await comprar(DateTime(2026, 12, 1));
    await inventario.saveSettings(
      InventorySettings(alimentoId: frijoles, seguir: false),
    );
    expect((await estimar(frijoles)).oculto, isTrue);
    await inventario.saveSettings(
      InventorySettings(
        alimentoId: frijoles,
        minimo: 500,
        unidadMinimo: ContentUnit.g,
      ),
    );
    final e = await estimar(frijoles);
    expect(e.seguido, isTrue);
    expect(e.minimo, 500);
    expect(e.quedaPoco, isTrue);
  });

  test('borrar el alimento borra su inventario', () async {
    final arroz = await foods.saveFood(
      const Food(nombre: 'Arroz', nutricion: _n),
    );
    await RecountStock(inventario)(
      alimentoId: arroz,
      cantidad: 1000,
      ahora: hoy,
    );
    await inventario.saveSettings(InventorySettings(alimentoId: arroz));
    await foods.deleteFood(arroz);
    expect(await inventario.getFor(arroz), isNull);
    final n = await db
        .customSelect('SELECT COUNT(*) AS n FROM movimientos_inventario')
        .getSingle();
    expect(n.read<int>('n'), 0);
  });

  test('purgar compras antiguas no cambia lo que queda', () async {
    final consolidar = ConsolidateInventory(inventario, tx);
    final purgar = PurgeOldPurchases(purchases, inventario: consolidar, tx: tx);
    // Compras de hace 5 y 4 meses, comido entre medias y una reciente.
    await comprar(DateTime(2026, 7, 1), unidades: 3);
    await comprar(DateTime(2026, 8, 1), unidades: 2);
    await comer(frijoles, 300, DateTime(2026, 7, 15));
    await meals.clearMealsAndItems();
    await comprar(DateTime(2026, 11, 20));
    await comer(frijoles, 100, DateTime(2026, 11, 25));
    final antes = (await estimar(frijoles)).cantidad;
    expect(antes, 2000 - 300 + 400 - 100);

    final borradas = await purgar(now: hoy);
    // Las de julio y agosto (la última del bote es la de noviembre).
    expect(borradas, 2);
    expect((await estimar(frijoles)).cantidad, antes);
    final d = (await inventario.getFor(frijoles))!;
    expect(d.movimientos.single.tipo, InventoryMovementType.saldo);
    expect(d.movimientos.single.cantidad, 1700);
    expect(d.movimientos.single.fecha, DateTime(2026, 9, 4));

    // Volver a purgar no cambia nada (ni reescribe el saldo).
    await purgar(now: hoy);
    final otra = (await inventario.getFor(frijoles))!;
    expect(otra.movimientos.single.id, d.movimientos.single.id);
    expect((await estimar(frijoles)).cantidad, antes);
  });

  test('la consolidación respeta un recuento posterior al corte', () async {
    await comprar(DateTime(2026, 6, 1), unidades: 2);
    await SpendStock(inventario)(
      alimentoId: frijoles,
      ahora: DateTime(2026, 6, 10),
    );
    await RecountStock(inventario)(
      alimentoId: frijoles,
      cantidad: 300,
      ahora: DateTime(2026, 10, 1),
    );
    await ConsolidateInventory(inventario, tx)(DateTime(2026, 9, 4));
    final d = (await inventario.getFor(frijoles))!;
    // El gasto (anterior al recuento) se borra; el recuento queda.
    expect(d.movimientos.single.tipo, InventoryMovementType.recuento);
    expect((await estimar(frijoles)).cantidad, 300);
  });

  test('watchAll emite de nuevo con cada cambio', () async {
    final stream = inventario.watchAll();
    final emisiones = <int>[];
    final sub = stream.listen((l) => emisiones.add(l.length));
    await pumpEventQueue();
    await comprar(DateTime(2026, 12, 1));
    await pumpEventQueue();
    await sub.cancel();
    expect(emisiones.first, 0);
    expect(emisiones.last, 1);
  });

  test('el respaldo completo lleva el inventario', () async {
    SharedPreferences.setMockInitialValues({});
    await comprar(DateTime(2026, 12, 1));
    await RecountStock(inventario)(
      alimentoId: frijoles,
      cantidad: 200,
      ahora: hoy,
    );
    await inventario.saveSettings(
      InventorySettings(alimentoId: frijoles, minimo: 100),
    );
    final json = await FullBackupService(db).export();
    expect(FullBackupService.inspect(json)['movimientos_inventario'], 1);

    final otra = memoryDb();
    addTearDown(otra.close);
    await FullBackupService(otra).restore(json);
    final inv = InventoryRepositoryImpl(otra);
    final d = (await inv.getFor(frijoles))!;
    expect(d.movimientos.single.tipo, InventoryMovementType.recuento);
    expect(d.ajustes!.minimo, 100);
    expect(estimateStock(d, hoy: hoy).cantidad, 200);
  });
}

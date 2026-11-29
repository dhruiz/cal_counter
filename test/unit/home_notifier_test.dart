import 'dart:async';

import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/meal_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/meal_item.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/repositories/meal_repository.dart';
import 'package:cal_counter/domain/usecases/add_food_to_meal.dart';
import 'package:cal_counter/presentation/providers/home_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_db.dart';

/// Repositorio cuyo día falla al observarlo mientras [fail] sea true.
class _FailingRepo implements MealRepository {
  bool fail = true;

  @override
  Stream<List<MealWithItems>> watchDay(DateTime date) => fail
      ? Stream.error(StateError('BD no disponible'))
      : Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Deja correr las consultas de Drift (en memoria, pero asíncronas).
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late AppDatabase db;
  late MealRepositoryImpl repo;

  setUp(() {
    db = memoryDb();
    repo = MealRepositoryImpl(db);
  });

  tearDown(() => db.close());

  test('syncToday cambia al día actual si la app siguió abierta pasada la '
      'medianoche (antes la fecha quedaba fija)', () async {
    final mealId = await repo.createMeal('Comida_1', DateTime(2024, 3, 11));
    await repo.addItemToMeal(
      MealItem(
        mealId: mealId,
        alimento: 'Pan',
        cantidad: 50,
        grasas: 1,
        carbohidratos: 25,
        proteinas: 4,
        kcal: 130,
      ),
    );

    var now = DateTime(2024, 3, 10, 23, 50);
    final notifier = HomeNotifier(repo, now: () => now);
    addTearDown(notifier.dispose);
    await settle();
    expect(notifier.state.selectedDate, DateTime(2024, 3, 10));
    expect(notifier.state.meals, isEmpty);

    expect(await notifier.syncToday(), isFalse); // mismo día: nada

    now = DateTime(2024, 3, 11, 8, 0);
    expect(await notifier.syncToday(), isTrue);
    await settle();
    expect(notifier.state.selectedDate, DateTime(2024, 3, 11));
    expect(notifier.state.meals.single.id, mealId);
    expect(notifier.state.totalKcal, 130);
  });

  test('un error de carga no deja el indicador girando para siempre', () async {
    final failing = _FailingRepo();
    final notifier = HomeNotifier(failing);
    addTearDown(notifier.dispose);
    await settle();
    expect(notifier.state.isLoading, isFalse);
    expect(notifier.state.error, isNotNull);

    failing.fail = false;
    await notifier.refresh(); // "Reintentar"
    await settle();
    expect(notifier.state.error, isNull);
    expect(notifier.state.isLoading, isFalse);
  });

  test('deleteMeals borra todas las comidas del día y el estado se '
      'actualiza solo', () async {
    final today = DateTime(2024, 5, 1);
    final a = await repo.createMeal('Comida_1', today);
    final b = await repo.createMeal('Comida_2', today);
    final notifier = HomeNotifier(repo, now: () => today);
    addTearDown(notifier.dispose);
    await settle();
    expect(notifier.state.meals, hasLength(2));

    await notifier.deleteMeals([a, b]);
    await settle();
    expect(notifier.state.meals, isEmpty);
    expect(await repo.getMealsByDate(today), isEmpty);
  });

  test('saturadas, azúcares y sal: se guardan escalados, null se mantiene y '
      'el día suma solo los conocidos', () async {
    final today = DateTime(2024, 6, 1);
    final mealId = await repo.createMeal('Comida_1', today);
    final add = AddFoodToMeal(repo);
    const yogur = Food(
      nombre: 'Yogur',
      nutricion: NutritionFacts(
        kcal: 60,
        proteinas: 4,
        grasas: 3,
        grasasSaturadas: 2,
        carbohidratos: 5,
        azucares: 4.5,
        sal: 0.1,
      ),
    );
    const pan = Food(
      nombre: 'Pan',
      nutricion: NutritionFacts(
        kcal: 250,
        proteinas: 8,
        grasas: 1,
        carbohidratos: 50,
        sal: 1.2,
      ),
    );
    await add(mealId: mealId, food: yogur, quantity: 125);
    await add(mealId: mealId, food: pan, quantity: 50);

    final items = await repo.getMealItems(mealId);
    expect(items[0].grasasSaturadas, closeTo(2.5, 1e-9));
    expect(items[0].azucares, closeTo(5.625, 1e-9));
    expect(items[0].sal, closeTo(0.125, 1e-9));
    expect(items[1].grasasSaturadas, isNull);
    expect(items[1].azucares, isNull);
    expect(items[1].sal, closeTo(0.6, 1e-9));

    // Editar la cantidad escala también los opcionales (y null sigue null).
    await repo.updateMealItem(items[0].id!, 250);
    await repo.updateMealItem(items[1].id!, 100);
    final editados = await repo.getMealItems(mealId);
    expect(editados[0].grasasSaturadas, closeTo(5, 1e-9));
    expect(editados[1].azucares, isNull);
    expect(editados[1].sal, closeTo(1.2, 1e-9));

    final notifier = HomeNotifier(repo, now: () => today);
    addTearDown(notifier.dispose);
    await settle();
    expect(notifier.state.saturadas.total, closeTo(5, 1e-9));
    expect(notifier.state.saturadas.sinDato, 1);
    expect(notifier.state.azucares.conDato, 1);
    expect(notifier.state.sal.total, closeTo(1.45, 1e-9));
    expect(notifier.state.sal.sinDato, 0);
  });

  test('PartialTotal distingue sin datos de cero', () {
    expect(PartialTotal.of(const []).sinDatos, isFalse);
    expect(PartialTotal.of(const [null, null]).sinDatos, isTrue);
    final t = PartialTotal.of(const [1.5, null, 0]);
    expect(t.total, 1.5);
    expect(t.conDato, 2);
    expect(t.sinDato, 1);
    expect(t.sinDatos, isFalse);
  });
}

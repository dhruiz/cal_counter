import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/cook_mode_view.dart';
import 'package:cal_counter/presentation/views/recipe_detail_view.dart';
import 'package:cal_counter/presentation/widgets/recipe_scale_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Escalar una receta guardada: al cambiar las porciones en el formulario
/// (ajustar cantidades o solo el número) y desde el detalle (escribir las
/// raciones y guardar como receta nueva).
void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late RecipeRepositoryImpl recipes;
  late int arrozId, recetaId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    recipes = RecipeRepositoryImpl(db);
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
    final tx = DriftTransactionRunner(db);
    recetaId =
        await SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx)(
          Recipe(
            nombre: 'Arroz blanco',
            porciones: 2,
            pesoFinalG: 600,
            ingredientes: [
              RecipeIngredient(
                texto: '200 g de arroz redondo',
                alimentoId: arrozId,
                cantidad: 200,
                unidad: 'g',
              ),
              const RecipeIngredient(texto: '1 kilogramo de tomate'),
              const RecipeIngredient(texto: 'Sal al gusto'),
            ],
          ),
        );
  });

  tearDown(() => db.close());

  Future<void> pumpDetail(WidgetTester tester, {int? id}) async {
    tester.view.physicalSize = const Size(393 * 3, 851 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(home: RecipeDetailView(recipeId: id ?? recetaId)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<Recipe> leer(WidgetTester tester, int id) async =>
      (await tester.runAsync(() => recipes.get(id)))!;

  /// Abre el formulario, pone 1 porción y pulsa guardar.
  Future<void> cambiarPorciones(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Porciones'),
      '1',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Ajustar las cantidades?'), findsOneWidget);
    expect(find.textContaining('de 2 a 1'), findsOneWidget);
    expect(find.textContaining('(×0,5)'), findsOneWidget);
  }

  testWidgets('formulario: ajustar las cantidades a las porciones nuevas', (
    tester,
  ) async {
    await pumpDetail(tester);
    await cambiarPorciones(tester);
    await tester.tap(find.text('Ajustar cantidades'));
    await tester.pumpAndSettle();

    final r = await leer(tester, recetaId);
    expect(r.porciones, 1);
    expect(r.pesoFinalG, 300);
    expect(r.ingredientes.map((i) => i.texto), [
      '100 g de arroz redondo',
      '500 g de tomate',
      'Sal al gusto',
    ]);
    expect(r.ingredientes.first.cantidad, 100);
    expect(r.ingredientes.first.alimentoId, arrozId);
    // Vuelve al detalle, ya con la receta escalada.
    expect(find.text('1 ración'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('100 g de arroz redondo'), 200);
    // También sale en lo que falta para el cálculo (está sin vincular).
    expect(find.text('500 g de tomate'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('formulario: solo cambiar el número o cancelar', (tester) async {
    await pumpDetail(tester);
    await cambiarPorciones(tester);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    // Sigue en el formulario sin guardar.
    expect(find.text('Editar receta'), findsOneWidget);
    expect((await leer(tester, recetaId)).porciones, 2);

    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo cambiar el número'));
    await tester.pumpAndSettle();
    final r = await leer(tester, recetaId);
    expect(r.porciones, 1);
    expect(r.pesoFinalG, 600);
    expect(r.ingredientes.first.cantidad, 200);
    expect(r.ingredientes[1].texto, '1 kilogramo de tomate');
    await unmount(tester);
  });

  testWidgets('detalle: escribir las raciones y guardar como receta nueva', (
    tester,
  ) async {
    await pumpDetail(tester);
    expect(find.byKey(const Key('guardar_escalada')), findsNothing);

    // Se escribe el número en vez de pulsar «Más»/«Menos».
    await tester.tap(find.byKey(const Key('escala_receta')));
    await tester.pumpAndSettle();
    expect(find.text('La receta original es para 2 raciones.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('escala_valor')), '1');
    await tester.tap(find.widgetWithText(FilledButton, 'Aplicar'));
    await tester.pumpAndSettle();
    expect(find.text('1 ración'), findsOneWidget);
    expect(find.text('La receta original es para 2 raciones.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('100 g de arroz redondo'), 200);
    expect(find.text('500 g de tomate'), findsOneWidget);
    // Junto a los ingredientes se recuerda para cuántas raciones son.
    expect(
      find.text('Cantidades para 1 ración (la receta original es para 2).'),
      findsOneWidget,
    );

    // De vuelta arriba, al recuadro de las raciones.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guardar_escalada')));
    await tester.pumpAndSettle();
    expect(find.text('Guardar como receta nueva'), findsWidgets);
    final campo = tester.widget<TextField>(
      find.byKey(const Key('nombre_copia')),
    );
    expect(campo.controller!.text, 'Arroz blanco (1 ración)');
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();

    // Abre la receta nueva; la original no cambia.
    expect(
      find.textContaining('«Arroz blanco (1 ración)» guardada'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(AppBar, 'Arroz blanco (1 ración)'),
      findsOneWidget,
    );
    expect(find.text('1 ración'), findsOneWidget);
    final todas = (await tester.runAsync(recipes.getAll))!;
    expect(todas, hasLength(2));
    final copia = todas.firstWhere((r) => r.id != recetaId);
    expect(copia.nombre, 'Arroz blanco (1 ración)');
    expect(copia.porciones, 1);
    expect(copia.pesoFinalG, 300);
    expect(copia.ingredientes.map((i) => i.texto), [
      '100 g de arroz redondo',
      '500 g de tomate',
      'Sal al gusto',
    ]);
    final original = await leer(tester, recetaId);
    expect(original.porciones, 2);
    expect(original.ingredientes.first.cantidad, 200);
    await unmount(tester);
  });

  testWidgets('detalle: guardar copia con un nombre que ya existe', (
    tester,
  ) async {
    await pumpDetail(tester);
    await tester.tap(find.byTooltip('Más'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('guardar_escalada')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('nombre_copia')),
      'arroz BLANCO',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ya tienes una receta llamada «Arroz blanco».'),
      findsOneWidget,
    );
    expect((await tester.runAsync(recipes.getAll))!, hasLength(1));
    await unmount(tester);
  });

  Finder enLaHoja(Finder f) =>
      find.descendant(of: find.byType(ChooseServingsSheet), matching: f);

  testWidgets('cocinar: lo primero es preguntar cuántas raciones', (
    tester,
  ) async {
    await pumpDetail(tester);
    // La fuente de los tests es más ancha que la real: barra inferior del
    // modo cocina con sitio.
    tester.view.physicalSize = const Size(480 * 3, 851 * 3);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuántas raciones?'), findsOneWidget);
    expect(find.text('¿En qué recipiente vas a cocinar?'), findsNothing);
    expect(
      find.textContaining('La receta es para 2 raciones.'),
      findsOneWidget,
    );
    Text etiqueta() =>
        tester.widget<Text>(find.byKey(const Key('escala_cocinar')));
    expect(etiqueta().data, '2 raciones');

    await tester.tap(enLaHoja(find.byTooltip('Más')));
    await tester.pump();
    await tester.tap(enLaHoja(find.byTooltip('Más')));
    await tester.pump();
    expect(etiqueta().data, '4 raciones');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    // Después, como siempre: el recipiente y el modo cocina.
    expect(find.text('¿En qué recipiente vas a cocinar?'), findsOneWidget);
    await tester.tap(find.text('Empezar a cocinar'));
    await tester.pumpAndSettle();
    expect(
      find.text('Cantidades para 4 raciones (la receta original es para 2).'),
      findsOneWidget,
    );
    Finder enCocina(String texto) => find.descendant(
      of: find.byType(CookModeView),
      matching: find.text(texto, skipOffstage: false),
      skipOffstage: false,
    );
    expect(enCocina('400 g de arroz redondo'), findsOneWidget);

    // Al volver, el detalle sigue con las raciones elegidas.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('escala_receta'))).data,
      '4 raciones',
    );

    // La siguiente vez parte de esas raciones; cancelar no abre nada.
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    expect(etiqueta().data, '4 raciones');
    await tester.tap(enLaHoja(find.text('Como la receta (2 raciones)')));
    await tester.pump();
    expect(etiqueta().data, '2 raciones');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(ChooseServingsSheet), findsNothing);
    expect(find.text('¿En qué recipiente vas a cocinar?'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('escala_receta'))).data,
      '4 raciones',
    );
    await unmount(tester);
  });

  testWidgets('cocinar una receta sin raciones: se elige la escala', (
    tester,
  ) async {
    final tx = DriftTransactionRunner(db);
    final id =
        await SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx)(
          Recipe(
            nombre: 'Arroz sin raciones',
            ingredientes: [
              RecipeIngredient(
                texto: '200 g de arroz redondo',
                alimentoId: arrozId,
                cantidad: 200,
                unidad: 'g',
              ),
            ],
          ),
        );
    await pumpDetail(tester, id: id);
    expect(find.text('¿Cuánta cantidad?'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('escala_receta'))).data,
      '×1',
    );
    tester.view.physicalSize = const Size(480 * 3, 851 * 3);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cuánta cantidad vas a preparar?'), findsOneWidget);
    await tester.tap(enLaHoja(find.byTooltip('Más')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('escala_cocinar'))).data,
      '×1,5',
    );
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar a cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('Cantidades a ×1,5 de la receta.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CookModeView),
        matching: find.text('300 g de arroz redondo', skipOffstage: false),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await unmount(tester);
  });
}

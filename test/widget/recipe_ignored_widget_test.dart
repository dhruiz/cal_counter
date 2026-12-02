import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/recipe_detail_view.dart';
import 'package:cal_counter/presentation/views/recipe_form_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Un control dentro de la fila (ListTile) que muestra [texto].
Finder enFila(String texto, Finder control) => find.descendant(
  of: find.ancestor(of: find.text(texto), matching: find.byType(ListTile)),
  matching: control,
);

/// Ingredientes que no cuentan en el cálculo (sal, agua, hojas para
/// envolver): se ignoran desde el detalle, el formulario o la vinculación
/// automática y la receta deja de pedir que se vinculen.
void main() {
  setUpAll(() => initializeDateFormatting('es'));

  late AppDatabase db;
  late RecipeRepositoryImpl recipes;
  late int recetaId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    final foods = FoodRepositoryImpl(db);
    recipes = RecipeRepositoryImpl(db);
    final arroz = await foods.saveFood(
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
            nombre: 'Hallacas',
            ingredientes: [
              RecipeIngredient(
                texto: '200 g de arroz redondo',
                alimentoId: arroz,
                cantidad: 200,
                unidad: 'g',
              ),
              const RecipeIngredient(texto: '1 cucharada de sal'),
              const RecipeIngredient(texto: 'Hojas de plátano'),
              const RecipeIngredient(texto: '2 tazas de agua'),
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

  Future<List<bool>> ignorados(WidgetTester tester) async => [
    for (final i in (await tester.runAsync(
      () => recipes.get(recetaId),
    ))!.ingredientes)
      i.ignorado,
  ];

  /// Lleva [f] a la vista (el detalle es una lista larga) y lo toca.
  Future<void> tocar(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Vuelve al principio de la pantalla (los ingredientes).
  Future<void> alInicio(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
    await tester.pumpAndSettle();
  }

  /// Baja por el detalle hasta la línea [texto] marcada como ignorada.
  Future<void> verIgnorado(WidgetTester tester, String texto) async {
    final fila = enFila(texto, find.text('Ignorado en el cálculo'));
    await tester.scrollUntilVisible(
      fila,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(fila, findsOneWidget);
  }

  testWidgets('detalle: «Ignorar» quita lo que falta para el cálculo', (
    tester,
  ) async {
    await pumpApp(tester, RecipeDetailView(recipeId: recetaId));
    expect(find.text('Para un cálculo exacto faltan:'), findsOneWidget);
    expect(find.text('Vincular automáticamente'), findsOneWidget);

    await tocar(
      tester,
      enFila('Hojas de plátano', find.widgetWithText(TextButton, 'Ignorar')),
    );
    expect(find.textContaining('ya no cuenta en el cálculo'), findsOneWidget);
    expect(await ignorados(tester), [false, false, true, false]);
    // Sigue en la receta, marcado, y ya no se pide vincularlo.
    await verIgnorado(tester, 'Hojas de plátano');
    await alInicio(tester);

    for (final texto in ['1 cucharada de sal', '2 tazas de agua']) {
      await tocar(
        tester,
        enFila(texto, find.widgetWithText(TextButton, 'Ignorar')),
      );
    }
    expect(await ignorados(tester), [false, true, true, true]);
    expect(find.text('Para un cálculo exacto faltan:'), findsNothing);
    expect(find.text('Vincular automáticamente'), findsNothing);
    for (final texto in [
      '1 cucharada de sal',
      'Hojas de plátano',
      '2 tazas de agua',
    ]) {
      await verIgnorado(tester, texto);
    }
    await unmount(tester);
  });

  testWidgets('formulario: ignorar y volver a contar desde el menú', (
    tester,
  ) async {
    final receta = (await tester.runAsync(() => recipes.get(recetaId)))!;
    await pumpApp(
      tester,
      Builder(
        builder: (c) => ElevatedButton(
          onPressed: () => Navigator.push(
            c,
            MaterialPageRoute(builder: (_) => RecipeFormView(recipe: receta)),
          ),
          child: const Text('Abrir'),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Vincular automáticamente (3 por vincular)'), findsOne);

    Future<void> menu(String texto, String opcion) async {
      final boton = enFila(texto, find.byTooltip('Más opciones'));
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.tap(boton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(opcion));
      await tester.pumpAndSettle();
    }

    await menu('Hojas de plátano', 'Ignorar en el cálculo');
    await menu('2 tazas de agua', 'Ignorar en el cálculo');
    expect(find.text('Vincular automáticamente (1 por vincular)'), findsOne);
    expect(find.text('Ignorado en el cálculo'), findsNWidgets(2));
    // Solo la sal sigue pidiendo que se busque.
    expect(find.widgetWithText(TextButton, 'Buscar'), findsOneWidget);

    // Volver a contar el agua.
    await menu('2 tazas de agua', 'Contar en el cálculo');
    expect(find.text('Vincular automáticamente (2 por vincular)'), findsOne);

    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir'), findsOneWidget);
    expect(await ignorados(tester), [false, false, true, false]);
    await unmount(tester);
  });

  testWidgets('vincular automáticamente: «Ignorar» en las líneas sin '
      'propuesta', (tester) async {
    await pumpApp(tester, RecipeDetailView(recipeId: recetaId));
    await tocar(tester, find.text('Vincular automáticamente'));
    expect(find.text('Vincular ingredientes'), findsOneWidget);

    await tester.tap(
      enFila('Hojas de plátano', find.widgetWithText(TextButton, 'Ignorar')),
    );
    await tester.pump();
    expect(find.text('Ignorado en el cálculo'), findsOneWidget);
    // «Contar» lo deshace antes de guardar.
    await tester.tap(find.widgetWithText(TextButton, 'Contar'));
    await tester.pump();
    expect(find.text('Ignorado en el cálculo'), findsNothing);
    for (final texto in ['Hojas de plátano', '2 tazas de agua']) {
      await tester.tap(
        enFila(texto, find.widgetWithText(TextButton, 'Ignorar')),
      );
      await tester.pump();
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(await ignorados(tester), [false, false, true, true]);
    // De vuelta en el detalle, solo falta la sal.
    expect(find.text('Para un cálculo exacto faltan:'), findsOneWidget);
    expect(
      enFila('1 cucharada de sal', find.widgetWithText(TextButton, 'Ignorar')),
      findsOneWidget,
    );
    await unmount(tester);
  });
}

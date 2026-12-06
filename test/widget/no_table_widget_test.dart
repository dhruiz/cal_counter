import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/recipe_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/recipe.dart';
import 'package:cal_counter/domain/usecases/recipe_food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/main_shell.dart';
import 'package:cal_counter/presentation/views/recipe_detail_view.dart';
import 'package:cal_counter/presentation/widgets/food_widgets.dart';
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

/// Alimentos sin tabla nutricional (romero seco en frasco): se marcan en el
/// formulario, dejan de estar pendientes y no cuentan en las recetas.
void main() {
  setUpAll(() => initializeDateFormatting('es'));

  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late RecipeRepositoryImpl recipes;
  late int romeroId;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    recipes = RecipeRepositoryImpl(db);
    romeroId = await foods.saveFood(
      const Food(nombre: 'Romero seco', tipo: FoodType.envasado),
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

  /// En el formulario: marca «Sin tabla nutricional» y guarda.
  Future<void> marcarSinTabla(WidgetTester tester) async {
    final energia = find.widgetWithText(TextFormField, 'Valor energético *');
    expect(find.text('Leer la etiqueta con la cámara'), findsOneWidget);
    expect(energia, findsOneWidget);
    final interruptor = find.widgetWithText(
      SwitchListTile,
      'Sin tabla nutricional',
    );
    await tester.ensureVisible(interruptor);
    await tester.pumpAndSettle();
    await tester.tap(interruptor);
    await tester.pumpAndSettle();
    // Ya no pide la tabla: solo en qué se mide.
    expect(find.text('Leer la etiqueta con la cámara'), findsNothing);
    expect(energia, findsNothing);
    expect(find.text('Se mide en'), findsOneWidget);
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();
  }

  testWidgets('Alimentos: marcarlo sin tabla quita el aviso de pendiente', (
    tester,
  ) async {
    await pumpApp(tester, const MainShell());
    await tester.tap(find.text('Alimentos'));
    await tester.pumpAndSettle();
    expect(
      find.text('1 alimento pendiente de completar su tabla nutricional.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Romero seco'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir al día'), findsOneWidget);
    await tester.tap(find.text('Completar'));
    await tester.pumpAndSettle();
    expect(find.text('Completar tabla nutricional'), findsOneWidget);
    await marcarSinTabla(tester);

    // De vuelta en la ficha: marcado y sin «Añadir al día».
    expect(find.text('Sin tabla'), findsOneWidget);
    expect(find.text('Pendiente'), findsNothing);
    expect(find.text('Añadir al día'), findsNothing);
    expect(
      find.textContaining('Sin tabla nutricional: no queda pendiente'),
      findsOneWidget,
    );
    final romero = (await tester.runAsync(() => foods.getFood(romeroId)))!;
    expect(romero.sinTabla, isTrue);
    expect(romero.pendiente, isFalse);

    // En la lista ya no hay pendientes.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('pendiente'), findsNothing);
    expect(find.text('Sin tabla nutricional'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Receta: «Completar» → sin tabla y deja de faltar', (
    tester,
  ) async {
    final recetaId = (await tester.runAsync(() async {
      final arroz = await foods.saveFood(
        const Food(
          nombre: 'Arroz',
          nutricion: NutritionFacts(
            kcal: 350,
            proteinas: 7,
            grasas: 1,
            carbohidratos: 78,
          ),
        ),
      );
      final tx = DriftTransactionRunner(db);
      return SaveRecipe(recipes, SyncRecipeFoods(recipes, foods, tx), tx)(
        Recipe(
          nombre: 'Arroz al romero',
          pesoFinalG: 400,
          ingredientes: [
            RecipeIngredient(
              texto: '200 g de arroz',
              alimentoId: arroz,
              cantidad: 200,
              unidad: 'g',
            ),
            RecipeIngredient(
              texto: '2 g de romero seco',
              alimentoId: romeroId,
              cantidad: 2,
              unidad: 'g',
            ),
          ],
        ),
      );
    }))!;
    await pumpApp(tester, RecipeDetailView(recipeId: recetaId));
    expect(find.text('Para un cálculo exacto faltan:'), findsOneWidget);
    expect(find.text('Tabla nutricional incompleta'), findsOneWidget);

    final completar = enFila(
      'Romero seco',
      find.widgetWithText(TextButton, 'Completar'),
    );
    await tester.ensureVisible(completar);
    await tester.pumpAndSettle();
    await tester.tap(completar);
    await tester.pumpAndSettle();
    await marcarSinTabla(tester);

    expect(find.text('Para un cálculo exacto faltan:'), findsNothing);
    expect(find.text('Nutrición'), findsOneWidget); // exacta
    final linea = find.text('→ Romero seco · $kSinTablaEnElCalculo');
    await tester.scrollUntilVisible(
      linea,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(linea, findsOneWidget);
    await unmount(tester);
  });
}

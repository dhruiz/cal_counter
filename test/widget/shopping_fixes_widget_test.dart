import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/food_detail_view.dart';
import 'package:cal_counter/presentation/views/food_form_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Contenido de las presentaciones con su unidad y compras: carrito sin
/// lista, aviso «Añadir precio», totales por tienda e historial de precios.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  late AppDatabase db;
  late FoodRepositoryImpl foods;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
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

  Future<void> elegirUnidad(WidgetTester tester, String etiqueta) async {
    // Tras escribir, el campo se desplaza a la vista: hay que esperar.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contenido_unidad')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(etiqueta).last);
    await tester.pumpAndSettle();
  }

  testWidgets('contenido en unidades: cartón de 18 huevos', (tester) async {
    // El formulario se cierra al guardar: se abre desde otra pantalla.
    await pumpApp(
      tester,
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () => FoodFormView.open(c),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Huevos',
    );
    final presentacion = find.widgetWithText(TextFormField, 'Presentación');
    await tester.scrollUntilVisible(
      presentacion,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(presentacion, 'Cartón');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contenido'),
      '18',
    );
    await elegirUnidad(tester, 'uds.');
    await tester.tap(find.byTooltip('Guardar'));
    await tester.pumpAndSettle();

    final huevos = (await tester.runAsync(() => foods.search('huevos')))!;
    final pkg = (await tester.runAsync(
      () => foods.getPackages(huevos.single.id!),
    ))!.single;
    expect(pkg.contenido, 18);
    expect(pkg.unidad, ContentUnit.ud);

    // En la ficha se ve como unidades, y se puede corregir a kg.
    await pumpApp(tester, FoodDetailView(foodId: huevos.single.id!));
    await tester.scrollUntilVisible(
      find.text('Presentaciones y códigos'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('18 uds.'), findsOneWidget);
    await tester.tap(find.text('Cartón'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Contenido neto total'),
      '1,2',
    );
    await elegirUnidad(tester, 'kg');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Guardar'));
    await tester.pumpAndSettle();
    final editada = (await tester.runAsync(
      () => foods.getPackages(huevos.single.id!),
    ))!.single;
    expect(editada.contenido, 1200);
    expect(editada.unidad, isNull);
    expect(find.text('1,2 kg'), findsOneWidget);
    await unmount(tester);
  });
}

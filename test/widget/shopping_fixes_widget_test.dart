import 'package:cal_counter/core/utils.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/drift_transaction_runner.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/purchase_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/domain/entities/purchase.dart';
import 'package:cal_counter/domain/entities/shopping_list.dart';
import 'package:cal_counter/domain/usecases/cart.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/cart_mode_view.dart';
import 'package:cal_counter/presentation/views/food_detail_view.dart';
import 'package:cal_counter/presentation/views/food_form_view.dart';
import 'package:cal_counter/presentation/views/price_history_view.dart';
import 'package:cal_counter/presentation/views/shopping_list_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Contenido de las presentaciones con su unidad y compras: carrito sin
/// lista, aviso «Añadir precio», totales por tienda e historial de precios.
/// Precio como lo muestra la app (con espacio no separable antes de «€»).
String p(int cent) => AppUtils.formatPrecioCent(cent);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  late AppDatabase db;
  late FoodRepositoryImpl foods;
  late PurchaseRepositoryImpl purchases;
  late ShoppingListRepositoryImpl shopping;
  late int lecheId, panId, lechePack;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    foods = FoodRepositoryImpl(db);
    purchases = PurchaseRepositoryImpl(db);
    shopping = ShoppingListRepositoryImpl(db);
    const n = NutritionFacts(
      kcal: 60,
      proteinas: 3,
      grasas: 3,
      carbohidratos: 5,
    );
    lecheId = await foods.saveFood(
      const Food(nombre: 'Leche', unidad: FoodUnit.ml, nutricion: n),
    );
    lechePack = await foods.savePackage(
      FoodPackage(
        alimentoId: lecheId,
        codigoBarras: '8410000000001',
        descripcion: 'Brick',
        contenido: 1000,
      ),
    );
    panId = await foods.saveFood(const Food(nombre: 'Pan', nutricion: n));
  });

  /// Lista con leche comprada en Mercadona y pan en Lidl.
  Future<int> listaEnDosTiendas() async {
    final listaId = await shopping.createList('Semana');
    final add = AddToCart(
      shopping,
      purchases,
      foods,
      DriftTransactionRunner(db),
    );
    await add(
      listaId: listaId,
      alimento: (await foods.getFood(lecheId))!,
      presentacionId: lechePack,
      precioCent: 95,
      unidades: 2,
      establecimiento: 'Mercadona',
    );
    await add(
      listaId: listaId,
      alimento: (await foods.getFood(panId))!,
      precioCent: 120,
      establecimiento: 'Lidl',
    );
    return listaId;
  }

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
    await tester.scrollUntilVisible(
      find.text('18 uds.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('18 uds.'), findsOneWidget);
    // Que no quede debajo del aviso del guardado.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await tester.pumpAndSettle();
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

  testWidgets('modo carrito sin lista: crea la lista y la borra si no se '
      'compra nada', (tester) async {
    Widget lanzador() => Consumer(
      builder: (ctx, ref, _) => Scaffold(
        body: TextButton(
          onPressed: () => CartModeView.startWithoutList(
            ctx,
            ref,
            scannerBuilder: (_, onCode) => TextButton(
              onPressed: () => onCode('8410000000001'),
              child: const Text('escanear leche'),
            ),
          ),
          child: const Text('ir de compras'),
        ),
      ),
    );
    await pumpApp(tester, lanzador());

    Future<void> entrar(String tienda) async {
      await tester.tap(find.text('ir de compras'));
      await tester.pumpAndSettle();
      expect(find.text('¿En qué tienda estás?'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, tienda);
      await tester.pump();
      await tester.tap(find.text('Empezar'));
      await tester.pumpAndSettle();
      expect(find.text('Modo carrito'), findsOneWidget);
    }

    Future<List<ShoppingList>> listas() async =>
        (await tester.runAsync(() => shopping.watchLists().first))!;

    // Sin comprar nada: no queda ninguna lista.
    await entrar('Mercadona');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(await listas(), isEmpty);

    // Comprando: queda «Tienda · fecha» con lo comprado.
    await entrar('Lidl');
    await tester.tap(find.text('escanear leche'));
    await tester.pumpAndSettle();
    expect(
      find.text('Este producto no está en tu lista de compra.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Precio por unidad'),
      '0,95',
    );
    await tester.pump();
    await tester.tap(find.text('Añadir aunque no está en la lista'));
    await tester.pumpAndSettle();
    expect(find.text('Leche'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final ls = await listas();
    expect(ls, hasLength(1));
    expect(ls.single.nombre, startsWith('Lidl · '));
    final items = (await tester.runAsync(
      () => shopping.getItems(ls.single.id!),
    ))!;
    expect(items.single.tiendaCompra, 'Lidl');
    expect(items.single.precioCent, 95);
    await unmount(tester);
  });

  testWidgets('el aviso «Añadir precio» funciona en la lista y desaparece '
      'al salir', (tester) async {
    final listaId = await shopping.createList('Semana');
    await shopping.addItem(
      ShoppingItem(listaId: listaId, texto: 'Pan', alimentoId: panId),
    );
    await pumpApp(
      tester,
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(
                builder: (_) => ShoppingListDetailView(listaId: listaId),
              ),
            ),
            child: const Text('abrir lista'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pan'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir precio'), findsOneWidget);

    // Dentro de la lista, el botón abre la ventana del precio.
    await tester.tap(find.text('Añadir precio'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir al carrito'), findsOneWidget);
    await tester.tapAt(const Offset(200, 100)); // cerrar la hoja
    await tester.pumpAndSettle();

    // Al salir de la lista ya no queda colgado.
    await tester.tap(find.text('Pan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pan'));
    await tester.pumpAndSettle();
    expect(find.text('Añadir precio'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('abrir lista'), findsOneWidget);
    expect(find.text('Añadir precio'), findsNothing);
    await unmount(tester);
  });

  testWidgets('la lista separa los totales por tienda', (tester) async {
    final listaId = await listaEnDosTiendas();
    await pumpApp(tester, ShoppingListDetailView(listaId: listaId));
    expect(find.text('Mercadona · 2 arts.'), findsOneWidget);
    expect(find.text('Lidl · 1 art.'), findsOneWidget);
    expect(find.text(p(190)), findsOneWidget);
    expect(find.text(p(120)), findsWidgets);
    expect(find.text('Total (3)'), findsOneWidget);
    expect(find.text(p(310)), findsOneWidget);
    // El envase comprado se ve en el artículo.
    expect(find.textContaining('Brick · 1 L'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('modo carrito: el total es el de la tienda actual', (
    tester,
  ) async {
    final listaId = await listaEnDosTiendas();
    await pumpApp(
      tester,
      CartModeView(
        listaId: listaId,
        tienda: 'Lidl',
        scannerBuilder: (_, onCode) => TextButton(
          onPressed: () => onCode('8410000000001'),
          child: const Text('escanear leche'),
        ),
      ),
    );
    expect(find.text('En el carrito · 1 artículo'), findsOneWidget);
    expect(
      find.textContaining('En otras tiendas: Mercadona ${p(190)}'),
      findsOneWidget,
    );
    expect(find.text('Comprado en otras tiendas (1)'), findsOneWidget);

    // La leche ya se compró en Mercadona: aquí se añade aparte.
    await tester.tap(find.text('escanear leche'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ya lo compraste en Mercadona'), findsOneWidget);
    await tester.tap(find.text('Añadir al carrito'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    final items = (await tester.runAsync(() => shopping.getItems(listaId)))!;
    expect(items.where((i) => i.tiendaCompra == 'Lidl'), hasLength(2));
    expect(items.firstWhere((i) => i.tiendaCompra == 'Mercadona').unidades, 2);
    await unmount(tester);
  });

  testWidgets('historial de precios: borrar una compra no borra el alimento', (
    tester,
  ) async {
    final hoy = DateTime.now();
    await purchases.addPurchase(
      Purchase(
        presentacionId: lechePack,
        fecha: hoy.subtract(const Duration(days: 10)),
        precioCent: 89,
        establecimiento: 'Mercadona',
      ),
    );
    await purchases.addPurchase(
      Purchase(
        presentacionId: lechePack,
        fecha: hoy,
        precioCent: 99,
        establecimiento: 'Lidl',
      ),
    );
    await pumpApp(tester, const PriceHistoryView());
    expect(find.text('Gasto por categoría'), findsOneWidget);
    expect(find.text(p(99)), findsOneWidget);

    // La lista se desplaza; el gasto por categoría queda fijo arriba.
    final arriba = tester.getTopLeft(find.text('Gasto por categoría'));

    await tester.drag(find.text('Leche'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Borrar del historial'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    // Aparece la compra anterior.
    expect(find.text(p(89)), findsOneWidget);
    expect(tester.getTopLeft(find.text('Gasto por categoría')), arriba);

    // Pulsación larga también borra.
    await tester.longPress(find.text('Leche'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sin compras registradas'), findsOneWidget);
    expect(
      (await tester.runAsync(() => foods.getFood(lecheId)))!.nombre,
      'Leche',
    );
    await unmount(tester);
  });
  testWidgets('historial de precios: buscar un producto por nombre o marca', (
    tester,
  ) async {
    final hoy = DateTime.now();
    Future<void> comprar(Food f, int precio) async {
      final id = await foods.saveFood(f);
      final pack = await foods.savePackage(
        FoodPackage(alimentoId: id, descripcion: 'Unidad'),
      );
      await purchases.addPurchase(
        Purchase(
          presentacionId: pack,
          fecha: hoy,
          precioCent: precio,
          establecimiento: 'Lidl',
        ),
      );
    }

    await purchases.addPurchase(
      Purchase(
        presentacionId: lechePack,
        fecha: hoy,
        precioCent: 99,
        establecimiento: 'Lidl',
      ),
    );
    await comprar(const Food(nombre: 'Plátano', marca: 'Hacendado'), 149);
    await comprar(const Food(nombre: 'Weißkohl'), 129);
    await pumpApp(tester, const PriceHistoryView());
    expect(find.text('Gasto por categoría'), findsOneWidget);
    expect(find.text('Leche'), findsOneWidget);

    Future<void> buscar(String texto) async {
      await tester.enterText(find.byType(TextField), texto);
      await tester.pumpAndSettle();
    }

    // Sin tildes ni mayúsculas; el gasto por categoría se oculta.
    await buscar('PLATANO');
    expect(find.text('Plátano · Hacendado'), findsOneWidget);
    expect(find.text('Leche'), findsNothing);
    expect(find.text('Weißkohl'), findsNothing);
    expect(find.text('Gasto por categoría'), findsNothing);

    // Por la marca y con «ss» en lugar de «ß».
    await buscar('hacendado');
    expect(find.text('Plátano · Hacendado'), findsOneWidget);
    await buscar('weiss');
    expect(find.text('Weißkohl'), findsOneWidget);
    expect(find.text('Plátano · Hacendado'), findsNothing);

    await buscar('zanahoria');
    expect(find.text('Sin resultados'), findsOneWidget);
    expect(find.textContaining('«zanahoria»'), findsOneWidget);

    // Borrar la búsqueda devuelve todo, con el gasto por categoría.
    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pumpAndSettle();
    expect(find.text('Leche'), findsOneWidget);
    expect(find.text('Plátano · Hacendado'), findsOneWidget);
    expect(find.text('Weißkohl'), findsOneWidget);
    expect(find.text('Gasto por categoría'), findsOneWidget);
    await unmount(tester);
  });
  testWidgets('historial de precios: con el teclado abierto en un móvil '
      'pequeño no se desborda', (tester) async {
    await purchases.addPurchase(
      Purchase(
        presentacionId: lechePack,
        fecha: DateTime.now(),
        precioCent: 99,
        establecimiento: 'Lidl',
      ),
    );
    tester.view.physicalSize = const Size(320 * 3, 568 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: PriceHistoryView()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Gasto por categoría'), findsOneWidget);
    await unmount(tester);
  });
}

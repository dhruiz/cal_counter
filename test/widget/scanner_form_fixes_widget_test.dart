import 'dart:async';

import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/data/repositories/shopping_list_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/domain/entities/nutrition_facts.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/barcode_scanner_view.dart';
import 'package:cal_counter/presentation/views/cart_mode_view.dart';
import 'package:cal_counter/presentation/views/food_form_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Cámara simulada: anota lo que se le pide y deja emitir códigos.
class _FakeCamera extends MobileScannerPlatform {
  final codigos = StreamController<BarcodeCapture?>.broadcast();
  final llamadas = <String>[];

  void leer(String codigo) =>
      codigos.add(BarcodeCapture(barcodes: [Barcode(rawValue: codigo)]));

  @override
  Stream<BarcodeCapture?> get barcodesStream => codigos.stream;

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async {
    llamadas.add('start');
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.unavailable,
      size: Size(640, 480),
    );
  }

  @override
  Future<void> pause() async => llamadas.add('pause');

  @override
  Future<void> stop() async => llamadas.add('stop');

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async => llamadas.add('dispose');
}

/// Cámara del modo carrito (no debe leer ni vibrar con una hoja encima) y
/// foco de la tabla nutricional (no debe saltar al aparecer el aviso).
void main() {
  late AppDatabase db;
  late _FakeCamera camara;
  late MobileScannerPlatform camaraReal;
  late List<String?> vibraciones;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
    camaraReal = MobileScannerPlatform.instance;
    camara = _FakeCamera();
    MobileScannerPlatform.instance = camara;
  });

  tearDown(() async {
    MobileScannerPlatform.instance = camaraReal;
    MobileScannerController.resetPlatformSessionOwner();
    await camara.codigos.close();
    await db.close();
  });

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(393 * 3, 851 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    vibraciones = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          vibraciones.add(call.arguments as String?);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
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

  testWidgets('modo carrito: con la hoja de producto nuevo abierta la '
      'cámara se pausa y no lee ni vibra', (tester) async {
    final listaId = await ShoppingListRepositoryImpl(db).createList('Semana');
    await pumpApp(tester, CartModeView(listaId: listaId, tienda: 'Lidl'));
    expect(camara.llamadas, ['start']);

    camara.leer('8412345678905');
    await tester.pumpAndSettle();
    expect(find.text('Producto no registrado'), findsOneWidget);
    expect(vibraciones, hasLength(1));
    expect(camara.llamadas.last, 'pause');

    // Mientras se escribe en la hoja, la cámara no lee nada.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre *'),
      'Yogur',
    );
    camara.leer('8412345678905');
    camara.leer('4000000000006');
    await tester.pumpAndSettle();
    expect(find.text('Producto no registrado'), findsOneWidget);
    expect(find.text('Código 4000000000006'), findsNothing);
    expect(vibraciones, hasLength(1));
    expect(camara.llamadas.where((l) => l == 'start'), hasLength(1));

    // Al cerrar la hoja vuelve a leer.
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Producto no registrado'), findsNothing);
    expect(camara.llamadas.last, 'start');

    // El mismo código justo después se ignora y no vibra.
    camara.leer('8412345678905');
    await tester.pumpAndSettle();
    expect(find.text('Producto no registrado'), findsNothing);
    expect(vibraciones, hasLength(1));

    // Otro código sí.
    camara.leer('4000000000006');
    await tester.pumpAndSettle();
    expect(find.text('Código 4000000000006'), findsOneWidget);
    expect(vibraciones, hasLength(2));
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await unmount(tester);
  });

  testWidgets('el lector se para al salir de la app y no se reanuda con un '
      'diálogo encima', (tester) async {
    final leidos = <String>[];
    await pumpApp(
      tester,
      Builder(
        builder: (c) => Scaffold(
          body: Column(
            children: [
              SizedBox(
                height: 210,
                child: BarcodeScannerPanel(onCode: leidos.add, compacto: true),
              ),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: c,
                  builder: (ctx) => AlertDialog(
                    content: const Text('diálogo'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('cerrar'),
                      ),
                    ],
                  ),
                ),
                child: const Text('abrir'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(camara.llamadas, ['start']);
    camara.leer('8410000000001');
    await tester.pump();
    expect(leidos, ['8410000000001']);
    // El panel no vibra: lo hace quien acepta el código.
    expect(vibraciones, isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(camara.llamadas.last, 'stop');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(camara.llamadas.last, 'start');

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(camara.llamadas.last, 'pause');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(camara.llamadas.last, 'pause');
    camara.leer('8410000000002');
    await tester.pump();
    expect(leidos, hasLength(1));

    await tester.tap(find.text('cerrar'));
    await tester.pumpAndSettle();
    expect(camara.llamadas.last, 'start');
    camara.leer('8410000000003');
    await tester.pump();
    expect(leidos, ['8410000000001', '8410000000003']);
    await unmount(tester);
  });

  testWidgets('tabla nutricional: vaciar o rellenar un campo no mueve el '
      'foco ni el campo', (tester) async {
    final foods = FoodRepositoryImpl(db);
    final id = await foods.saveFood(
      const Food(
        nombre: 'Queso',
        nutricion: NutritionFacts(
          kcal: 276,
          proteinas: 20,
          grasas: 20,
          carbohidratos: 0,
        ),
      ),
    );
    final food = (await foods.getFood(id))!;
    await pumpApp(tester, FoodFormView(food: food, completar: true));

    final grasas = find.widgetWithText(TextFormField, 'Grasas *');
    await tester.ensureVisible(grasas);
    await tester.pumpAndSettle();
    await tester.tap(grasas);
    await tester.pumpAndSettle();

    String? enfocado() => FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<InputDecorator>()
        ?.decoration
        .labelText;

    final aviso = find.textContaining('Faltan: grasas');
    expect(enfocado(), 'Grasas *');
    expect(aviso, findsNothing);
    final posicion = tester.getTopLeft(grasas);

    // Borrar el valor: aparece el aviso y el cursor sigue en «Grasas».
    tester.testTextInput.updateEditingValue(TextEditingValue.empty);
    await tester.pumpAndSettle();
    expect(aviso, findsOneWidget);
    expect(enfocado(), 'Grasas *');
    expect(tester.getTopLeft(grasas), posicion);
    // El aviso va debajo de la tabla.
    expect(
      tester.getTopLeft(aviso).dy,
      greaterThan(
        tester.getTopLeft(find.widgetWithText(TextFormField, 'Sal')).dy,
      ),
    );

    // Escribir de nuevo: el aviso se va y el cursor sigue en «Grasas».
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '25',
        selection: TextSelection.collapsed(offset: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(aviso, findsNothing);
    expect(enfocado(), 'Grasas *');
    expect(tester.getTopLeft(grasas), posicion);
    final ctrl = tester.widget<TextFormField>(grasas).controller!;
    expect(ctrl.text, '25');
    await unmount(tester);
  });
}

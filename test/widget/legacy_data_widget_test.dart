import 'dart:io';

import 'package:cal_counter/data/backup/legacy_db.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/repositories/food_repository_impl.dart';
import 'package:cal_counter/domain/entities/food.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/views/data_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late Directory documentos;

  setUpAll(() => initializeDateFormatting('es'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = memoryDb();
    documentos = Directory.systemTemp.createTempSync('documentos_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => documentos.path,
        );
  });

  tearDown(() async {
    await db.close();
    documentos.deleteSync(recursive: true);
  });

  const aviso = 'Hay datos de la versión anterior de la app.';

  testWidgets('descartar los datos de la versión anterior borra el archivo '
      'y el aviso no vuelve', (tester) async {
    final legado = File(p.join(documentos.path, kLegacyDatabaseName))
      ..writeAsStringSync('x');
    final diario = File('${legado.path}-journal')..writeAsStringSync('x');
    await tester.runAsync(
      () => FoodRepositoryImpl(db).saveFood(const Food(nombre: 'Pan')),
    );
    Future<void> abrir() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(home: DataView()),
        ),
      );
      await tester.pumpAndSettle();
    }

    await abrir();
    expect(find.text(aviso), findsOneWidget);

    // Cancelar no toca nada.
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ya no se podrán importar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(legado.existsSync(), isTrue);
    expect(find.text(aviso), findsOneWidget);

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(legado.existsSync(), isFalse);
    expect(diario.existsSync(), isFalse);
    expect(find.text(aviso), findsNothing);
    expect(find.text('Datos de la versión anterior borrados.'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(kLegacyMigrated), isTrue);

    // Lo que hay en la app sigue igual.
    final foods = (await tester.runAsync(
      () => FoodRepositoryImpl(db).search(''),
    ))!;
    expect(foods.map((f) => f.nombre), ['Pan']);

    // Al volver a abrir la pantalla tampoco sale.
    await tester.pumpWidget(const SizedBox());
    await abrir();
    expect(find.text(aviso), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}

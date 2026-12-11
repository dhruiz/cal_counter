import 'package:cal_counter/core/palettes.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/data/home_widget/android_home_screen_widget.dart';
import 'package:cal_counter/domain/entities/meal_item.dart';
import 'package:cal_counter/domain/services/dates.dart';
import 'package:cal_counter/domain/services/home_screen_widget.dart';
import 'package:cal_counter/presentation/providers/balance_widget_provider.dart';
import 'package:cal_counter/presentation/providers/home_provider.dart';
import 'package:cal_counter/presentation/providers/settings_provider.dart';
import 'package:cal_counter/presentation/providers/theme_provider.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Widget de pantalla de inicio que apunta lo que recibe.
class _FakeWidget implements HomeScreenWidget {
  final recibidos = <BalanceWidgetData>[];

  @override
  Future<void> mostrarBalance(BalanceWidgetData datos) async =>
      recibidos.add(datos);
}

/// Deja correr las consultas de Drift (en memoria, pero asíncronas).
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

const _datos = BalanceWidgetData(
  fecha: '2026-12-11',
  kcal: 1234.5,
  kcalObjetivo: 2000,
  proteinas: 85,
  proteinasObjetivo: 120,
  grasas: 70,
  grasasObjetivo: 60,
  carbohidratos: 150,
  carbohidratosObjetivo: 222.5,
  coloresClaros: [0xFF6D28D9, 1, 2, 3],
  coloresOscuros: [0xFFA78BFA, 4, 5, 6],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AndroidHomeScreenWidget', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() {
      messenger.setMockMethodCallHandler(AndroidHomeScreenWidget.canal, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test(
      'envía los datos a Android con las claves que lee el widget',
      () async {
        final llamadas = <MethodCall>[];
        messenger.setMockMethodCallHandler(AndroidHomeScreenWidget.canal, (
          call,
        ) async {
          llamadas.add(call);
          return null;
        });

        await AndroidHomeScreenWidget().mostrarBalance(_datos);

        expect(llamadas.single.method, 'mostrarBalance');
        expect(llamadas.single.arguments, {
          'fecha': '2026-12-11',
          'kcal': 1234.5,
          'kcalObjetivo': 2000.0,
          'proteinas': 85.0,
          'proteinasObjetivo': 120.0,
          'grasas': 70.0,
          'grasasObjetivo': 60.0,
          'carbohidratos': 150.0,
          'carbohidratosObjetivo': 222.5,
          'coloresClaros': [0xFF6D28D9, 1, 2, 3],
          'coloresOscuros': [0xFFA78BFA, 4, 5, 6],
          'opacidadFondo': 1.0,
          'colores': 'app',
          'forma': 'sistema',
          'escalaTexto': 1.0,
          'grosor': 0.09,
        });
      },
    );

    test('sin la parte nativa o si falla, no molesta en la app', () async {
      // Sin manejador: MissingPluginException.
      await AndroidHomeScreenWidget().mostrarBalance(_datos);

      messenger.setMockMethodCallHandler(
        AndroidHomeScreenWidget.canal,
        (_) async => throw PlatformException(code: 'fallo'),
      );
      await AndroidHomeScreenWidget().mostrarBalance(_datos);
    });

    test('fuera de Android no hace nada', () async {
      var llamadas = 0;
      messenger.setMockMethodCallHandler(AndroidHomeScreenWidget.canal, (
        _,
      ) async {
        llamadas++;
        return null;
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      await AndroidHomeScreenWidget().mostrarBalance(_datos);

      expect(llamadas, 0);
    });
  });

  group('balanceWidgetSyncProvider', () {
    late AppDatabase db;
    late _FakeWidget widget;
    late ProviderContainer container;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      db = memoryDb();
      widget = _FakeWidget();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          homeScreenWidgetProvider.overrideWithValue(widget),
        ],
      );
      container.listen(balanceWidgetSyncProvider, (_, _) {});
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    test('envía los anillos de hoy al abrir y cada vez que cambian', () async {
      // La primera consulta crea la base de datos: tarda algo más.
      for (var i = 0; i < 40 && widget.recibidos.isEmpty; i++) {
        await settle();
      }
      final hoy = dateOnly(DateTime.now());
      final ajustes = container.read(settingsProvider);
      final inicial = widget.recibidos.last;
      expect(inicial.fecha, dateKey(hoy));
      expect(inicial.kcal, 0);
      expect(inicial.kcalObjetivo, ajustes.kcalTarget.toDouble());
      expect(inicial.proteinasObjetivo, ajustes.proteinsRequired);
      expect(inicial.grasasObjetivo, ajustes.fatsRequired);
      expect(inicial.carbohidratosObjetivo, ajustes.carbsRequired);
      final violeta = AppPalette.porDefecto;
      expect(inicial.coloresClaros, [
        violeta.anillosClaros.kcal.toARGB32(),
        violeta.anillosClaros.proteinas.toARGB32(),
        violeta.anillosClaros.grasas.toARGB32(),
        violeta.anillosClaros.carbohidratos.toARGB32(),
      ]);
      expect(
        inicial.coloresOscuros.first,
        violeta.anillosOscuros.kcal.toARGB32(),
      );

      // Una ingesta: llegan los totales nuevos.
      final repo = container.read(mealRepositoryProvider);
      final comida = await repo.createMeal('Comida_1', hoy);
      await repo.addItemToMeal(
        MealItem(
          mealId: comida,
          alimento: 'Pan',
          cantidad: 50,
          grasas: 1,
          carbohidratos: 25,
          proteinas: 4,
          kcal: 130,
        ),
      );
      await settle();
      final conPan = widget.recibidos.last;
      expect(conPan.kcal, 130);
      expect(conPan.proteinas, 4);
      expect(conPan.grasas, 1);
      expect(conPan.carbohidratos, 25);

      // Renombrar la comida no cambia los anillos: no se reenvía.
      final enviados = widget.recibidos.length;
      await repo.updateMealName(comida, 'Desayuno');
      await settle();
      expect(widget.recibidos.length, enviados);

      // Otra paleta: otros colores.
      await container
          .read(paletteProvider.notifier)
          .setPalette(AppPalette.oceano);
      await settle();
      expect(
        widget.recibidos.last.coloresClaros.first,
        AppPalette.oceano.anillosClaros.kcal.toARGB32(),
      );
      expect(widget.recibidos.last.kcal, 130);

      // Otros objetivos.
      await container
          .read(settingsProvider.notifier)
          .updateSettings(ajustes.copyWith(kcalTarget: 1800));
      await settle();
      expect(widget.recibidos.last.kcalObjetivo, 1800);

      // Otro estilo del widget: se envía y queda guardado.
      const estilo = WidgetStyle(
        fondo: WidgetFondo.transparente,
        colores: WidgetColores.sistema,
        forma: WidgetForma.pildora,
        texto: WidgetTexto.grande,
        grosor: WidgetGrosor.fino,
      );
      await container.read(widgetStyleProvider.notifier).set(estilo);
      await settle();
      expect(widget.recibidos.last.estilo, estilo);
      expect(widget.recibidos.last.toMap(), containsPair('opacidadFondo', 0.0));
      expect(widget.recibidos.last.toMap(), containsPair('forma', 'pildora'));
      expect(widget.recibidos.last.toMap(), containsPair('escalaTexto', 1.2));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('widget_fondo'), 'transparente');
      expect(prefs.getString('widget_colores'), 'sistema');
      expect(prefs.getString('widget_forma'), 'pildora');
      expect(prefs.getString('widget_texto'), 'grande');
      expect(prefs.getString('widget_grosor'), 'fino');
    });
  });

  group('WidgetStyleNotifier', () {
    test(
      'carga el estilo guardado; uno desconocido, el de por defecto',
      () async {
        SharedPreferences.setMockInitialValues({
          'widget_fondo': 'translucido',
          'widget_colores': 'arcoiris',
          'widget_grosor': 'grueso',
        });
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(widgetStyleProvider);
        await settle();
        expect(
          container.read(widgetStyleProvider),
          const WidgetStyle(
            fondo: WidgetFondo.translucido,
            grosor: WidgetGrosor.grueso,
          ),
        );
      },
    );
  });

  test('una elección antes de terminar la carga no se pisa', () async {
    SharedPreferences.setMockInitialValues({'widget_fondo': 'translucido'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const elegido = WidgetStyle(
      forma: WidgetForma.pildora,
      texto: WidgetTexto.grande,
    );
    // Sin esperar a que cargue lo guardado.
    await container.read(widgetStyleProvider.notifier).set(elegido);
    await settle();
    expect(container.read(widgetStyleProvider), elegido);
  });

  test('el diseño con sombra es una copia del normal', () {
    // RemoteViews no deja poner sombra desde el código: hay dos diseños que
    // solo deben diferir en los estilos «.Sombra» (y el comentario).
    String cuerpo(String archivo) {
      final texto = File(
        'android/app/src/main/res/layout/$archivo',
      ).readAsStringSync();
      return texto.substring(texto.indexOf('<FrameLayout'));
    }

    final sombra = cuerpo('widget_balance_sombra.xml');
    expect(sombra, contains('.Sombra"'));
    expect(sombra.replaceAll('.Sombra"', '"'), cuerpo('widget_balance.xml'));
  });
}

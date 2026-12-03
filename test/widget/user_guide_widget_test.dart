import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/providers/theme_provider.dart';
import 'package:cal_counter/presentation/views/user_guide_content.dart';
import 'package:cal_counter/presentation/views/user_guide_view.dart';
import 'package:cal_counter/presentation/widgets/settings_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Menú del engranaje (guía, datos, categorías, recipientes, datos
/// personales, apariencia y tema oscuro) y guía de uso con su índice
/// navegable.
void main() {
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
    });
    db = memoryDb();
  });

  tearDown(() => db.close());

  Future<ProviderContainer> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(393 * 3, 851 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  const conEngranaje = Scaffold(
    body: SizedBox(),
    appBar: PreferredSize(
      preferredSize: Size.fromHeight(kToolbarHeight),
      child: _BarraConEngranaje(),
    ),
  );

  Future<void> abrirMenu(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
  }

  group('menú del engranaje', () {
    testWidgets('muestra las opciones y abre cada pantalla', (tester) async {
      await pump(tester, conEngranaje);
      await abrirMenu(tester);
      for (final opcion in [
        'Guía de uso',
        'Datos y respaldos',
        'Categorías y pasillos',
        'Recipientes de cocina',
        'Datos personales',
        'Apariencia',
        'Tema oscuro',
      ]) {
        expect(find.text(opcion), findsOneWidget, reason: opcion);
      }
      await tester.tap(find.text('Guía de uso'));
      await tester.pumpAndSettle();
      expect(find.byType(UserGuideView), findsOneWidget);

      for (final opcion in [
        'Datos y respaldos',
        'Categorías y pasillos',
        'Recipientes de cocina',
        'Apariencia',
        'Datos personales',
      ]) {
        await tester.pageBack();
        await tester.pumpAndSettle();
        await abrirMenu(tester);
        await tester.tap(find.text(opcion));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(AppBar, opcion),
          findsOneWidget,
          reason: opcion,
        );
      }
      // Datos personales ya no lleva los accesos a las otras pantallas.
      expect(find.text('Tus datos'), findsOneWidget);
      expect(find.text('Recipientes de cocina'), findsNothing);
      await unmount(tester);
    });

    testWidgets('la casilla «Tema oscuro» cambia el tema', (tester) async {
      final container = await pump(tester, conEngranaje);
      await abrirMenu(tester);
      await tester.tap(find.text('Tema oscuro'));
      await tester.pumpAndSettle();
      expect(container.read(themeProvider), ThemeMode.dark);
      await abrirMenu(tester);
      final casilla = tester.widget<CheckedPopupMenuItem<Object?>>(
        find.byWidgetPredicate((w) => w is CheckedPopupMenuItem),
      );
      expect(casilla.checked, isTrue);
      await tester.tap(find.text('Tema oscuro'));
      await tester.pumpAndSettle();
      expect(container.read(themeProvider), ThemeMode.light);
      await unmount(tester);
    });
  });

  group('guía de uso', () {
    test('contenido completo y con identificadores únicos', () {
      final ids = <String>{};
      for (final s in guiaDeUso) {
        expect(ids.add('s_${s.id}'), isTrue, reason: 'sección ${s.id}');
        expect(s.temas, isNotEmpty, reason: s.id);
        for (final t in s.temas) {
          expect(ids.add('t_${t.id}'), isTrue, reason: 'tema ${t.id}');
          expect(t.puntos, isNotEmpty, reason: t.id);
          for (final p in t.puntos) {
            expect(p.accion.trim(), isNotEmpty, reason: t.id);
            expect(p.detalle.trim(), isNotEmpty, reason: t.id);
          }
        }
      }
      // Los símbolos que Roboto no incluye (de U+2190 en adelante, salvo
      // el signo menos) se dibujan con un icono de la app.
      final textos = [
        for (final s in guiaDeUso) ...[
          s.titulo,
          ?s.intro,
          for (final t in s.temas) ...[
            t.titulo,
            ?t.intro,
            for (final p in t.puntos) ...[p.accion, p.detalle],
          ],
        ],
      ];
      for (final texto in textos) {
        for (final c in texto.runes) {
          final ch = String.fromCharCode(c);
          if (c >= 0x2190 && ch != '−') {
            expect(
              iconosDeLaGuia.containsKey(ch),
              isTrue,
              reason: '«$ch» en «$texto» no tiene icono',
            );
          }
        }
      }
      // Una sección por pestaña y otra para los ajustes.
      expect(guiaDeUso.map((s) => s.titulo), [
        'Primeros pasos',
        'Calorías',
        'Alimentos',
        'Recetas',
        'Compras',
        'Ajustes (engranaje)',
      ]);
    });

    testWidgets('cada apartado del índice lleva su título arriba', (
      tester,
    ) async {
      await pump(tester, const UserGuideView());
      final arriba = tester.getTopLeft(find.byType(SingleChildScrollView)).dy;
      final indice = find.byType(Scrollable).first;

      Future<void> comprobar(String id, double margen) async {
        final entrada = find.byKey(ValueKey('indice_$id'));
        await tester.scrollUntilVisible(entrada, -400, scrollable: indice);
        await tester.tap(entrada);
        await tester.pumpAndSettle();
        final titulo = tester.getTopLeft(find.byKey(ValueKey('titulo_$id')));
        expect(
          titulo.dy - arriba,
          inInclusiveRange(0, margen),
          reason: 'el título de «$id» debe quedar arriba',
        );
      }

      for (final s in guiaDeUso) {
        // El título de sección lleva 24 de margen y 10 de relleno encima.
        await comprobar(s.id, 40);
        for (final t in s.temas) {
          // El de un tema, 20 de separación encima.
          await comprobar(t.id, 24);
        }
      }
      await unmount(tester);
    });

    testWidgets('el botón ↑ vuelve al índice', (tester) async {
      await pump(tester, const UserGuideView());
      expect(find.byTooltip('Volver al índice'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('indice_calorias')));
      await tester.pumpAndSettle();
      expect(find.text('Índice').hitTestable(), findsNothing);
      await tester.tap(find.byTooltip('Volver al índice'));
      await tester.pumpAndSettle();
      expect(find.text('Índice').hitTestable(), findsOneWidget);
      await unmount(tester);
    });
  });
}

class _BarraConEngranaje extends StatelessWidget {
  const _BarraConEngranaje();

  @override
  Widget build(BuildContext context) =>
      AppBar(title: const Text('Prueba'), actions: const [SettingsAction()]);
}

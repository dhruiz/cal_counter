import 'package:cal_counter/core/app_colors.dart';
import 'package:cal_counter/core/palettes.dart';
import 'package:cal_counter/core/styles.dart';
import 'package:cal_counter/data/db/app_database.dart';
import 'package:cal_counter/main.dart';
import 'package:cal_counter/domain/services/home_screen_widget.dart';
import 'package:cal_counter/presentation/providers/balance_widget_provider.dart';
import 'package:cal_counter/presentation/providers/data_provider.dart';
import 'package:cal_counter/presentation/providers/theme_provider.dart';
import 'package:cal_counter/presentation/views/appearance_view.dart';
import 'package:cal_counter/presentation/widgets/app_bar_gradient.dart';
import 'package:cal_counter/presentation/widgets/nutrient_ring.dart';
import 'package:cal_counter/presentation/widgets/settings_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/test_db.dart';

/// Ajustes → Apariencia: paletas de colores y modo claro/oscuro, aplicados a
/// toda la app.
void main() {
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('es');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
      kOnboardingDone: true,
    });
    db = memoryDb();
  });

  tearDown(() => db.close());

  void pantallaDeMovil(WidgetTester tester) {
    tester.view.physicalSize = const Size(393 * 3, 851 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('se abre desde el engranaje y cambia paleta y modo', (
    tester,
  ) async {
    pantallaDeMovil(tester);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(appBar: AppBar(actions: const [SettingsAction()])),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apariencia'));
    await tester.pumpAndSettle();
    expect(find.byType(AppearanceView), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Apariencia'), findsOneWidget);

    // Todas las paletas, con su miniatura clara y oscura.
    for (final p in AppPalette.values) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('paleta_${p.name}')),
        200,
      );
      expect(find.text(p.nombre), findsOneWidget, reason: p.name);
    }
    expect(find.text('Claro'), findsWidgets);
    expect(find.text('Oscuro'), findsWidgets);

    // Elegir una paleta la aplica y la guarda.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('paleta_atardecer')),
      -200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('paleta_atardecer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paleta_atardecer')));
    await tester.pumpAndSettle();
    expect(container.read(paletteProvider), AppPalette.atardecer);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(PaletteNotifier.clave), 'atardecer');
    expect(
      tester.getSemantics(find.byKey(const ValueKey('paleta_atardecer'))),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.byKey(const ValueKey('paleta_frambuesa'))),
      isSemantics(isSelected: false),
    );

    // Modo: sistema, claro u oscuro.
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    Finder segmento(String texto) => find.descendant(
      of: find.byType(SegmentedButton<ThemeMode>),
      matching: find.text(texto),
    );
    await tester.tap(segmento('Oscuro'));
    await tester.pumpAndSettle();
    expect(container.read(themeProvider), ThemeMode.dark);
    await tester.tap(segmento('Sistema'));
    await tester.pumpAndSettle();
    expect(container.read(themeProvider), ThemeMode.system);

    // Estilo del widget: vista previa y una opción de cada.
    expect(container.read(widgetStyleProvider), const WidgetStyle());
    Future<void> elegir(String opcion, String valor) async {
      final grupo = find.byKey(ValueKey('widget_$opcion'));
      await tester.scrollUntilVisible(grupo, 200);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: grupo, matching: find.text(valor)));
      await tester.pumpAndSettle();
    }

    await elegir('fondo', 'Transparente');
    await elegir('colores', 'Del sistema');
    await elegir('forma', 'Píldora');
    await elegir('texto', 'Grande');
    await elegir('grosor', 'Grueso');
    expect(
      container.read(widgetStyleProvider),
      const WidgetStyle(
        fondo: WidgetFondo.transparente,
        colores: WidgetColores.sistema,
        forma: WidgetForma.pildora,
        texto: WidgetTexto.grande,
        grosor: WidgetGrosor.grueso,
      ),
    );
    expect(prefs.getString('widget_forma'), 'pildora');
    expect(find.byType(NutrientRing), findsNWidgets(4));
    await unmount(tester);
  });

  testWidgets('la app usa la paleta guardada en todas las pestañas y cambia '
      'al momento', (tester) async {
    pantallaDeMovil(tester);
    SharedPreferences.setMockInitialValues({
      kProduceCatalogVersionKey: kProduceCatalogVersion,
      kOnboardingDone: true,
      PaletteNotifier.clave: 'esmeralda',
      'theme_mode': ThemeMode.light.index,
    });
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MyApp()),
    );
    await tester.pumpAndSettle();

    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().theme, AppStyles.tema(AppPalette.esmeralda, Brightness.light));
    expect(
      app().darkTheme,
      AppStyles.tema(AppPalette.esmeralda, Brightness.dark),
    );

    // Los anillos del contador llevan los colores de la paleta.
    final kcal = tester.widget<NutrientRing>(find.byType(NutrientRing).first);
    expect(kcal.color, AppPalette.esmeralda.anillosClaros.kcal);

    // Cada pestaña tiene la barra con el degradado de la paleta.
    for (final pestana in ['Calorías', 'Alimentos', 'Recetas', 'Compras']) {
      await tester.tap(find.text(pestana).last);
      await tester.pumpAndSettle();
      final barra = find.descendant(
        of: find.byType(AppBar).hitTestable(),
        matching: find.byType(AppBarGradient),
      );
      expect(barra, findsOneWidget, reason: pestana);
      final caja = tester.widget<DecoratedBox>(
        find.descendant(of: barra, matching: find.byType(DecoratedBox)),
      );
      final degradado =
          (caja.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(
        degradado.colors,
        AppPalette.esmeralda.barraClara,
        reason: pestana,
      );
    }

    // Cambiar de paleta repinta la app sin reiniciarla.
    await container
        .read(paletteProvider.notifier)
        .setPalette(AppPalette.frambuesa);
    await tester.pumpAndSettle();
    expect(app().theme, AppStyles.tema(AppPalette.frambuesa, Brightness.light));
    final contexto = tester.element(find.byType(AppBarGradient).last);
    expect(contexto.colores.barraInicio, AppPalette.frambuesa.barraClara.first);
    await unmount(tester);
  });
}

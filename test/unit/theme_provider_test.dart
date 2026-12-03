import 'package:cal_counter/core/palettes.dart';
import 'package:cal_counter/presentation/providers/theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PaletteNotifier', () {
    Future<AppPalette> cargada(Map<String, Object> prefs) async {
      SharedPreferences.setMockInitialValues(prefs);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      // Mientras carga, la de por defecto (sin saltos de color al abrir).
      expect(container.read(paletteProvider), AppPalette.porDefecto);
      await pumpEventQueue();
      return container.read(paletteProvider);
    }

    test('sin preferencia: la de por defecto', () async {
      expect(await cargada({}), AppPalette.porDefecto);
    });

    test('carga la guardada', () async {
      expect(
        await cargada({PaletteNotifier.clave: 'atardecer'}),
        AppPalette.atardecer,
      );
    });

    test('una que ya no existe: la de por defecto', () async {
      expect(
        await cargada({PaletteNotifier.clave: 'sepia'}),
        AppPalette.porDefecto,
      );
    });

    test('setPalette cambia el estado y la guarda', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpEventQueue();
      await container
          .read(paletteProvider.notifier)
          .setPalette(AppPalette.medianoche);
      expect(container.read(paletteProvider), AppPalette.medianoche);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(PaletteNotifier.clave), 'medianoche');
    });
  });

  group('ThemeNotifier.isDarkFor', () {
    test('con "sistema" refleja el brillo del sistema (antes el interruptor '
        'mostraba "claro" con el tema oscuro)', () {
      expect(
        ThemeNotifier.isDarkFor(ThemeMode.system, Brightness.dark),
        isTrue,
      );
      expect(
        ThemeNotifier.isDarkFor(ThemeMode.system, Brightness.light),
        isFalse,
      );
    });

    test('modos explícitos ignoran el sistema', () {
      expect(ThemeNotifier.isDarkFor(ThemeMode.dark, Brightness.light), isTrue);
      expect(
        ThemeNotifier.isDarkFor(ThemeMode.light, Brightness.dark),
        isFalse,
      );
    });
  });
}

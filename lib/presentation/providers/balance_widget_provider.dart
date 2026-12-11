import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/palettes.dart';
import '../../domain/services/dates.dart';
import '../../domain/services/home_screen_widget.dart';
import 'home_provider.dart';
import 'settings_provider.dart';
import 'theme_provider.dart';

/// Datos del widget «Balance del día» de la pantalla de inicio: los mismos
/// totales y objetivos que los anillos de Calorías (`HomeView`), con los
/// colores de la paleta y el estilo del widget elegidos. Null mientras se carga el día o si falló.
final balanceWidgetDataProvider = Provider<BalanceWidgetData?>((ref) {
  final dia = ref.watch(homeProvider);
  if (dia.isLoading || dia.error != null) return null;
  final ajustes = ref.watch(settingsProvider);
  final paleta = ref.watch(paletteProvider);
  return BalanceWidgetData(
    fecha: dateKey(dia.selectedDate),
    kcal: dia.totalKcal,
    kcalObjetivo: ajustes.kcalTarget.toDouble(),
    proteinas: dia.totalProteins,
    proteinasObjetivo: ajustes.proteinsRequired,
    grasas: dia.totalFats,
    grasasObjetivo: ajustes.fatsRequired,
    carbohidratos: dia.totalCarbs,
    carbohidratosObjetivo: ajustes.carbsRequired,
    coloresClaros: _colores(paleta, Brightness.light),
    coloresOscuros: _colores(paleta, Brightness.dark),
    estilo: ref.watch(widgetStyleProvider),
  );
});

List<int> _colores(AppPalette paleta, Brightness brillo) {
  final a = paleta.anillos(brillo);
  return [
    for (final c in [a.kcal, a.proteinas, a.grasas, a.carbohidratos])
      c.toARGB32(),
  ];
}

/// Mantiene al día el widget de la pantalla de inicio: le envía los datos
/// cada vez que cambian (una ingesta, los objetivos, la paleta, el estilo o
/// el día).
/// Datos iguales no se reenvían. Se escucha en `MainShell`.
final balanceWidgetSyncProvider = Provider<void>((ref) {
  final widget = ref.watch(homeScreenWidgetProvider);
  ref.listen<BalanceWidgetData?>(balanceWidgetDataProvider, (_, datos) {
    if (datos != null) widget.mostrarBalance(datos);
  }, fireImmediately: true);
});

/// Estilo del widget elegido en Ajustes → Apariencia.
final widgetStyleProvider =
    StateNotifierProvider<WidgetStyleNotifier, WidgetStyle>(
      (ref) => WidgetStyleNotifier(),
    );

/// Estilo del widget guardado en SharedPreferences: el nombre de cada opción
/// con la clave `widget_<opción>`. Mientras se carga, el de por defecto.
class WidgetStyleNotifier extends StateNotifier<WidgetStyle> {
  static const String prefijo = 'widget_';

  /// Una elección hecha antes de terminar la carga no se pisa con lo
  /// guardado (que puede estar a medio escribir).
  bool _elegido = false;

  WidgetStyleNotifier() : super(const WidgetStyle()) {
    _cargar();
  }

  Future<void> _cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final guardado = WidgetStyle.leer((c) => prefs.getString('$prefijo$c'));
    if (mounted && !_elegido) state = guardado;
  }

  Future<void> set(WidgetStyle estilo) async {
    _elegido = true;
    state = estilo;
    final prefs = await SharedPreferences.getInstance();
    for (final MapEntry(:key, :value) in estilo.opciones.entries) {
      await prefs.setString('$prefijo$key', value.name);
    }
  }
}

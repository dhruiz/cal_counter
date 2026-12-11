import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/palettes.dart';
import '../../domain/services/dates.dart';
import '../../domain/services/home_screen_widget.dart';
import 'home_provider.dart';
import 'settings_provider.dart';
import 'theme_provider.dart';

/// Datos del widget «Balance del día» de la pantalla de inicio: los mismos
/// totales y objetivos que los anillos de Calorías (`HomeView`), con los
/// colores de la paleta elegida. Null mientras se carga el día o si falló.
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
/// cada vez que cambian (una ingesta, los objetivos, la paleta o el día).
/// Datos iguales no se reenvían. Se escucha en `MainShell`.
final balanceWidgetSyncProvider = Provider<void>((ref) {
  final widget = ref.watch(homeScreenWidgetProvider);
  ref.listen<BalanceWidgetData?>(balanceWidgetDataProvider, (_, datos) {
    if (datos != null) widget.mostrarBalance(datos);
  }, fireImmediately: true);
});

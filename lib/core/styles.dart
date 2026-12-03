import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'palettes.dart';

/// Tema de la app y medidas comunes. Los colores no se escriben en las
/// vistas: salen del esquema (`Theme.of(context).colorScheme`) o de
/// `context.colores` (`AppColors`), que cambian con la paleta elegida en
/// Ajustes → Apariencia y con el modo claro u oscuro.
class AppStyles {
  // Sizes & Paddings
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;

  static const double borderRadius = 12.0;
  static const double borderRadiusCard = 16.0;

  /// Texto secundario (subtítulos, detalles, cifras de apoyo).
  static TextStyle etiqueta(BuildContext context) =>
      TextStyle(fontSize: 14, color: context.colores.neutro);

  static final Map<(AppPalette, Brightness), ThemeData> _temas = {};

  /// Tema de [paleta] con el brillo [brillo] (se calcula una vez).
  static ThemeData tema(AppPalette paleta, Brightness brillo) =>
      _temas[(paleta, brillo)] ??= _crearTema(paleta, brillo);

  static ThemeData _crearTema(AppPalette paleta, Brightness brillo) {
    final oscuro = brillo == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: paleta.semilla,
      brightness: brillo,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );
    // Los terciarios salen del acento: dan un segundo tono a la paleta. Con
    // `fidelity` el contenedor es el propio acento (botones flotantes).
    final acento = ColorScheme.fromSeed(
      seedColor: paleta.acento,
      brightness: brillo,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    final primarioClaro = oscuro ? null : paleta.primarioClaro;
    final contenedor = paleta.contenedor(brillo);
    final scheme = base.copyWith(
      primary: primarioClaro,
      onPrimary: primarioClaro == null ? null : Colors.white,
      primaryContainer: contenedor?.$1,
      onPrimaryContainer: contenedor?.$2,
      tertiary: acento.primary,
      onTertiary: acento.onPrimary,
      tertiaryContainer: acento.primaryContainer,
      onTertiaryContainer: acento.onPrimaryContainer,
      tertiaryFixed: acento.primaryFixed,
      tertiaryFixedDim: acento.primaryFixedDim,
      onTertiaryFixed: acento.onPrimaryFixed,
      onTertiaryFixedVariant: acento.onPrimaryFixedVariant,
    );
    final colores = AppColors.de(paleta, scheme);
    final redondeo = BorderRadius.circular(borderRadius);
    final tipografia = ThemeData(brightness: brillo).textTheme;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [colores],
      appBarTheme: AppBarTheme(
        // El degradado lo pinta `AppBarGradient` (flexibleSpace); este color
        // es el de una barra sin él y el que decide el color de los iconos
        // de la barra de estado.
        backgroundColor: colores.barraInicio,
        foregroundColor: colores.sobreBarra,
        elevation: 0,
        scrolledUnderElevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.4),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: tipografia.titleLarge?.copyWith(
          color: colores.sobreBarra,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: oscuro ? 0 : 1,
        color: oscuro ? scheme.surfaceContainer : scheme.surfaceContainerLow,
        shadowColor: scheme.shadow.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadiusCard),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.tertiaryContainer,
        foregroundColor: scheme.onTertiaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => tipografia.labelMedium?.copyWith(
            color: s.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(borderRadius: redondeo),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: redondeo),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'palettes.dart';

/// Colores con significado que Material 3 no trae en su `ColorScheme`
/// (éxito, aviso, información), los anillos del contador y el degradado de
/// la barra superior. Viajan en el tema como `ThemeExtension` y cambian con
/// la paleta y con el modo claro u oscuro: las vistas los leen con
/// `context.colores`, nunca con valores fijos.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Correcto, completo, más barato.
  final Color exito;

  /// Pendiente, falta un dato, revisar.
  final Color aviso;

  /// Información, valores aproximados, consejos.
  final Color info;

  /// Error, borrar, exceso.
  final Color peligro;

  /// Textos e iconos secundarios.
  final Color neutro;

  /// Estrella de las recetas favoritas.
  final Color favorito;

  final Color anilloKcal;
  final Color anilloProteinas;
  final Color anilloGrasas;
  final Color anilloCarbohidratos;

  /// Tramo de sobreingesta de los anillos.
  final Color anilloExceso;

  /// Degradado de la barra superior y de las cabeceras destacadas.
  final Color barraInicio;
  final Color barraFin;

  /// Texto e iconos sobre el degradado.
  final Color sobreBarra;

  /// Color de la paleta claro y vivo, visible sobre fondos oscuros o sobre
  /// la imagen de la cámara (marco del escáner), en los dos modos.
  final Color vivo;

  const AppColors({
    required this.exito,
    required this.aviso,
    required this.info,
    required this.peligro,
    required this.neutro,
    required this.favorito,
    required this.anilloKcal,
    required this.anilloProteinas,
    required this.anilloGrasas,
    required this.anilloCarbohidratos,
    required this.anilloExceso,
    required this.barraInicio,
    required this.barraFin,
    required this.sobreBarra,
    required this.vivo,
  });

  /// Colores de [paleta] para el esquema [scheme] (que da el brillo y el
  /// color neutro, teñido con la paleta).
  factory AppColors.de(AppPalette paleta, ColorScheme scheme) {
    final oscuro = scheme.brightness == Brightness.dark;
    final anillos = paleta.anillos(scheme.brightness);
    final barra = paleta.barra(scheme.brightness);
    return AppColors(
      // Tonos 700 en claro (texto legible sobre blanco, ≥ 4,5:1) y 300-400
      // en oscuro (legibles sobre el fondo oscuro).
      exito: oscuro ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
      aviso: oscuro ? const Color(0xFFFB923C) : const Color(0xFFC2410C),
      info: oscuro ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
      peligro: oscuro ? const Color(0xFFF87171) : const Color(0xFFC62828),
      neutro: scheme.onSurfaceVariant,
      favorito: oscuro ? const Color(0xFFFBBF24) : const Color(0xFFC2680A),
      anilloKcal: anillos.kcal,
      anilloProteinas: anillos.proteinas,
      anilloGrasas: anillos.grasas,
      anilloCarbohidratos: anillos.carbohidratos,
      anilloExceso: oscuro ? const Color(0xFFF87171) : const Color(0xFFC62828),
      barraInicio: barra.first,
      barraFin: barra.last,
      sobreBarra: Colors.white,
      vivo: paleta.anillosOscuros.kcal,
    );
  }

  /// Degradado de la barra superior (de izquierda a derecha).
  LinearGradient get degradadoBarra => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [barraInicio, barraFin],
  );

  /// Texto legible sobre un fondo [fondo] de color sólido (distintivos
  /// rellenos, fondo de "deslizar para borrar"...): blanco o casi negro, el
  /// que más contraste.
  static Color textoSobre(Color fondo) =>
      contraste(Colors.white, fondo) >= contraste(_casiNegro, fondo)
      ? Colors.white
      : _casiNegro;

  static const Color _casiNegro = Color(0xFF1C1B1F);

  /// Contraste WCAG entre dos colores opacos (de 1 a 21).
  static double contraste(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  @override
  AppColors copyWith({
    Color? exito,
    Color? aviso,
    Color? info,
    Color? peligro,
    Color? neutro,
    Color? favorito,
    Color? anilloKcal,
    Color? anilloProteinas,
    Color? anilloGrasas,
    Color? anilloCarbohidratos,
    Color? anilloExceso,
    Color? barraInicio,
    Color? barraFin,
    Color? sobreBarra,
    Color? vivo,
  }) => AppColors(
    exito: exito ?? this.exito,
    aviso: aviso ?? this.aviso,
    info: info ?? this.info,
    peligro: peligro ?? this.peligro,
    neutro: neutro ?? this.neutro,
    favorito: favorito ?? this.favorito,
    anilloKcal: anilloKcal ?? this.anilloKcal,
    anilloProteinas: anilloProteinas ?? this.anilloProteinas,
    anilloGrasas: anilloGrasas ?? this.anilloGrasas,
    anilloCarbohidratos: anilloCarbohidratos ?? this.anilloCarbohidratos,
    anilloExceso: anilloExceso ?? this.anilloExceso,
    barraInicio: barraInicio ?? this.barraInicio,
    barraFin: barraFin ?? this.barraFin,
    sobreBarra: sobreBarra ?? this.sobreBarra,
    vivo: vivo ?? this.vivo,
  );

  List<Color> get _todos => [
    exito,
    aviso,
    info,
    peligro,
    neutro,
    favorito,
    anilloKcal,
    anilloProteinas,
    anilloGrasas,
    anilloCarbohidratos,
    anilloExceso,
    barraInicio,
    barraFin,
    sobreBarra,
    vivo,
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AppColors) return false;
    final a = _todos;
    final b = other._todos;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_todos);

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      exito: l(exito, other.exito),
      aviso: l(aviso, other.aviso),
      info: l(info, other.info),
      peligro: l(peligro, other.peligro),
      neutro: l(neutro, other.neutro),
      favorito: l(favorito, other.favorito),
      anilloKcal: l(anilloKcal, other.anilloKcal),
      anilloProteinas: l(anilloProteinas, other.anilloProteinas),
      anilloGrasas: l(anilloGrasas, other.anilloGrasas),
      anilloCarbohidratos: l(anilloCarbohidratos, other.anilloCarbohidratos),
      anilloExceso: l(anilloExceso, other.anilloExceso),
      barraInicio: l(barraInicio, other.barraInicio),
      barraFin: l(barraFin, other.barraFin),
      sobreBarra: l(sobreBarra, other.sobreBarra),
      vivo: l(vivo, other.vivo),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// Colores de la paleta activa. Sin la extensión en el tema (un
  /// `MaterialApp` sin el tema de la app, como en algunos tests) se usan los
  /// de la paleta por defecto sobre el esquema que haya.
  AppColors get colores {
    final theme = Theme.of(this);
    return theme.extension<AppColors>() ??
        AppColors.de(AppPalette.porDefecto, theme.colorScheme);
  }
}

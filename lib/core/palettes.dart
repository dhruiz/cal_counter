import 'package:flutter/material.dart';

/// Colores de los anillos del contador de calorías para un brillo.
@immutable
class RingColors {
  final Color kcal;
  final Color proteinas;
  final Color grasas;
  final Color carbohidratos;

  const RingColors({
    required this.kcal,
    required this.proteinas,
    required this.grasas,
    required this.carbohidratos,
  });

  List<Color> get todos => [kcal, proteinas, grasas, carbohidratos];
}

/// Paletas de colores de la app (Ajustes → Apariencia). Cada una sirve
/// para el tema claro y el oscuro:
///
/// - [semilla] genera el esquema de Material 3 (`ColorScheme.fromSeed`,
///   variante `vibrant`) y [acento] sustituye a los colores terciarios.
/// - [barraClara]/[barraOscura]: degradado de la barra superior y de las
///   cabeceras; el texto va siempre en blanco (contraste ≥ 3:1, lo comprueba
///   un test).
/// - [anillosClaros]/[anillosOscuros]: los cuatro anillos del contador, más
///   claros en el tema oscuro para que destaquen sobre el fondo.
enum AppPalette {
  violeta(
    nombre: 'Violeta',
    descripcion: 'Violeta eléctrico con toques fucsia',
    semilla: Color(0xFF7C3AED),
    acento: Color(0xFFDB2777),
    barraClara: [Color(0xFF6D28D9), Color(0xFFA21CAF)],
    barraOscura: [Color(0xFF5B21B6), Color(0xFF86198F)],
    anillosClaros: RingColors(
      kcal: Color(0xFF7C3AED),
      proteinas: Color(0xFFDB2777),
      grasas: Color(0xFFC2680A),
      carbohidratos: Color(0xFF0891B2),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFFA78BFA),
      proteinas: Color(0xFFF472B6),
      grasas: Color(0xFFFBBF24),
      carbohidratos: Color(0xFF22D3EE),
    ),
  ),
  oceano(
    nombre: 'Océano',
    descripcion: 'Azul profundo y turquesa',
    semilla: Color(0xFF0284C7),
    acento: Color(0xFF0D9488),
    barraClara: [Color(0xFF075985), Color(0xFF0E7490)],
    barraOscura: [Color(0xFF0C4A6E), Color(0xFF155E75)],
    anillosClaros: RingColors(
      kcal: Color(0xFF0284C7),
      proteinas: Color(0xFF0D9488),
      grasas: Color(0xFFEA580C),
      carbohidratos: Color(0xFF6366F1),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFF38BDF8),
      proteinas: Color(0xFF2DD4BF),
      grasas: Color(0xFFFB923C),
      carbohidratos: Color(0xFF818CF8),
    ),
  ),
  esmeralda(
    nombre: 'Esmeralda',
    descripcion: 'Verde fresco con brillo lima',
    semilla: Color(0xFF059669),
    acento: Color(0xFF65A30D),
    // El contenedor del esquema es verde neón: uno más suave.
    contenedorClaro: (Color(0xFFB6F2D5), Color(0xFF00513A)),
    contenedorOscuro: (Color(0xFF005137), Color(0xFFA9F2CC)),
    barraClara: [Color(0xFF047857), Color(0xFF0F766E)],
    barraOscura: [Color(0xFF065F46), Color(0xFF115E59)],
    anillosClaros: RingColors(
      kcal: Color(0xFF059669),
      proteinas: Color(0xFF0284C7),
      grasas: Color(0xFFC2680A),
      carbohidratos: Color(0xFF558B0E),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFF34D399),
      proteinas: Color(0xFF38BDF8),
      grasas: Color(0xFFFBBF24),
      carbohidratos: Color(0xFFA3E635),
    ),
  ),
  atardecer(
    nombre: 'Atardecer',
    descripcion: 'Naranja cálido que se funde en coral',
    semilla: Color(0xFFF97316),
    acento: Color(0xFFE11D48),
    // El tono 40 del esquema es marrón: en claro, un naranja más vivo.
    primarioClaro: Color(0xFFC2410C),
    barraClara: [Color(0xFFC2410C), Color(0xFFBE123C)],
    barraOscura: [Color(0xFF9A3412), Color(0xFF9F1239)],
    anillosClaros: RingColors(
      kcal: Color(0xFFEA580C),
      proteinas: Color(0xFFC026D3),
      grasas: Color(0xFFB47A00),
      carbohidratos: Color(0xFF0284C7),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFFFB923C),
      proteinas: Color(0xFFE879F9),
      grasas: Color(0xFFFACC15),
      carbohidratos: Color(0xFF38BDF8),
    ),
  ),
  frambuesa(
    nombre: 'Frambuesa',
    descripcion: 'Rosa intenso y morado',
    semilla: Color(0xFFDB2777),
    acento: Color(0xFF9333EA),
    barraClara: [Color(0xFFBE185D), Color(0xFF7E22CE)],
    barraOscura: [Color(0xFF9D174D), Color(0xFF6B21A8)],
    anillosClaros: RingColors(
      kcal: Color(0xFFDB2777),
      proteinas: Color(0xFF9333EA),
      grasas: Color(0xFFEA580C),
      carbohidratos: Color(0xFF0D9488),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFFF472B6),
      proteinas: Color(0xFFC084FC),
      grasas: Color(0xFFFB923C),
      carbohidratos: Color(0xFF2DD4BF),
    ),
  ),
  medianoche(
    nombre: 'Medianoche',
    descripcion: 'Índigo nocturno con destellos cian',
    semilla: Color(0xFF4F46E5),
    acento: Color(0xFF0891B2),
    // En oscuro, un índigo menos eléctrico.
    contenedorOscuro: (Color(0xFF3A2FB8), Color(0xFFE2DFFF)),
    barraClara: [Color(0xFF3730A3), Color(0xFF1E40AF)],
    barraOscura: [Color(0xFF312E81), Color(0xFF1E3A8A)],
    anillosClaros: RingColors(
      kcal: Color(0xFF4F46E5),
      proteinas: Color(0xFF0891B2),
      grasas: Color(0xFFC2680A),
      carbohidratos: Color(0xFFDB2777),
    ),
    anillosOscuros: RingColors(
      kcal: Color(0xFF818CF8),
      proteinas: Color(0xFF22D3EE),
      grasas: Color(0xFFFBBF24),
      carbohidratos: Color(0xFFF472B6),
    ),
  );

  final String nombre;
  final String descripcion;
  final Color semilla;
  final Color acento;
  final List<Color> barraClara;
  final List<Color> barraOscura;
  final RingColors anillosClaros;
  final RingColors anillosOscuros;

  /// Color primario del tema claro si el del esquema no convence (texto
  /// blanco encima con contraste ≥ 4,5:1). Null = el del esquema.
  final Color? primarioClaro;

  /// Contenedor primario (fondo, texto) si el del esquema es demasiado
  /// chillón: indicador de la barra inferior, recuadro de raciones...
  final (Color, Color)? contenedorClaro;
  final (Color, Color)? contenedorOscuro;

  const AppPalette({
    required this.nombre,
    required this.descripcion,
    required this.semilla,
    required this.acento,
    this.primarioClaro,
    this.contenedorClaro,
    this.contenedorOscuro,
    required this.barraClara,
    required this.barraOscura,
    required this.anillosClaros,
    required this.anillosOscuros,
  });

  /// La de una instalación nueva (la más parecida al morado de siempre).
  static const AppPalette porDefecto = AppPalette.violeta;

  List<Color> barra(Brightness brillo) =>
      brillo == Brightness.dark ? barraOscura : barraClara;

  RingColors anillos(Brightness brillo) =>
      brillo == Brightness.dark ? anillosOscuros : anillosClaros;

  (Color, Color)? contenedor(Brightness brillo) =>
      brillo == Brightness.dark ? contenedorOscuro : contenedorClaro;

  /// Paleta guardada por su [name]; una desconocida (dato antiguo o
  /// corrupto) da la de por defecto.
  static AppPalette porNombre(String? nombre) => AppPalette.values.firstWhere(
    (p) => p.name == nombre,
    orElse: () => porDefecto,
  );
}

import 'package:equatable/equatable.dart';

/// Opción del estilo del widget, con su nombre para la interfaz.
abstract interface class WidgetStyleOption {
  String get nombre;
}

/// Fondo del widget «Balance del día».
enum WidgetFondo implements WidgetStyleOption {
  opaco('Opaco', 1),
  translucido('Translúcido', 0.65),

  /// Sin fondo: el texto, claro u oscuro según el fondo de pantalla.
  transparente('Transparente', 0);

  @override
  final String nombre;
  final double opacidad;
  const WidgetFondo(this.nombre, this.opacidad);
}

/// Colores del widget: la paleta de la app o los del sistema (Material You,
/// Android 12+, que salen del fondo de pantalla; antes, los de la app).
enum WidgetColores implements WidgetStyleOption {
  app('Paleta de la app'),
  sistema('Del sistema');

  @override
  final String nombre;
  const WidgetColores(this.nombre);
}

/// Esquinas del fondo. [radio] (dp) es el de los dibujables del widget
/// (`widget_fondo*.xml`); el del sistema lo pone Android 12+ y aquí es
/// aproximado.
enum WidgetForma implements WidgetStyleOption {
  sistema('Sistema', 20),
  recta('Recta', 6),
  redonda('Redonda', 32),
  pildora('Píldora', double.infinity);

  @override
  final String nombre;
  final double radio;
  const WidgetForma(this.nombre, this.radio);
}

/// Tamaño de los textos ([escala] sobre 12 sp los nombres y 11 sp el
/// resto). El del widget lo pone el lanzador: los anillos ocupan lo que
/// queda.
enum WidgetTexto implements WidgetStyleOption {
  pequeno('Pequeño', 0.85),
  normal('Normal', 1),
  grande('Grande', 1.2);

  @override
  final String nombre;
  final double escala;
  const WidgetTexto(this.nombre, this.escala);
}

/// Grosor del trazo de los anillos respecto a su diámetro.
enum WidgetGrosor implements WidgetStyleOption {
  fino('Fino', 0.06),
  normal('Normal', 0.09),
  grueso('Grueso', 0.13);

  @override
  final String nombre;
  final double fraccion;
  const WidgetGrosor(this.nombre, this.fraccion);
}

/// Estilo del widget «Balance del día» (Ajustes → Apariencia).
class WidgetStyle extends Equatable {
  final WidgetFondo fondo;
  final WidgetColores colores;
  final WidgetForma forma;
  final WidgetTexto texto;
  final WidgetGrosor grosor;

  const WidgetStyle({
    this.fondo = WidgetFondo.opaco,
    this.colores = WidgetColores.app,
    this.forma = WidgetForma.sistema,
    this.texto = WidgetTexto.normal,
    this.grosor = WidgetGrosor.normal,
  });

  /// El guardado con [opciones]: [leer] da el nombre de cada opción por su
  /// clave. Una que falta o ya no existe queda con su valor por defecto.
  factory WidgetStyle.leer(String? Function(String clave) leer) {
    const d = WidgetStyle();
    T opcion<T extends Enum>(String clave, List<T> valores, T defecto) =>
        valores.asNameMap()[leer(clave)] ?? defecto;
    return WidgetStyle(
      fondo: opcion('fondo', WidgetFondo.values, d.fondo),
      colores: opcion('colores', WidgetColores.values, d.colores),
      forma: opcion('forma', WidgetForma.values, d.forma),
      texto: opcion('texto', WidgetTexto.values, d.texto),
      grosor: opcion('grosor', WidgetGrosor.values, d.grosor),
    );
  }

  /// Cada opción por su clave (para guardarlas por su nombre).
  Map<String, Enum> get opciones => {
    'fondo': fondo,
    'colores': colores,
    'forma': forma,
    'texto': texto,
    'grosor': grosor,
  };

  WidgetStyle copyWith({
    WidgetFondo? fondo,
    WidgetColores? colores,
    WidgetForma? forma,
    WidgetTexto? texto,
    WidgetGrosor? grosor,
  }) => WidgetStyle(
    fondo: fondo ?? this.fondo,
    colores: colores ?? this.colores,
    forma: forma ?? this.forma,
    texto: texto ?? this.texto,
    grosor: grosor ?? this.grosor,
  );

  /// Parte del mensaje para Android: valores, no nombres, para no repetir
  /// las tablas en `BalanceWidget.kt`.
  Map<String, Object> toMap() => {
    'opacidadFondo': fondo.opacidad,
    'colores': colores.name,
    'forma': forma.name,
    'escalaTexto': texto.escala,
    'grosor': grosor.fraccion,
  };

  @override
  List<Object?> get props => [fondo, colores, forma, texto, grosor];
}

/// Lo que muestra el widget «Balance del día» de la pantalla de inicio del
/// móvil: los cuatro anillos de Calorías (lo consumido frente al objetivo)
/// y sus colores en claro y en oscuro, con el estilo elegido.
///
/// El widget lo dibuja Android con estos datos; la app se los envía cada vez
/// que cambian. Si [fecha] no es la de hoy, el widget muestra el día vacío
/// (pasó la medianoche sin abrir la app).
class BalanceWidgetData extends Equatable {
  /// Día de los totales, `YYYY-MM-DD`.
  final String fecha;

  final double kcal;
  final double kcalObjetivo;
  final double proteinas;
  final double proteinasObjetivo;
  final double grasas;
  final double grasasObjetivo;
  final double carbohidratos;
  final double carbohidratosObjetivo;

  /// Colores ARGB de los anillos (calorías, proteínas, grasas y
  /// carbohidratos) con el tema claro y con el oscuro.
  final List<int> coloresClaros;
  final List<int> coloresOscuros;

  final WidgetStyle estilo;

  const BalanceWidgetData({
    required this.fecha,
    required this.kcal,
    required this.kcalObjetivo,
    required this.proteinas,
    required this.proteinasObjetivo,
    required this.grasas,
    required this.grasasObjetivo,
    required this.carbohidratos,
    required this.carbohidratosObjetivo,
    required this.coloresClaros,
    required this.coloresOscuros,
    this.estilo = const WidgetStyle(),
  });

  /// Mensaje para Android (claves que lee `BalanceWidget.kt`).
  Map<String, Object> toMap() => {
    'fecha': fecha,
    'kcal': kcal,
    'kcalObjetivo': kcalObjetivo,
    'proteinas': proteinas,
    'proteinasObjetivo': proteinasObjetivo,
    'grasas': grasas,
    'grasasObjetivo': grasasObjetivo,
    'carbohidratos': carbohidratos,
    'carbohidratosObjetivo': carbohidratosObjetivo,
    'coloresClaros': coloresClaros,
    'coloresOscuros': coloresOscuros,
    ...estilo.toMap(),
  };

  @override
  List<Object?> get props => [
    fecha,
    kcal,
    kcalObjetivo,
    proteinas,
    proteinasObjetivo,
    grasas,
    grasasObjetivo,
    carbohidratos,
    carbohidratosObjetivo,
    coloresClaros,
    coloresOscuros,
    estilo,
  ];
}

/// Widget de la pantalla de inicio del móvil. Sin widget en la plataforma
/// (o sin ninguno colocado) no hace nada. En tests se sustituye.
abstract class HomeScreenWidget {
  Future<void> mostrarBalance(BalanceWidgetData datos);
}

import 'package:equatable/equatable.dart';

/// Lo que muestra el widget «Balance del día» de la pantalla de inicio del
/// móvil: los cuatro anillos de Calorías (lo consumido frente al objetivo)
/// y sus colores en claro y en oscuro.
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
  ];
}

/// Widget de la pantalla de inicio del móvil. Sin widget en la plataforma
/// (o sin ninguno colocado) no hace nada. En tests se sustituye.
abstract class HomeScreenWidget {
  Future<void> mostrarBalance(BalanceWidgetData datos);
}

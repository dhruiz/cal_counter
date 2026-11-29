import 'package:equatable/equatable.dart';

/// Alimento registrado en una comida. Los valores están YA escalados a la
/// cantidad consumida y el nombre se copia: es un histórico inmutable aunque
/// el alimento del repertorio cambie o se borre. [alimentoId] es solo un
/// vínculo informativo (estadísticas, repetir).
class MealItem extends Equatable {
  final int? id;
  final int mealId;
  final int? alimentoId;
  final String alimento;
  final double cantidad; // g o ml
  final double grasas;
  final double carbohidratos;
  final double proteinas;
  final double kcal;

  /// Opcionales (v4): null si el alimento no tenía el dato (≠ 0).
  final double? grasasSaturadas;
  final double? azucares;
  final double? sal;

  const MealItem({
    this.id,
    required this.mealId,
    this.alimentoId,
    required this.alimento,
    required this.cantidad,
    required this.grasas,
    required this.carbohidratos,
    required this.proteinas,
    required this.kcal,
    this.grasasSaturadas,
    this.azucares,
    this.sal,
  });

  @override
  List<Object?> get props => [
    id,
    mealId,
    alimentoId,
    alimento,
    cantidad,
    grasas,
    carbohidratos,
    proteinas,
    kcal,
    grasasSaturadas,
    azucares,
    sal,
  ];
}

/// Suma de un nutriente que no todos los alimentos indican: el total de los
/// que lo tienen y cuántos no lo tienen.
class PartialTotal extends Equatable {
  final double total;
  final int conDato;
  final int sinDato;

  const PartialTotal({this.total = 0, this.conDato = 0, this.sinDato = 0});

  factory PartialTotal.of(Iterable<double?> valores) {
    var total = 0.0;
    var con = 0, sin = 0;
    for (final v in valores) {
      if (v == null) {
        sin++;
      } else {
        total += v;
        con++;
      }
    }
    return PartialTotal(total: total, conDato: con, sinDato: sin);
  }

  /// Ningún alimento registrado indica el dato (pero hay alimentos).
  bool get sinDatos => conDato == 0 && sinDato > 0;

  @override
  List<Object?> get props => [total, conDato, sinDato];
}

import '../entities/food.dart';
import '../entities/inventory.dart';
import 'dates.dart';
import 'ingredient_text.dart';
import 'package_content.dart';
import 'stock_estimate.dart';

/// Redondeo para mostrar una estimación sin aparentar más precisión de la
/// que tiene: 537 g → 540 g, 1234 g → 1,25 kg.
double roundStock(double v) {
  if (v < 10) return v.roundToDouble();
  if (v < 100) return (v / 5).round() * 5;
  if (v < 1000) return (v / 10).round() * 10;
  return (v / 50).round() * 50;
}

/// A cuartos hasta 3, a medios hasta 10 y luego entero.
double _redondearFraccion(double v) {
  final paso = v < 3 ? 4 : (v < 10 ? 2 : 1);
  return (v * paso).round() / paso;
}

/// "1½", "¾", "2" (ver [_redondearFraccion]). Null si redondea a 0.
String? stockFraction(double v) {
  final r = _redondearFraccion(v);
  if (r <= 0) return null;
  final entero = r.floor();
  final resto = r - entero;
  final frac = switch ((resto * 4).round()) {
    1 => '¼',
    2 => '½',
    3 => '¾',
    _ => '',
  };
  if (entero == 0) return frac;
  return '$entero$frac';
}

/// "(1½ paquetes)", "(½ paquete)", "(¾ de paquete)".
String? packagesText(double paquetes) {
  final f = stockFraction(paquetes);
  if (f == null) return null;
  final r = _redondearFraccion(paquetes);
  if (r < 1) return f == '½' ? '½ paquete' : '$f de paquete';
  return r == 1 ? '1 paquete' : '$f paquetes';
}

/// Cantidad en [unidad] para leer: "600 g", "1,25 kg", "10 uds.".
String stockAmountText(double cantidad, ContentUnit unidad) {
  if (unidad == ContentUnit.ud) {
    return formatContenido(cantidad.roundToDouble(), unidad);
  }
  return humanQuantity(roundStock(cantidad), unidad.clave);
}

/// Lo que queda, para mostrar: "Se acabó", "≈ 600 g (1½ paquetes)",
/// "≈ 10 uds.", "menos de 1 ud.".
String stockQuantityText(StockEstimate e) {
  if (e.agotado) return 'Se acabó';
  if (e.unidad == ContentUnit.ud) {
    if (e.cantidad < 1) return 'menos de 1 ud.';
    return '≈ ${stockAmountText(e.cantidad, e.unidad)}';
  }
  final texto = '≈ ${stockAmountText(e.cantidad, e.unidad)}';
  final ref = e.referencia;
  if (e.esPlato || ref == null || ref <= 0) return texto;
  final p = packagesText(e.cantidad / ref);
  return p == null ? texto : '$texto ($p)';
}

/// "hoy", "ayer", "hace 3 días", "hace 2 semanas", "hace 2 meses".
String agoText(DateTime dia, DateTime hoy) {
  final d = (dateOnly(hoy).difference(dateOnly(dia)).inHours / 24).round();
  if (d <= 0) return 'hoy';
  if (d == 1) return 'ayer';
  if (d < 14) return 'hace $d días';
  if (d < 60) return 'hace ${d ~/ 7} semanas';
  return 'hace ${d ~/ 30} meses';
}

/// "Contado hace 2 días", "Estimado · contado hace 5 semanas",
/// "Estimado · sin recuento".
String reliabilityText(StockEstimate e, DateTime hoy) {
  final r = e.ultimoRecuento;
  if (r == null) return 'Estimado · sin recuento';
  final cuando = agoText(r, hoy);
  return e.fiabilidad == StockReliability.alta
      ? 'Contado $cuando'
      : 'Estimado · contado $cuando';
}

/// "Sueles comprarlo cada ~12 días · la última vez hace 15 días".
String rhythmText(PurchaseRhythm r, DateTime hoy) {
  final n = r.intervaloDias.round();
  return 'Sueles comprarlo cada ~$n ${n == 1 ? 'día' : 'días'} · '
      'la última vez ${agoText(r.ultima, hoy)}';
}

/// Por qué conviene comprarlo (o mirar cuánto queda), o null.
String? lowStockReason(StockEstimate e) {
  if (e.agotado) return 'Se acabó';
  if (e.quedaPoco) return 'Queda poco';
  if (e.quizaPoco) return 'Quizá quede poco: por tu ritmo de compra ya tocaría';
  return null;
}

/// Una línea del historial del inventario de un alimento.
class StockHistoryEntry {
  final DateTime dia;
  final String concepto;

  /// Cantidad en su unidad: con signo si suma o resta, absoluta si fija lo
  /// que había ([absoluto]). Null si no se sabe (compra sin contenido).
  final double? cantidad;
  final ContentUnit unidad;
  final bool absoluto;

  /// El movimiento, si se puede borrar desde aquí (las compras y lo comido
  /// se borran donde se registraron).
  final InventoryMovement? movimiento;

  const StockHistoryEntry({
    required this.dia,
    required this.concepto,
    required this.cantidad,
    required this.unidad,
    this.absoluto = false,
    this.movimiento,
  });

  /// "+800 g", "−150 g", "= 2 uds.", "?".
  String get cantidadTexto {
    final q = cantidad;
    if (q == null) return '?';
    final t = unidad == ContentUnit.ud
        ? formatContenido(q.abs(), unidad)
        : humanQuantity(q.abs(), unidad.clave);
    if (absoluto) return '= $t';
    return q < 0 ? '−$t' : '+$t';
  }
}

/// Historial de lo que entra y sale de un alimento, del más reciente al más
/// antiguo: compras, lo comido (por día), platos cocinados, ingredientes de
/// recetas, gastos y recuentos.
List<StockHistoryEntry> stockHistory(FoodStockData d) {
  final base = ContentUnit.of(d.alimento.unidad);
  final porId = {for (final p in d.presentaciones) p.id: p};
  final out = <(StockHistoryEntry, int)>[];
  for (final c in d.compras) {
    final p = porId[c.presentacionId];
    final q = purchaseAmount(c, p, d.alimento.unidad);
    final envase = p == null || p.descripcion.trim().isEmpty
        ? ''
        : ' · ${p.descripcion.trim()}';
    out.add((
      StockHistoryEntry(
        dia: dateOnly(c.fecha),
        concepto: c.unidades > 1
            ? 'Compra (${c.unidades} uds.)$envase'
            : 'Compra$envase',
        cantidad: q?.cantidad,
        unidad: q?.unidad ?? base,
      ),
      1,
    ));
  }
  final comidoPorDia = <DateTime, double>{};
  for (final i in d.comido) {
    final dia = dateOnly(i.fecha);
    comidoPorDia[dia] = (comidoPorDia[dia] ?? 0) + i.cantidad;
  }
  for (final e in comidoPorDia.entries) {
    out.add((
      StockHistoryEntry(
        dia: e.key,
        concepto: 'Apuntado en el contador',
        cantidad: -e.value,
        unidad: base,
      ),
      2,
    ));
  }
  for (final m in d.movimientos) {
    out.add((
      StockHistoryEntry(
        dia: dateOnly(m.fecha),
        concepto: switch (m.tipo) {
          InventoryMovementType.recuento => 'Recuento',
          InventoryMovementType.saldo => 'Saldo del historial antiguo',
          InventoryMovementType.cocinado => 'Cocinado',
          InventoryMovementType.receta => 'Usado en una receta',
          InventoryMovementType.comida => 'Apuntado en el contador',
          InventoryMovementType.gasto => 'Gastado',
        },
        cantidad: m.cantidad,
        unidad: m.unidad,
        absoluto: m.tipo.esAbsoluto,
        movimiento: m.tipo == InventoryMovementType.saldo ? null : m,
      ),
      3,
    ));
  }
  int creado(StockHistoryEntry e) =>
      e.movimiento?.creado?.millisecondsSinceEpoch ?? 0;
  out.sort((a, b) {
    final f = b.$1.dia.compareTo(a.$1.dia);
    if (f != 0) return f;
    final o = b.$2.compareTo(a.$2);
    if (o != 0) return o;
    return creado(b.$1).compareTo(creado(a.$1));
  });
  return [for (final e in out) e.$1];
}

/// Botón de un recuento rápido: quedan [cantidad] (en la unidad de la
/// estimación).
class StockCountOption {
  /// "Se acabó", "½", "1½", "6", "Todo".
  final String etiqueta;

  /// Lo que supone, si aclara algo: "200 g".
  final String? detalle;
  final double cantidad;

  const StockCountOption(this.etiqueta, this.cantidad, {this.detalle});
}

/// Pregunta del recuento rápido: "¿Cuántos paquetes de 400 g quedan?".
String stockCountQuestion(StockEstimate e) {
  final ref = e.referencia;
  if (e.unidad == ContentUnit.ud) return '¿Cuántas unidades quedan?';
  if (ref == null || ref <= 0) return '¿Cuánto queda?';
  final cantidad = stockAmountText(ref, e.unidad);
  if (e.esPlato) return '¿Cuánto queda de lo que se cocinó ($cantidad)?';
  return '¿Cuántos paquetes de $cantidad quedan?';
}

/// Opciones de un toque para contar lo que queda: en paquetes de su
/// presentación de referencia, en partes de lo cocinado o en unidades. Sin
/// referencia solo «Se acabó» (lo demás se escribe).
List<StockCountOption> stockCountOptions(StockEstimate e) {
  const acabado = StockCountOption('Se acabó', 0);
  if (e.unidad == ContentUnit.ud) {
    final valores = <double>{1, 2, 3, 4, 5, 6, 8, 10, 12};
    final ref = e.referencia;
    if (ref != null && ref > 12) valores.add(ref.roundToDouble());
    return [
      acabado,
      for (final v in valores.toList()..sort())
        StockCountOption(formatQuantity(v), v),
    ];
  }
  final ref = e.referencia;
  if (ref == null || ref <= 0) return const [acabado];
  final fracciones = e.esPlato
      ? const [0.25, 0.5, 0.75, 1.0]
      : const [0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0];
  return [
    acabado,
    for (final f in fracciones)
      StockCountOption(
        e.esPlato && f == 1 ? 'Todo' : stockFraction(f)!,
        ref * f,
        detalle: stockAmountText(ref * f, e.unidad),
      ),
  ];
}

import 'dart:math' as math;

import '../entities/food.dart';
import '../entities/inventory.dart';
import 'dates.dart';
import 'quantity_parser.dart';

/// Qué tan fiable es lo que se estima que queda.
enum StockReliability {
  /// Contado hace 7 días o menos.
  alta,

  /// Contado hace un mes o menos, o comprado hace una semana o menos.
  media,

  /// Sin recuento reciente.
  baja,
}

/// Algo que impide contar parte de lo comprado o gastado.
enum StockIssueKind {
  /// Una presentación comprada no tiene contenido (no se sabe cuánto entró).
  contenidoDesconocido,

  /// Hay cantidades en unidades y otras en g/ml, y no se sabe cuánto pesa
  /// una unidad (una porción «unidad»).
  pesoUnidadDesconocido,
}

class StockIssue {
  final StockIssueKind tipo;

  /// La presentación sin contenido ([StockIssueKind.contenidoDesconocido]).
  final FoodPackage? presentacion;

  const StockIssue(this.tipo, {this.presentacion});

  @override
  bool operator ==(Object other) =>
      other is StockIssue &&
      other.tipo == tipo &&
      other.presentacion?.id == presentacion?.id;

  @override
  int get hashCode => Object.hash(tipo, presentacion?.id);
}

/// Cada cuánto se suele comprar un alimento (con 3 compras o más en días
/// distintos). Es una segunda estimación que no depende de apuntar lo que se
/// gasta: refleja lo que se consume en casa, cocine quien cocine.
class PurchaseRhythm {
  /// Días distintos con compra.
  final int compras;

  /// Días entre compras, de media.
  final double intervaloDias;
  final DateTime ultima;
  final int diasDesdeUltima;

  const PurchaseRhythm({
    required this.compras,
    required this.intervaloDias,
    required this.ultima,
    required this.diasDesdeUltima,
  });

  /// Ya pasó lo que suele pasar entre una compra y la siguiente.
  bool get toca => diasDesdeUltima >= intervaloDias.round();
}

/// Lo que se estima que queda de un alimento en casa, en [unidad].
class StockEstimate {
  final int alimentoId;

  /// Nunca negativa.
  final double cantidad;

  /// g o ml (la del alimento), o ud si se compra por unidades.
  final ContentUnit unidad;

  /// Se compra, se ha contado o se cocina, y no se dejó de seguir.
  final bool seguido;

  /// El usuario lo dejó de seguir.
  final bool oculto;
  final StockReliability fiabilidad;

  /// Día del último recuento (null = nunca, o hace más de 3 meses).
  final DateTime? ultimoRecuento;

  /// Último día en que entró algo (compra o plato cocinado).
  final DateTime? ultimaEntrada;

  /// Último día con cualquier movimiento.
  final DateTime? ultimoMovimiento;

  /// Lo apuntado supera lo que había: seguramente falta registrar alguna
  /// compra (y no se ha comprado nada desde entonces).
  final bool faltanCompras;
  final List<StockIssue> avisos;

  /// Lo que trae su presentación de referencia (la de la última compra) o,
  /// en un plato, lo último que se cocinó. Sirve para contar en paquetes.
  final double? referencia;
  final FoodPackage? presentacionReferencia;
  final bool esPlato;

  /// Lo que se suele comprar de una vez (o cocinar, en un plato).
  final double? habitual;
  final PurchaseRhythm? ritmo;

  /// Avisar con esto o menos (de los ajustes, en [unidad]).
  final double? minimo;

  /// Lo que ya entró y salió hoy (para que un recuento no lo cuente dos
  /// veces).
  final double netoHoy;

  /// Gramos de una unidad, si se conocen.
  final double? pesoUnidad;

  const StockEstimate({
    required this.alimentoId,
    required this.cantidad,
    required this.unidad,
    required this.seguido,
    this.oculto = false,
    required this.fiabilidad,
    this.ultimoRecuento,
    this.ultimaEntrada,
    this.ultimoMovimiento,
    this.faltanCompras = false,
    this.avisos = const [],
    this.referencia,
    this.presentacionReferencia,
    this.esPlato = false,
    this.habitual,
    this.ritmo,
    this.minimo,
    this.netoHoy = 0,
    this.pesoUnidad,
  });

  /// Por debajo de esto se da por acabado (los restos de un envase).
  double get _umbralAgotado {
    if (unidad == ContentUnit.ud) return 0.5;
    final ref = referencia;
    return ref == null ? 0.5 : math.max(0.5, ref * 0.02);
  }

  bool get agotado => cantidad < _umbralAgotado;

  /// Queda poco: el mínimo indicado o, sin él, menos de una cuarta parte de
  /// lo que se suele comprar.
  bool get quedaPoco {
    if (agotado) return false;
    final m = minimo;
    if (m != null) return cantidad <= m;
    final base = habitual ?? referencia;
    return base != null && cantidad < base * 0.25;
  }

  /// La cuenta dice que hay, pero por el ritmo de compra ya tocaría comprar y
  /// no se ha contado hace poco.
  bool get quizaPoco =>
      !agotado &&
      !quedaPoco &&
      (ritmo?.toca ?? false) &&
      fiabilidad != StockReliability.alta;

  /// Conviene comprarlo (o, al menos, mirar cuánto queda).
  bool get seAcaba => agotado || quedaPoco || quizaPoco;
}

/// Gramos (o ml) de una unidad: la porción «unidad» («ud», «pieza»), la que
/// se llama como el alimento («huevo» en «Huevos camperos») o la única que
/// tenga.
double? unitWeight(Food food, List<FoodPortion> porciones) {
  final validas = [
    for (final p in porciones)
      if (p.gramos > 0) p,
  ];
  if (validas.isEmpty) return null;
  for (final p in validas) {
    if (canonicalPortionName(p.nombre) == 'unidad') return p.gramos;
  }
  final palabras = food.nombre.trim().split(RegExp(r'\s+'));
  if (palabras.isNotEmpty && palabras.first.isNotEmpty) {
    final nombre = canonicalPortionName(palabras.first);
    for (final p in validas) {
      if (canonicalPortionName(p.nombre) == nombre) return p.gramos;
    }
  }
  return validas.length == 1 ? validas.first.gramos : null;
}

/// Pasa [cantidad] de [de] a [a]. g y ml se tratan igual (como en las
/// recetas); entre unidades y g/ml hace falta [pesoUnidad].
double? convertStock(
  double cantidad,
  ContentUnit de,
  ContentUnit a, {
  double? pesoUnidad,
}) {
  if (de == a) return cantidad;
  final deUd = de == ContentUnit.ud;
  final aUd = a == ContentUnit.ud;
  if (!deUd && !aUd) return cantidad;
  final pu = pesoUnidad;
  if (pu == null || pu <= 0) return null;
  return deUd ? cantidad * pu : cantidad / pu;
}

/// Cantidad que trae una compra, en su unidad, o null si no se sabe.
({double cantidad, ContentUnit unidad})? purchaseAmount(
  StockPurchase c,
  FoodPackage? p,
  FoodUnit base,
) {
  final peso = c.pesoG;
  if (peso != null && peso > 0) {
    return (cantidad: peso, unidad: ContentUnit.of(base));
  }
  final cont = p?.contenido;
  if (p == null || cont == null || cont <= 0) return null;
  return (cantidad: cont * c.unidades, unidad: p.unidadEfectiva(base));
}

/// Presentación con la que se cuenta en paquetes: la de la compra más
/// reciente con contenido o, sin compras, la primera activa con contenido.
FoodPackage? referencePackage(FoodStockData d) {
  final porId = {for (final p in d.presentaciones) p.id: p};
  final compras = [...d.compras]..sort(_compraReciente);
  for (final c in compras) {
    final p = porId[c.presentacionId];
    if (p != null && (p.contenido ?? 0) > 0) return p;
  }
  for (final p in d.presentaciones) {
    if (!p.archivado && (p.contenido ?? 0) > 0) return p;
  }
  return null;
}

int _compraReciente(StockPurchase a, StockPurchase b) {
  final f = b.fecha.compareTo(a.fecha);
  return f != 0 ? f : (b.id ?? 0).compareTo(a.id ?? 0);
}

int _movimientoOrden(InventoryMovement a, InventoryMovement b) {
  final f = a.fecha.compareTo(b.fecha);
  if (f != 0) return f;
  final ca = a.creado, cb = b.creado;
  if (ca != null && cb != null) {
    final c = ca.compareTo(cb);
    if (c != 0) return c;
  }
  return (a.id ?? 0).compareTo(b.id ?? 0);
}

int _dias(DateTime a, DateTime b) =>
    (dateOnly(a).difference(dateOnly(b)).inHours / 24).round();

/// Algo que entra o sale un día.
class _Evento {
  final DateTime dia;
  final double delta;
  final bool entrada;

  const _Evento(this.dia, this.delta, {this.entrada = false});
}

/// Estima lo que queda de un alimento:
///
/// **último recuento + compras desde entonces − lo gastado desde entonces**
///
/// El recuento (o el saldo de la consolidación) es el ancla: lo de días
/// anteriores ya no cuenta. Sin ancla se parte de 0 con todo lo que hay.
/// Se recorre día a día y nunca baja de 0: si lo gastado supera lo que había,
/// lo que faltaba se da por consumido de una compra que no se registró
/// ([StockEstimate.faltanCompras]).
///
/// [hoy] sirve para la fiabilidad y el ritmo de compra. Con [hasta] solo se
/// tiene en cuenta lo anterior a ese día (para consolidar).
StockEstimate estimateStock(
  FoodStockData d, {
  required DateTime hoy,
  DateTime? hasta,
}) {
  final food = d.alimento;
  final base = ContentUnit.of(food.unidad);
  final pu = unitWeight(food, d.porciones);
  final limite = hasta == null ? null : dateOnly(hasta);
  bool dentro(DateTime dia) => limite == null || dia.isBefore(limite);

  final ref = referencePackage(d);
  final unidad = ref != null && ref.enUnidades ? ContentUnit.ud : base;
  final avisos = <StockIssue>{};
  double? conv(double q, ContentUnit de) {
    final v = convertStock(q, de, unidad, pesoUnidad: pu);
    if (v == null) {
      avisos.add(const StockIssue(StockIssueKind.pesoUnidadDesconocido));
    }
    return v;
  }

  final porId = {for (final p in d.presentaciones) p.id: p};
  final eventos = <_Evento>[];
  // Compras: por día, para lo habitual y el ritmo.
  final compradoPorDia = <DateTime, double>{};
  for (final c in d.compras) {
    final dia = dateOnly(c.fecha);
    if (!dentro(dia)) continue;
    final p = porId[c.presentacionId];
    final q = purchaseAmount(c, p, food.unidad);
    if (q == null) {
      avisos.add(
        StockIssue(StockIssueKind.contenidoDesconocido, presentacion: p),
      );
      continue;
    }
    final v = conv(q.cantidad, q.unidad);
    if (v == null) continue;
    eventos.add(_Evento(dia, v, entrada: true));
    compradoPorDia[dia] = (compradoPorDia[dia] ?? 0) + v;
  }
  for (final i in d.comido) {
    final dia = dateOnly(i.fecha);
    if (!dentro(dia)) continue;
    final v = conv(i.cantidad, base);
    if (v != null) eventos.add(_Evento(dia, -v));
  }
  final movimientos = [
    for (final m in d.movimientos)
      if (dentro(dateOnly(m.fecha))) m,
  ]..sort(_movimientoOrden);
  double? ultimoCocinado;
  for (final m in movimientos) {
    if (m.tipo.esAbsoluto) continue;
    final v = conv(m.cantidad, m.unidad);
    if (v == null) continue;
    eventos.add(
      _Evento(
        dateOnly(m.fecha),
        v,
        entrada: m.tipo == InventoryMovementType.cocinado,
      ),
    );
    if (m.tipo == InventoryMovementType.cocinado && v > 0) ultimoCocinado = v;
  }

  // Ancla: el último recuento o saldo que se pueda convertir.
  DateTime? anclaDia;
  double ancla = 0;
  DateTime? ultimoRecuento;
  for (final m in movimientos.reversed) {
    if (!m.tipo.esAbsoluto) continue;
    if (m.tipo == InventoryMovementType.recuento) {
      ultimoRecuento ??= dateOnly(m.fecha);
    }
    if (anclaDia != null) continue;
    final v = convertStock(
      m.cantidad - m.previoDia,
      m.unidad,
      unidad,
      pesoUnidad: pu,
    );
    if (v == null) continue;
    anclaDia = dateOnly(m.fecha);
    ancla = v;
  }

  // Día a día desde el ancla, sin bajar de 0.
  final porDia = <DateTime, double>{};
  final hoyDia = dateOnly(hoy);
  var netoHoy = 0.0;
  DateTime? ultimaEntrada;
  DateTime? ultimoMovimiento = anclaDia;
  for (final e in eventos) {
    if (e.dia == hoyDia) netoHoy += e.delta;
    if (e.entrada && (ultimaEntrada == null || e.dia.isAfter(ultimaEntrada))) {
      ultimaEntrada = e.dia;
    }
    if (ultimoMovimiento == null || e.dia.isAfter(ultimoMovimiento)) {
      ultimoMovimiento = e.dia;
    }
    if (anclaDia != null && e.dia.isBefore(anclaDia)) continue;
    porDia[e.dia] = (porDia[e.dia] ?? 0) + e.delta;
  }
  final dias = porDia.keys.toList()..sort();
  var s = ancla;
  DateTime? deficit;
  for (final dia in dias) {
    s += porDia[dia]!;
    if (s < -1e-9) {
      deficit = dia;
      s = 0;
    }
  }
  if (s < 0) s = 0;
  final faltanCompras =
      deficit != null &&
      !eventos.any((e) => e.delta > 0 && e.dia.isAfter(deficit!));

  // Fiabilidad.
  final StockReliability fiabilidad;
  final dr = ultimoRecuento == null ? null : _dias(hoyDia, ultimoRecuento);
  final de = ultimaEntrada == null ? null : _dias(hoyDia, ultimaEntrada);
  if (dr != null && dr <= 7) {
    fiabilidad = StockReliability.alta;
  } else if ((dr != null && dr <= 30) || (de != null && de <= 7)) {
    fiabilidad = StockReliability.media;
  } else {
    fiabilidad = StockReliability.baja;
  }

  // Ritmo de compra y lo habitual.
  final diasCompra = compradoPorDia.keys.toList()..sort();
  PurchaseRhythm? ritmo;
  if (diasCompra.length >= 3) {
    final intervalo =
        _dias(diasCompra.last, diasCompra.first) / (diasCompra.length - 1);
    if (intervalo >= 1) {
      ritmo = PurchaseRhythm(
        compras: diasCompra.length,
        intervaloDias: intervalo,
        ultima: diasCompra.last,
        diasDesdeUltima: _dias(hoyDia, diasCompra.last),
      );
    }
  }
  final habitual = d.esPlato
      ? ultimoCocinado
      : (compradoPorDia.isEmpty
            ? null
            : compradoPorDia.values.reduce((a, b) => a + b) /
                  compradoPorDia.length);

  final referencia = d.esPlato
      ? ultimoCocinado
      : (ref == null
            ? null
            : convertStock(
                ref.contenido!,
                ref.unidadEfectiva(food.unidad),
                unidad,
                pesoUnidad: pu,
              ));

  final ajustes = d.ajustes;
  final minimo = ajustes?.minimo == null
      ? null
      : convertStock(
          ajustes!.minimo!,
          ajustes.unidadMinimo ?? unidad,
          unidad,
          pesoUnidad: pu,
        );

  final oculto = ajustes != null && !ajustes.seguir;
  final conDatos =
      d.compras.isNotEmpty ||
      d.movimientos.any(
        (m) => m.tipo.esAbsoluto || m.tipo == InventoryMovementType.cocinado,
      );

  return StockEstimate(
    alimentoId: d.alimentoId,
    cantidad: s,
    unidad: unidad,
    seguido: conDatos && !oculto,
    oculto: oculto,
    fiabilidad: fiabilidad,
    ultimoRecuento: ultimoRecuento,
    ultimaEntrada: ultimaEntrada,
    ultimoMovimiento: ultimoMovimiento,
    faltanCompras: faltanCompras,
    avisos: avisos.toList(),
    referencia: referencia,
    presentacionReferencia: d.esPlato ? null : ref,
    esPlato: d.esPlato,
    habitual: habitual,
    ritmo: ritmo,
    minimo: minimo,
    netoHoy: netoHoy,
    pesoUnidad: pu,
  );
}

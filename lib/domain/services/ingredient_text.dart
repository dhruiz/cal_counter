/// Texto de las líneas de ingredientes que se añaden desde el buscador:
/// "200 g de arroz redondo, lavado", "2 dientes de ajo (opcional)".
library;

import 'ingredient_matcher.dart';
import 'quantity_parser.dart';

/// Número para mostrar: sin decimales si es entero, si no hasta 2 con coma
/// ("1,5"). Puro: no depende de la configuración regional.
String formatQuantity(double v) {
  final r = (v * 100).roundToDouble() / 100;
  if (r == r.roundToDouble()) return r.toInt().toString();
  var s = r.toStringAsFixed(2);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s.replaceAll('.', ',');
}

/// Plural sencillo en español: "diente" → "dientes", "unidad" → "unidades",
/// "nuez" → "nueces". Las unidades métricas no cambian.
String pluralize(String palabra) {
  final w = palabra.trim();
  if (w.isEmpty || w == 'g' || w == 'ml') return w;
  final last = w[w.length - 1].toLowerCase();
  if (last == 's') return w;
  if (last == 'z') return '${w.substring(0, w.length - 1)}ces';
  if ('aeiouáéó'.contains(last)) return '${w}s';
  return '${w}es';
}

/// Nombre del alimento dentro de una frase: la primera letra en minúscula
/// salvo que parezca una sigla ("Arroz redondo" → "arroz redondo", "AOVE"
/// se queda igual).
String _enFrase(String nombre) {
  final n = nombre.trim();
  if (n.length < 2) return n.toLowerCase();
  final segunda = n[1];
  if (segunda.toUpperCase() == segunda && segunda.toLowerCase() != segunda) {
    return n;
  }
  return n[0].toLowerCase() + n.substring(1);
}

/// Cantidad con su unidad: "200 g", "1 diente", "2 dientes".
String quantityText(double cantidad, String unidad) {
  final u = unidad.trim();
  final n = formatQuantity(cantidad);
  if (u == 'g' || u == 'ml') return '$n $u';
  return '$n ${cantidad == 1 ? u : pluralize(u)}';
}

/// Línea de ingrediente a partir del alimento elegido.
String ingredientLine({
  required String nombreAlimento,
  double? cantidad,
  String? unidad,
  String? nota,
  bool opcional = false,
}) {
  final b = StringBuffer();
  final nombre = _enFrase(nombreAlimento);
  if (cantidad != null && cantidad > 0) {
    b.write('${quantityText(cantidad, unidad ?? 'g')} de $nombre');
  } else {
    b.write(nombreAlimento.trim());
  }
  final n = nota?.trim() ?? '';
  if (n.isNotEmpty) b.write(', $n');
  if (opcional) b.write(' (opcional)');
  return b.toString();
}

// ---------------------------------------------------------------------------
// Escalar las líneas
// ---------------------------------------------------------------------------

const Map<String, double> _fracciones = {
  '½': 0.5,
  '¼': 0.25,
  '¾': 0.75,
  '⅓': 1 / 3,
  '⅔': 2 / 3,
  '⅛': 0.125,
};

/// Un número: "2", "1,5", "½", "1½", "1/2".
const String _numeroRe = r'(?:\d+[½¼¾⅓⅔⅛]|\d+/\d+|\d+(?:[.,]\d+)?|[½¼¾⅓⅔⅛])';

/// Una cantidad: un número y, si acaso, una fracción ("1 1/2", "1 y ½").
const String _cantidadRe =
    '$_numeroRe(?:\\s+(?:y\\s+)?(?:\\d+/\\d+|[½¼¾⅓⅔⅛]))?';

/// Rango opcional detrás de una cantidad: "2-3", "2 a 3".
const String _rangoRe = '(?:\\s*(?:-|–|\\ba\\b)\\s*)';

const String _palabraRe = '[A-Za-zÁÉÍÓÚáéíóúÑñ]*';

/// Cantidad al principio de un texto: 1 = cantidad, 2 = separador del rango,
/// 3 = segunda cantidad, 4 = espacio, 5 = palabra siguiente (la unidad, si la
/// hay).
final RegExp _cantidadInicial = RegExp(
  '^($_cantidadRe)(?:($_rangoRe)($_cantidadRe))?(\\s*)($_palabraRe)',
);

/// Cantidad al principio de un paréntesis, sola o seguida de una coma:
/// "(120 gramos)", "(1 taza, para el guiso)".
final RegExp _cantidadEntreParentesis = RegExp(
  '\\(($_cantidadRe(?:$_rangoRe$_cantidadRe)?\\s*$_palabraRe\\.?)'
  '(?=\\s*[),;])',
);

final RegExp _partesCantidad = RegExp(r'\s+(?:y\s+)?');
final RegExp _numeroMixto = RegExp(r'^(\d+)([½¼¾⅓⅔⅛])$');
final RegExp _quebrado = RegExp(r'^(\d+)/(\d+)$');

/// Escala ya indicada al final de una línea sin cantidad: "Sal (×2)".
final RegExp _marcaEscala = RegExp(r'\s*\(×(\d+(?:,\d+)?)\)$');

/// Unidades métricas: palabra → (unidad base, multiplicador).
const Map<String, (String, double)> _metricas = {
  'g': ('g', 1),
  'gr': ('g', 1),
  'grs': ('g', 1),
  'gramo': ('g', 1),
  'gramos': ('g', 1),
  'kg': ('g', 1000),
  'kgs': ('g', 1000),
  'kilo': ('g', 1000),
  'kilos': ('g', 1000),
  'kilogramo': ('g', 1000),
  'kilogramos': ('g', 1000),
  'ml': ('ml', 1),
  'cc': ('ml', 1),
  'mililitro': ('ml', 1),
  'mililitros': ('ml', 1),
  'l': ('ml', 1000),
  'lt': ('ml', 1000),
  'lts': ('ml', 1000),
  'litro': ('ml', 1000),
  'litros': ('ml', 1000),
};

const Set<String> _metricasSingulares = {
  'gramo',
  'kilogramo',
  'kilo',
  'litro',
  'mililitro',
};

/// Valor de una cantidad escrita: "1½" → 1,5; "1 y 1/2" → 1,5.
double? _valorCantidad(String texto) {
  var total = 0.0;
  for (final parte in texto.trim().split(_partesCantidad)) {
    final v = _valorNumero(parte);
    if (v == null) return null;
    total += v;
  }
  return total;
}

double? _valorNumero(String p) {
  final fraccion = _fracciones[p];
  if (fraccion != null) return fraccion;
  final mixto = _numeroMixto.firstMatch(p);
  if (mixto != null) {
    return double.parse(mixto[1]!) + _fracciones[mixto[2]!]!;
  }
  final q = _quebrado.firstMatch(p);
  if (q != null) {
    final d = double.parse(q[2]!);
    return d == 0 ? null : double.parse(q[1]!) / d;
  }
  return double.tryParse(p.replaceAll(',', '.'));
}

/// Como [formatQuantity], pero sin dejar en "0" lo que es muy pequeño
/// (0,004 g de una receta reducida mucho).
String _numero(double v) {
  if (v > 0 && v < 0.005) {
    for (var d = 3; d <= 6; d++) {
      final s = v.toStringAsFixed(d);
      if (double.parse(s) > 0) {
        return s.replaceFirst(RegExp(r'0+$'), '').replaceAll('.', ',');
      }
    }
  }
  return formatQuantity(v);
}

/// "kilogramo" ↔ "kilogramos" según el número (solo unidades métricas
/// escritas con todas sus letras; "g" y "ml" no cambian).
String _concordar(String palabra, String numero) {
  final w = palabra.toLowerCase();
  final uno = numero == '1';
  if (!uno && _metricasSingulares.contains(w)) return '${palabra}s';
  if (uno &&
      w.endsWith('s') &&
      _metricasSingulares.contains(w.substring(0, w.length - 1))) {
    return palabra.substring(0, palabra.length - 1);
  }
  return palabra;
}

/// Reescribe la cantidad del principio de [s] multiplicada por [factor];
/// null si [s] no empieza por una cantidad. Con unidad métrica pasa a g/ml
/// por debajo de 1 kg/1 L y a kg/L desde 1000 g/ml ("1,8 kilogramos" ×0,01 →
/// "18 g"); si no cruza ese límite conserva la palabra escrita.
String? _escalarCantidadInicial(String s, double factor) {
  final m = _cantidadInicial.firstMatch(s);
  if (m == null) return null;
  final v1 = _valorCantidad(m[1]!);
  final v2 = m[3] == null ? null : _valorCantidad(m[3]!);
  if (v1 == null || (m[3] != null && v2 == null)) return null;
  final espacio = m[4]!;
  final palabra = m[5]!;
  var resto = s.substring(m.end);

  String numeros(double divisor) {
    final a = _numero(v1 * factor / divisor);
    return v2 == null ? a : '$a${m[2]}${_numero(v2 * factor / divisor)}';
  }

  final metrica = _metricas[palabra.toLowerCase()];
  if (metrica == null) return '${numeros(1)}$espacio$palabra$resto';

  final (base, mult) = metrica;
  final grande = mult > 1;
  final enGrande = v1 * factor * mult >= 1000;
  if (grande == enGrande) {
    // Misma magnitud: se conserva la palabra ("2 kilogramos", "250 gramos").
    final n = numeros(1);
    final ultimo = v2 == null ? n : _numero(v2 * factor);
    return '$n$espacio${_concordar(palabra, ultimo)}$resto';
  }
  final unidad = enGrande ? (base == 'g' ? 'kg' : 'L') : base;
  if (resto.startsWith('.')) resto = resto.substring(1); // "gr."
  return '${numeros(enGrande ? 1000 / mult : 1 / mult)} $unidad$resto';
}

/// Cantidad al final de la línea: "Harina 200 g", "Huevos: 4".
String? _escalarCantidadFinal(String texto, double factor) {
  final cantidad = parseIngredientLine(texto).cantidad;
  if (cantidad == null) return null;
  final t = texto.trimRight();
  if (!t.endsWith(cantidad)) return null;
  final nuevo = _escalarCantidadInicial(cantidad, factor);
  if (nuevo == null) return null;
  return t.substring(0, t.length - cantidad.length) + nuevo;
}

/// Multiplica los números de una línea escrita a mano: la cantidad del
/// principio y la de los paréntesis que empiezan por una ("(120 gramos)"),
/// o, si no hay ninguna, la del final. Null si no tiene números que cambiar.
String? _escalarNumeros(String texto, double factor) {
  var cambiado = false;
  var s = texto;
  final inicial = _escalarCantidadInicial(s, factor);
  if (inicial != null) {
    s = inicial;
    cambiado = true;
  }
  s = s.replaceAllMapped(_cantidadEntreParentesis, (m) {
    final nuevo = _escalarCantidadInicial(m[1]!, factor);
    if (nuevo == null) return m[0]!;
    cambiado = true;
    return '($nuevo';
  });
  if (cambiado) return s;
  return _escalarCantidadFinal(texto, factor);
}

/// "Sal" ×2 → "Sal (×2)"; si ya lo indicaba, se multiplica ("Sal (×2)" ×0,5
/// → "Sal").
String _conMarcaEscala(String texto, double factor) {
  var f = factor;
  var base = texto;
  final m = _marcaEscala.firstMatch(texto);
  final previo = m == null ? null : double.tryParse(m[1]!.replaceAll(',', '.'));
  if (previo != null) {
    f *= previo;
    base = texto.substring(0, m!.start);
  }
  if ((f - 1).abs() < 1e-9) return base;
  return '$base (×${_numero(f)})';
}

/// El texto dice la misma cantidad que la guardada (una línea importada y
/// vinculada después: "4 kilogramos de carne" con 4000 g).
bool _textoCoincide(String texto, double cantidad, String? unidad) {
  final q = parseQuantity(texto);
  if (q == null) return false;
  final cerca = (q.cantidad - cantidad).abs() <= 1e-6 * (cantidad.abs() + 1);
  final u = unidad ?? 'g';
  if (u == 'g' || u == 'ml') return (q.esMasa || q.esVolumen) && cerca;
  return cerca && canonicalPortionName(q.unidad) == canonicalPortionName(u);
}

/// Texto de una línea con las cantidades multiplicadas por [factor].
///
/// - Línea vinculada con cantidad: si su texto es el que genera la app, se
///   rehace con [nombreAlimento] (plurales correctos); si es un texto propio
///   (importado y vinculado después) que dice la misma cantidad, se cambian
///   sus números y se conserva lo demás ("(para el guiso)"); si no, se rehace.
/// - Línea de texto libre: se cambian sus números ("4 huevos" ×1,5 →
///   "6 huevos", "1½ kg" ×0,01 → "15 g") o, si no tiene, se indica la escala
///   ("Sal (×1,5)"). Con [marcarSinCantidad] a false (al guardar la receta
///   escalada) una línea sin cantidad ("Sal al gusto") se queda igual.
String scaledIngredientText({
  required String texto,
  required double factor,
  String? nombreAlimento,
  double? cantidad,
  String? unidad,
  String? nota,
  bool opcional = false,
  bool marcarSinCantidad = true,
}) {
  if (factor == 1) return texto;
  if (nombreAlimento != null && cantidad != null && cantidad > 0) {
    final opc = opcional || texto.toLowerCase().contains('(opcional)');
    String generada(double c) => ingredientLine(
      nombreAlimento: nombreAlimento,
      cantidad: c,
      unidad: unidad,
      nota: nota,
      opcional: opc,
    );
    if (texto != generada(cantidad) &&
        _textoCoincide(texto, cantidad, unidad)) {
      final propio = _escalarNumeros(texto, factor);
      if (propio != null) return propio;
    }
    return generada(cantidad * factor);
  }
  final escalado = _escalarNumeros(texto, factor);
  if (escalado != null) return escalado;
  if (!marcarSinCantidad && parseQuantity(texto) == null) return texto;
  return _conMarcaEscala(texto, factor);
}

/// Cantidad legible para listas: "750 g", "1,25 kg", "500 ml", "1,5 L".
String humanQuantity(double v, String unidad) {
  if (unidad == 'g' && v >= 1000) return '${formatQuantity(v / 1000)} kg';
  if (unidad == 'ml' && v >= 1000) return '${formatQuantity(v / 1000)} L';
  return quantityText(v, unidad);
}

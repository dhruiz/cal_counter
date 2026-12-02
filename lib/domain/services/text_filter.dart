import 'ingredient_matcher.dart';

/// Filtro de texto para listas que ya están en memoria (el historial de
/// precios): cada palabra de la consulta tiene que aparecer en el texto.
///
/// Compara igual que el buscador de alimentos (sin tildes ni mayúsculas,
/// «ß» = «ss», en singular y con los sinónimos regionales de
/// [searchVariants]), pero busca **dentro** de las palabras: «kohl» encuentra
/// «Weißkohl» y «molida» encuentra «Carne molida».
class TextFilter {
  /// Variantes de cada palabra de la consulta (papas → papas, papa, patata).
  final List<Set<String>> _palabras;

  TextFilter(String consulta)
    : _palabras = [
        for (final w in normalizeText(consulta).split(' '))
          if (w.isNotEmpty) searchVariants(w),
      ];

  /// Sin palabras: no filtra nada.
  bool get vacio => _palabras.isEmpty;

  /// ¿Aparece cada palabra de la consulta (o una de sus variantes) en [texto]?
  bool coincide(String texto) {
    if (_palabras.isEmpty) return true;
    final t = normalizeText(texto);
    return _palabras.every((variantes) => variantes.any(t.contains));
  }
}

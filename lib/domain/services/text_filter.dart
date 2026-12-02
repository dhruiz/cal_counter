import 'ingredient_matcher.dart';

/// Filtro de texto: cada palabra de la consulta tiene que aparecer en el
/// texto.
///
/// Compara igual que el buscador de alimentos (sin tildes ni mayúsculas,
/// «ß» = «ss», en singular y con los sinónimos regionales de
/// [searchVariants]), pero busca **dentro** de las palabras: «kohl» encuentra
/// «Weißkohl» y «molida» encuentra «Carne molida».
///
/// Con [dentroDesde] solo se busca dentro de las palabras con esa longitud o
/// más; las más cortas tienen que estar al principio de una palabra del texto
/// (así «sal» no encuentra «Physalis», pero «kohl» sí encuentra «Weißkohl»).
/// El historial de precios busca dentro con cualquier longitud y el buscador
/// de alimentos, desde [FoodSearchRules.letrasParaBuscarDentro].
class TextFilter {
  /// Variantes de cada palabra de la consulta (papas → papas, papa, patata).
  final List<Set<String>> _palabras;
  final int _dentroDesde;

  TextFilter(String consulta, {int dentroDesde = 1})
    : _dentroDesde = dentroDesde,
      _palabras = [
        for (final w in normalizeText(consulta).split(' '))
          if (w.isNotEmpty) searchVariants(w),
      ];

  /// Sin palabras: no filtra nada.
  bool get vacio => _palabras.isEmpty;

  /// ¿Alguna palabra es lo bastante larga para buscarla dentro de otras? Si
  /// no, solo encuentra principios de palabra, como el índice de búsqueda.
  bool get buscaDentro => _palabras.any((variantes) => variantes.any(_dentro));

  bool _dentro(String variante) => variante.length >= _dentroDesde;

  /// ¿Aparece cada palabra de la consulta (o una de sus variantes) en [texto]?
  bool coincide(String texto) {
    if (_palabras.isEmpty) return true;
    final t = normalizeText(texto);
    return _palabras.every(
      (variantes) => variantes.any(
        (v) =>
            _dentro(v) ? t.contains(v) : t.startsWith(v) || t.contains(' $v'),
      ),
    );
  }
}

/// Reglas del buscador de alimentos.
abstract final class FoodSearchRules {
  /// Una palabra de la consulta con estas letras o más también se busca
  /// dentro de otras palabras («hack» → «Rinderhackfleisch»). Las más cortas
  /// solo al principio, para no llenar la lista de coincidencias casuales
  /// («col» → «Brokkoli», «sal» → «Physalis»).
  static const int letrasParaBuscarDentro = 4;
}

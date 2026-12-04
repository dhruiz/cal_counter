import '../entities/category.dart';
import '../entities/food.dart';
import 'stock_estimate.dart';
import 'text_filter.dart';

/// Un alimento de «En casa» con lo que se estima que queda.
class HomeStockItem {
  final Food alimento;
  final StockEstimate estimacion;

  const HomeStockItem(this.alimento, this.estimacion);
}

/// Alimentos de una sección del súper.
class HomeStockGroup {
  /// Null = sin categoría ("Otros"), siempre al final.
  final Category? categoria;
  final List<HomeStockItem> items;

  const HomeStockGroup(this.categoria, this.items);

  String get titulo => categoria?.nombre ?? 'Otros';
}

/// «En casa» por secciones.
class HomeStock {
  /// Lo que se acabó hace poco, queda poco o quizá quede poco: lo primero
  /// que conviene mirar antes de ir a comprar.
  final List<HomeStockItem> seAcaba;

  /// Lo demás que hay, por pasillos.
  final List<HomeStockGroup> hay;

  /// Se acabó hace más de [HomeStock.diasAgotadoReciente] días.
  final List<HomeStockItem> agotadoHaceTiempo;

  const HomeStock({
    this.seAcaba = const [],
    this.hay = const [],
    this.agotadoHaceTiempo = const [],
  });

  /// Lo acabado hace más días que esto ya no se propone comprar.
  static const int diasAgotadoReciente = 30;

  bool get vacio => seAcaba.isEmpty && hay.isEmpty && agotadoHaceTiempo.isEmpty;

  int get total =>
      seAcaba.length +
      agotadoHaceTiempo.length +
      hay.fold(0, (n, g) => n + g.items.length);
}

/// Ordena lo que hay en casa: primero lo que se acaba (lo agotado delante),
/// luego lo demás por pasillos ([categorias] en su orden) y al final lo que
/// se acabó hace tiempo. Solo entra lo que se sigue y no está archivado;
/// [filtro] busca en el nombre y la marca (sin tildes, con sinónimos).
HomeStock buildHomeStock(
  Iterable<HomeStockItem> items,
  List<Category> categorias, {
  required DateTime hoy,
  String filtro = '',
}) {
  final f = TextFilter(filtro);
  final seAcaba = <HomeStockItem>[];
  final antiguo = <HomeStockItem>[];
  final porCategoria = <int?, List<HomeStockItem>>{};
  final ids = {for (final c in categorias) c.id};
  for (final i in items) {
    final e = i.estimacion;
    if (!e.seguido || i.alimento.archivado) continue;
    if (!f.coincide(i.alimento.nombreCompleto)) continue;
    if (e.agotado) {
      final ultimo = e.ultimoMovimiento;
      final reciente =
          ultimo != null &&
          hoy.difference(ultimo).inDays <= HomeStock.diasAgotadoReciente;
      (reciente ? seAcaba : antiguo).add(i);
    } else if (e.seAcaba) {
      seAcaba.add(i);
    } else {
      final c = i.alimento.categoriaId;
      porCategoria.putIfAbsent(ids.contains(c) ? c : null, () => []).add(i);
    }
  }
  int porNombre(HomeStockItem a, HomeStockItem b) => a.alimento.nombre
      .toLowerCase()
      .compareTo(b.alimento.nombre.toLowerCase());
  int prioridad(HomeStockItem i) =>
      i.estimacion.agotado ? 0 : (i.estimacion.quedaPoco ? 1 : 2);
  seAcaba.sort((a, b) {
    final p = prioridad(a).compareTo(prioridad(b));
    return p != 0 ? p : porNombre(a, b);
  });
  antiguo.sort(porNombre);
  for (final l in porCategoria.values) {
    l.sort(porNombre);
  }
  return HomeStock(
    seAcaba: seAcaba,
    hay: [
      for (final c in categorias)
        if (porCategoria.containsKey(c.id))
          HomeStockGroup(c, porCategoria[c.id]!),
      if (porCategoria.containsKey(null))
        HomeStockGroup(null, porCategoria[null]!),
    ],
    agotadoHaceTiempo: antiguo,
  );
}

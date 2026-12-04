import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/styles.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/home_stock.dart';
import '../../domain/services/stock_text.dart';
import '../providers/foods_provider.dart';
import '../providers/inventory_provider.dart';
import '../widgets/add_to_shopping_list_dialog.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/empty_state.dart';
import '../widgets/stock_widgets.dart';
import 'barcode_scanner_view.dart';
import 'food_detail_view.dart';
import 'food_flows.dart';
import 'food_picker_view.dart';

/// «En casa»: lo que se estima que queda de cada alimento. Arriba lo que se
/// acaba (para la lista de la compra), luego lo demás por pasillos y al final
/// lo que se acabó hace tiempo. Tocar un alimento lo cuenta (un toque más).
class HomeStockView extends ConsumerStatefulWidget {
  const HomeStockView({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const HomeStockView()),
  );

  @override
  ConsumerState<HomeStockView> createState() => _HomeStockViewState();
}

class _HomeStockViewState extends ConsumerState<HomeStockView> {
  final _ctrl = TextEditingController();
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _query = v);
    });
  }

  Future<void> _contarOtro() async {
    final food = await FoodPickerView.pick(
      context,
      title: 'Contar un alimento',
    );
    if (food == null || !mounted) return;
    await StockCountSheet.show(context, ref, food.id!);
  }

  Future<void> _escanear() async {
    final code = await BarcodeScannerView.scan(
      context,
      title: 'Escanear para contar',
    );
    if (code == null || !mounted) return;
    final food = await FoodFlows.foodForBarcode(context, ref, code);
    if (food == null || !mounted) return;
    await StockCountSheet.show(context, ref, food.id!);
  }

  Future<void> _aLaLista(List<HomeStockItem> seAcaba) =>
      AddToShoppingListDialog.show(
        context,
        ingredientes: [
          for (final i in seAcaba)
            RecipeIngredient(
              texto: i.alimento.nombre,
              alimentoId: i.alimento.id,
            ),
        ],
        // Lo que seguro hace falta va marcado; lo dudoso (por el ritmo de
        // compra), no.
        preseleccionados: {
          for (final i in seAcaba)
            if (!i.estimacion.quizaPoco) i.alimento.nombre,
        },
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(stockDataProvider);
    final datos = async.valueOrNull ?? const [];
    final estimaciones = ref.watch(stockEstimatesProvider);
    final categorias =
        ref.watch(categoriesProvider(null)).valueOrNull ?? const [];
    final hoy = ref.watch(stockClockProvider)();
    final casa = buildHomeStock(
      [
        for (final d in datos)
          if (estimaciones[d.alimentoId] != null)
            HomeStockItem(d.alimento, estimaciones[d.alimentoId]!),
      ],
      categorias,
      hoy: hoy,
      filtro: _query,
    );

    final Widget cuerpo;
    if (async.isLoading && datos.isEmpty) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (casa.vacio && _query.trim().isEmpty) {
      cuerpo = EmptyState(
        icon: kIconoEnCasa,
        title: 'Aún no hay nada en casa',
        message:
            'Lo que compres con la app aparece aquí solo, igual que los '
            'platos que cocines. También puedes contar lo que ya tienes.',
        actions: [
          FilledButton.icon(
            onPressed: _contarOtro,
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('Contar un alimento'),
          ),
        ],
      );
    } else if (casa.vacio) {
      cuerpo = EmptyState(
        icon: Icons.search_off,
        title: 'Sin resultados',
        message: 'Nada de lo que hay en casa coincide con «$_query».',
      );
    } else {
      cuerpo = ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              'Es una estimación: lo comprado y cocinado menos lo apuntado. '
              'Toca un alimento para contar lo que queda.',
              style: AppStyles.etiqueta(context),
            ),
          ),
          if (casa.seAcaba.isNotEmpty) ...[
            _Encabezado('Se acaba (${casa.seAcaba.length})'),
            for (final i in casa.seAcaba) _StockTile(item: i, conLista: true),
          ],
          for (final g in casa.hay) ...[
            _Encabezado(g.titulo),
            for (final i in g.items) _StockTile(item: i),
          ],
          if (casa.agotadoHaceTiempo.isNotEmpty)
            ExpansionTile(
              leading: const Icon(Icons.history),
              title: Text(
                'Se acabó hace tiempo (${casa.agotadoHaceTiempo.length})',
              ),
              children: [
                for (final i in casa.agotadoHaceTiempo)
                  _StockTile(item: i, conLista: true),
              ],
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('En casa'),
        flexibleSpace: const AppBarGradient(),
        actions: [
          IconButton(
            tooltip: 'Contar escaneando',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: _escanear,
          ),
          IconButton(
            tooltip: 'Lo que se acaba, a la lista',
            icon: const Icon(Icons.add_shopping_cart),
            onPressed: casa.seAcaba.isEmpty
                ? null
                : () => _aLaLista(casa.seAcaba),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'en_casa_fab',
        onPressed: _contarOtro,
        icon: const Icon(Icons.fact_check_outlined),
        label: const Text('Contar'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _ctrl,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Buscar en casa',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _ctrl.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _ctrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: cuerpo),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  final String texto;

  const _Encabezado(this.texto);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Text(
        texto,
        style: TextStyle(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _StockTile extends ConsumerWidget {
  final HomeStockItem item;
  final bool conLista;

  const _StockTile({required this.item, this.conLista = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = item.estimacion;
    final f = item.alimento;
    final hoy = ref.watch(stockClockProvider)();
    final motivo = e.agotado ? null : lowStockReason(e);
    return ListTile(
      leading: Icon(kIconoEnCasa, color: stockColor(context, e)),
      title: Text(f.nombreCompleto),
      subtitle: Text(
        [stockQuantityText(e), ?motivo, reliabilityText(e, hoy)].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (conLista)
            IconButton(
              tooltip: 'A la lista',
              icon: const Icon(Icons.add_shopping_cart),
              onPressed: () => AddFoodToShoppingListDialog.show(context, f),
            ),
          IconButton(
            tooltip: 'Ver alimento',
            icon: const Icon(Icons.kitchen_outlined),
            onPressed: () => FoodDetailView.open(context, f.id!),
          ),
        ],
      ),
      onTap: () => StockCountSheet.show(context, ref, f.id!),
    );
  }
}

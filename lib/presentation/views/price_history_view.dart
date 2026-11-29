import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/purchase.dart';
import '../../domain/services/dates.dart';
import '../providers/purchases_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/food_widgets.dart';
import 'food_detail_view.dart';

/// Historial de precios: último precio de cada alimento comprado (3 meses +
/// la última compra de cada presentación), exportable a CSV (TAB). El gasto
/// por categoría queda fijo arriba y solo se desplaza la lista, cuyas compras
/// se pueden borrar (deslizando o con pulsación larga) sin tocar el alimento.
class PriceHistoryView extends ConsumerStatefulWidget {
  const PriceHistoryView({super.key});

  @override
  ConsumerState<PriceHistoryView> createState() => _PriceHistoryViewState();
}

class _PriceHistoryViewState extends ConsumerState<PriceHistoryView> {
  /// Compras recién borradas: salen de la lista al momento (el Dismissible
  /// no puede seguir en el árbol hasta que llegue la consulta nueva).
  final Set<int> _borradas = {};

  Future<bool> _confirmar(PurchaseRecord r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar del historial'),
        content: Text(
          '«${r.alimento.nombreCompleto}» · ${r.compra.establecimiento} · '
          '${AppUtils.formatFecha(r.compra.fecha)} · '
          '${AppUtils.formatPrecioCent(r.compra.precioCent)}\n\n'
          'Se borra solo esta compra del historial; el producto sigue en tus '
          'alimentos. Si tenía compras anteriores, se mostrará la anterior.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _borrar(PurchaseRecord r) async {
    final id = r.compra.id!;
    setState(() => _borradas.add(id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(purchaseRepositoryProvider).deletePurchase(id);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Compra de ${r.alimento.nombre} borrada del historial'),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _borradas.remove(id));
      messenger.showSnackBar(SnackBar(content: Text('No se pudo borrar: $e')));
    }
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(purgeOldPurchasesProvider)();
      final tsv = await ref.read(exportPriceHistoryCsvProvider)();
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Exportar historial de precios',
        fileName: 'historial_precios_${dateKey(DateTime.now())}.csv',
        bytes: Uint8List.fromList(utf8.encode(tsv)),
      );
      if (saved == null) return; // Cancelado
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Historial exportado a: ${AppUtils.formatRutaGuardada(saved)}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error al exportar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(lastPurchasePerFoodProvider);
    final records = (async.valueOrNull ?? const <PurchaseRecord>[])
        .where((r) => !_borradas.contains(r.compra.id))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de precios'),
        backgroundColor: AppStyles.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Exportar (CSV)',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: records.isEmpty ? null : _export,
          ),
        ],
      ),
      body: async.isLoading && records.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : records.isEmpty
          ? const EmptyState(
              icon: Icons.query_stats,
              title: 'Sin compras registradas',
              message:
                  'Los precios se guardan al usar el modo carrito, al poner '
                  'precio a un artículo de la lista o desde la ficha de un '
                  'alimento. Se conservan 3 meses y siempre el último de '
                  'cada presentación.',
            )
          : Column(
              children: [
                // Fijo: solo se desplaza la lista de abajo.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                  ),
                  child: const SingleChildScrollView(child: _SpendingCard()),
                ),
                const Divider(height: 0),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: records.length + 1,
                    separatorBuilder: (_, _) => const Divider(height: 0),
                    itemBuilder: (ctx, index) {
                      if (index == records.length) {
                        return const Padding(
                          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: Text(
                            'Desliza a la izquierda o mantén pulsado para '
                            'borrar una compra del historial.',
                            style: AppStyles.labelText,
                          ),
                        );
                      }
                      return _tile(records[index]);
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _tile(PurchaseRecord r) {
    final pref = r.precioReferencia;
    return Dismissible(
      key: ValueKey('compra_${r.compra.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppStyles.semaphRed,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmar(r),
      onDismissed: (_) => _borrar(r),
      child: ListTile(
        title: Row(
          children: [
            Flexible(
              child: Text(
                r.alimento.nombreCompleto,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (r.alimento.pendiente) ...[
              const SizedBox(width: 6),
              const PendingChip(),
            ],
          ],
        ),
        subtitle: Text(
          [
            if (r.presentacion.descripcion.isNotEmpty)
              r.presentacion.descripcion,
            '${r.compra.establecimiento} · '
                '${AppUtils.formatFecha(r.compra.fecha)}',
          ].join('\n'),
        ),
        isThreeLine: r.presentacion.descripcion.isNotEmpty,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              AppUtils.formatPrecioCent(r.compra.precioCent),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (pref != null)
              Text(
                '${AppUtils.formatPrecioCent(pref.cent)}/${pref.unidad}',
                style: AppStyles.labelText,
              ),
          ],
        ),
        onTap: () => FoodDetailView.open(context, r.alimento.id!),
        onLongPress: () async {
          if (await _confirmar(r)) await _borrar(r);
        },
      ),
    );
  }
}

/// Gasto por categoría en los últimos 30 días o 3 meses.
class _SpendingCard extends ConsumerStatefulWidget {
  const _SpendingCard();

  @override
  ConsumerState<_SpendingCard> createState() => _SpendingCardState();
}

class _SpendingCardState extends ConsumerState<_SpendingCard> {
  int _dias = 30;

  @override
  Widget build(BuildContext context) {
    final gasto =
        ref.watch(spendingByCategoryProvider(_dias)).valueOrNull ?? const [];
    final total = gasto.fold<int>(0, (s, g) => s + g.totalCent);
    final maximo = gasto.isEmpty ? 1 : gasto.first.totalCent;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(AppStyles.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Gasto por categoría',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 30, label: Text('30 días')),
                    ButtonSegment(value: 90, label: Text('3 meses')),
                  ],
                  selected: {_dias},
                  onSelectionChanged: (s) => setState(() => _dias = s.first),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (gasto.isEmpty)
              const Text(
                'Sin compras en este periodo.',
                style: AppStyles.labelText,
              )
            else ...[
              Text(
                'Total: ${AppUtils.formatPrecioCent(total)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              for (final g in gasto)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(g.categoria?.nombre ?? 'Sin categoría'),
                          ),
                          Text(
                            '${AppUtils.formatPrecioCent(g.totalCent)} · '
                            '${(g.totalCent * 100 / (total == 0 ? 1 : total)).round()} %',
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: g.totalCent / maximo,
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

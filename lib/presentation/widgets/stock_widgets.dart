import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/food.dart';
import '../../domain/errors/domain_errors.dart';
import '../../domain/services/stock_estimate.dart';
import '../../domain/services/stock_text.dart';
import '../providers/inventory_provider.dart';

/// Icono de «En casa» (inventario).
const IconData kIconoEnCasa = Icons.house_outlined;

/// Color de una estimación: se acabó (peligro), queda poco (aviso), contado
/// hace poco (éxito) o estimado (neutro).
Color stockColor(BuildContext context, StockEstimate e) {
  final c = context.colores;
  if (e.agotado) return c.peligro;
  if (e.quedaPoco || e.quizaPoco) return c.aviso;
  if (e.fiabilidad == StockReliability.alta) return c.exito;
  return c.neutro;
}

/// "En casa: ≈ 600 g (1½ paquetes) · queda poco". Solo si el alimento se
/// sigue. Al tocarla se cuenta lo que queda ([StockCountSheet]).
class StockLine extends ConsumerWidget {
  final int alimentoId;

  const StockLine({super.key, required this.alimentoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(stockEstimateProvider(alimentoId));
    if (e == null) return const SizedBox.shrink();
    final color = stockColor(context, e);
    final aviso = e.agotado
        ? null
        : (e.quedaPoco
              ? 'queda poco'
              : (e.quizaPoco ? 'quizá queda poco' : null));
    final destacado = e.seAcaba;
    final estilo = AppStyles.etiqueta(context);
    return InkWell(
      onTap: () => StockCountSheet.show(context, ref, alimentoId),
      borderRadius: BorderRadius.circular(AppStyles.borderRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(kIconoEnCasa, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                ['En casa: ${stockQuantityText(e)}', ?aviso].join(' · '),
                style: destacado
                    ? estilo.copyWith(color: color, fontWeight: FontWeight.w600)
                    : estilo,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recuento rápido: abrir y un toque. Botones en paquetes de su presentación
/// (¼, ½, ¾, 1...), en partes de lo cocinado o en unidades, «Se acabó» y
/// otra cantidad escrita. Tras guardar, un aviso con «Deshacer».
class StockCountSheet extends ConsumerStatefulWidget {
  final int alimentoId;

  const StockCountSheet({super.key, required this.alimentoId});

  /// Muestra la hoja. Devuelve true si se guardó un recuento.
  static Future<bool> show(
    BuildContext context,
    WidgetRef ref,
    int alimentoId,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final res = await showModalBottomSheet<({int id, String texto})>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => StockCountSheet(alimentoId: alimentoId),
    );
    if (res == null) return false;
    final actions = ref.read(inventoryActionsProvider);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(res.texto),
          persist: false,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => actions.deleteMovement(res.id),
          ),
        ),
      );
    return true;
  }

  @override
  ConsumerState<StockCountSheet> createState() => _StockCountSheetState();
}

class _StockCountSheetState extends ConsumerState<StockCountSheet> {
  final _ctrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _guardar(StockEstimate e, double cantidad) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final id = await ref
          .read(inventoryActionsProvider)
          .recount(widget.alimentoId, cantidad);
      if (!mounted) return;
      final texto = cantidad <= 0
          ? 'Anotado: se acabó'
          : 'Anotado: quedan ${stockAmountText(cantidad, e.unidad)}';
      Navigator.pop(context, (id: id, texto: texto));
    } on ValidationException catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(err.mensaje)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(foodStockProvider(widget.alimentoId));
    final s = async.valueOrNull;
    final theme = Theme.of(context);
    final inset = MediaQuery.of(context).viewInsets.bottom;
    if (s == null) {
      return SizedBox(
        height: 160,
        child: Center(
          child: async.isLoading
              ? const CircularProgressIndicator()
              : const Text('El alimento ya no existe.'),
        ),
      );
    }
    final e = s.estimacion;
    final unidad = e.unidad == ContentUnit.ud ? 'uds.' : e.unidad.clave;
    final hoy = ref.read(stockClockProvider)();
    final conDatos = e.seguido || e.ultimoRecuento != null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + inset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.alimento.nombreCompleto, style: theme.textTheme.titleLarge),
            if (conDatos)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Ahora: ${stockQuantityText(e)} · '
                  '${reliabilityText(e, hoy).toLowerCase()}',
                  style: AppStyles.etiqueta(context),
                ),
              ),
            const SizedBox(height: 16),
            Text(stockCountQuestion(e), style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in stockCountOptions(e))
                  _OptionButton(
                    option: o,
                    peligro: o.cantidad == 0,
                    onPressed: _saving ? null : () => _guardar(e, o.cantidad),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('stock_otra_cantidad'),
                    controller: _ctrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [AppUtils.decimalInputFormatter],
                    decoration: InputDecoration(
                      labelText: 'Otra cantidad',
                      suffixText: unidad,
                    ),
                    onSubmitted: (_) => _otra(e),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FilledButton(
                    onPressed: _saving ? null : () => _otra(e),
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _otra(StockEstimate e) {
    final v = AppUtils.parseDecimal(_ctrl.text);
    if (v == null || v < 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Escribe cuánto queda.')));
      return;
    }
    _guardar(e, v);
  }
}

class _OptionButton extends StatelessWidget {
  final StockCountOption option;
  final bool peligro;
  final VoidCallback? onPressed;

  const _OptionButton({
    required this.option,
    required this.onPressed,
    this.peligro = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = peligro ? context.colores.peligro : null;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        foregroundColor: color,
        side: color == null ? null : BorderSide(color: color),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            option.etiqueta,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (option.detalle != null)
            Text(option.detalle!, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}

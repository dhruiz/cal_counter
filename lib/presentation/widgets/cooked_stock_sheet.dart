import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/food.dart';
import '../../domain/services/cooking_stock.dart';
import '../../domain/services/ingredient_text.dart';
import '../../domain/usecases/inventory.dart';
import '../providers/inventory_provider.dart';
import '../providers/recipes_provider.dart';
import 'dialog_controllers.dart';

/// Al cocinar una receta: descuenta de «En casa» lo gastado de cada
/// ingrediente y guarda el plato (lo que pesó, o la suma de los ingredientes).
/// Todo va marcado salvo los opcionales y se puede cambiar cada cantidad.
class CookedStockSheet extends ConsumerStatefulWidget {
  final RecipeAnalysis analisis;
  final double factor;

  const CookedStockSheet({super.key, required this.analisis, this.factor = 1});

  /// Muestra la hoja (si hay algo que anotar) y, si se anota, un aviso con
  /// «Deshacer». Devuelve true si se anotó.
  static Future<bool> show(
    BuildContext context,
    WidgetRef ref,
    RecipeAnalysis analisis, {
    double factor = 1,
  }) async {
    final hay =
        analisis.alimentoReceta != null ||
        analisis.receta.ingredientes.any(
          (i) =>
              i.alimentoId != null &&
              i.alimentoId != analisis.receta.alimentoId,
        );
    if (!hay) return false;
    final messenger = ScaffoldMessenger.of(context);
    final grupo = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => CookedStockSheet(analisis: analisis, factor: factor),
    );
    if (grupo == null) return false;
    final actions = ref.read(inventoryActionsProvider);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Preparada hoy y anotada en «En casa»'),
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => actions.undoCooking(grupo),
          ),
        ),
      );
    return true;
  }

  @override
  ConsumerState<CookedStockSheet> createState() => _CookedStockSheetState();
}

class _CookedStockSheetState extends ConsumerState<CookedStockSheet> {
  late final List<CookingLine> _lineas = cookingLines(
    widget.analisis.receta,
    alimentos: widget.analisis.alimentos,
    porciones: widget.analisis.porciones,
    factor: widget.factor,
    excluidos: {?widget.analisis.receta.alimentoId},
  );
  late final List<double?> _cantidades = [for (final l in _lineas) l.cantidad];
  late final List<bool> _marcados = [
    for (final l in _lineas) l.marcadoPorDefecto,
  ];
  late double? _plato = cookedDishAmount(
    widget.analisis.receta,
    widget.analisis.nutricion,
    factor: widget.factor,
  );
  late bool _platoMarcado = (_plato ?? 0) > 0;
  bool _saving = false;

  Future<double?> _pedirCantidad(
    String titulo,
    double? actual,
    String u,
  ) => showDialog<double>(
    context: context,
    builder: (ctx) => DialogControllers(
      iniciales: [actual == null ? '' : AppUtils.formatDecimalEditable(actual)],
      builder: (ctx, c) => AlertDialog(
        title: Text(titulo),
        content: TextField(
          controller: c[0],
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [AppUtils.decimalInputFormatter],
          decoration: InputDecoration(labelText: 'Cantidad', suffixText: u),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = AppUtils.parseDecimal(c[0].text);
              if (v == null || v <= 0) return;
              Navigator.pop(ctx, v);
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    ),
  );

  Future<void> _anotar() async {
    setState(() => _saving = true);
    final plato = widget.analisis.alimentoReceta;
    final grupo = await ref.read(registerCookingProvider)(
      recetaId: widget.analisis.receta.id,
      ingredientes: [
        for (var i = 0; i < _lineas.length; i++)
          if (_marcados[i] && (_cantidades[i] ?? 0) > 0)
            CookedAmount(
              alimentoId: _lineas[i].alimento.id!,
              cantidad: _cantidades[i]!,
              unidad: ContentUnit.of(_lineas[i].alimento.unidad),
            ),
      ],
      plato: plato == null || !_platoMarcado || (_plato ?? 0) <= 0
          ? null
          : CookedAmount(
              alimentoId: plato.id!,
              cantidad: _plato!,
              unidad: ContentUnit.of(plato.unidad),
            ),
      ahora: ref.read(stockClockProvider)(),
    );
    if (mounted) Navigator.pop(context, grupo);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final receta = widget.analisis.receta;
    final plato = widget.analisis.alimentoReceta;
    final algo =
        [
          for (var i = 0; i < _lineas.length; i++)
            _marcados[i] && (_cantidades[i] ?? 0) > 0,
        ].any((m) => m) ||
        (plato != null && _platoMarcado && (_plato ?? 0) > 0);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Text(
                'Anotar en «En casa»',
                style: theme.textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'Lo que se gastó al cocinar «${receta.nombre}»'
                '${widget.factor == 1 ? '' : ' (×${AppUtils.formatNumero(widget.factor)})'}'
                ' y el plato que queda. Toca una cantidad para cambiarla.',
                style: AppStyles.etiqueta(context),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var i = 0; i < _lineas.length; i++) _linea(i),
                  if (plato != null) ...[
                    const Divider(),
                    CheckboxListTile(
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _platoMarcado && (_plato ?? 0) > 0,
                      onChanged: (_plato ?? 0) <= 0
                          ? null
                          : (v) => setState(() => _platoMarcado = v ?? false),
                      title: Text('Guardar en casa: ${plato.nombre}'),
                      subtitle: (_plato ?? 0) > 0
                          ? null
                          : const Text('Indica cuánto salió para guardarlo'),
                      secondary: TextButton(
                        onPressed: () async {
                          final v = await _pedirCantidad(
                            plato.nombre,
                            _plato,
                            plato.u,
                          );
                          if (v != null && mounted) {
                            setState(() {
                              _plato = v;
                              _platoMarcado = true;
                            });
                          }
                        },
                        child: Text(
                          _plato == null
                              ? 'Indicar'
                              : humanQuantity(_plato!.roundToDouble(), plato.u),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Ahora no'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving || !algo ? null : _anotar,
                    child: const Text('Anotar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linea(int i) {
    final l = _lineas[i];
    final q = _cantidades[i];
    final u = l.alimento.u;
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: _marcados[i] && (q ?? 0) > 0,
      onChanged: (q ?? 0) <= 0
          ? null
          : (v) => setState(() => _marcados[i] = v ?? false),
      title: Text(l.alimento.nombre),
      subtitle: (q ?? 0) <= 0
          ? const Text('Sin cantidad: indícala para descontarla')
          : (l.ingrediente.opcional ? const Text('Opcional') : null),
      secondary: TextButton(
        onPressed: () async {
          final v = await _pedirCantidad(l.alimento.nombre, q, u);
          if (v != null && mounted) {
            setState(() {
              _cantidades[i] = v;
              _marcados[i] = true;
            });
          }
        },
        child: Text(q == null ? 'Indicar' : humanQuantity(_redondear(q), u)),
      ),
    );
  }

  static double _redondear(double v) =>
      v < 10 ? (v * 10).round() / 10 : v.roundToDouble();
}

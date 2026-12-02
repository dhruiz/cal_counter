import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/ingredient_text.dart';
import '../../domain/services/money.dart';
import 'dialog_controllers.dart';

/// Raciones de la receta original (null si no las indica). Con ellas la
/// escala se elige en raciones; sin ellas, como factor (×½, ×1, ×1½...).
int? racionesOriginales(Recipe r) {
  final p = r.porciones;
  return p != null && p > 0 ? p : null;
}

/// «1 ración», «4 raciones».
String racionesTexto(int n) => '$n ${n == 1 ? 'ración' : 'raciones'}';

/// Escala de una receta (×2 = el doble de todo) vista en raciones, si la
/// receta original las indica, o como factor.
class RecipeScale {
  /// Raciones de la receta original (null = no las indica).
  final int? porciones;
  final double factor;

  const RecipeScale({required this.porciones, required this.factor});

  RecipeScale.of(Recipe receta, this.factor)
    : porciones = racionesOriginales(receta);

  /// Raciones con la escala actual (null si la receta no las indica).
  int? get raciones {
    final p = porciones;
    return p == null ? null : (factor * p).round();
  }

  /// «4 raciones» o «×1,5».
  String get etiqueta => porciones == null
      ? '×${formatQuantity(factor)}'
      : racionesTexto(raciones!);

  /// Escala con una ración menos (o ½ menos sin raciones); null si ya es la
  /// mínima.
  double? get menos {
    final p = porciones;
    if (p == null) return factor > 0.5 ? factor - 0.5 : null;
    final n = raciones!;
    return n > 1 ? (n - 1) / p : null;
  }

  /// Escala con una ración más (o ½ más sin raciones).
  double get mas {
    final p = porciones;
    return p == null ? factor + 0.5 : (raciones! + 1) / p;
  }

  /// «Cantidades para 4 raciones (la receta original es para 2).»
  String get descripcion {
    final p = porciones;
    if (p == null) {
      return factor == 1
          ? 'Cantidades de la receta.'
          : 'Cantidades a ×${formatQuantity(factor)} de la receta.';
    }
    final n = racionesTexto(raciones!);
    return factor == 1
        ? 'Cantidades para $n, como la receta.'
        : 'Cantidades para $n (la receta original es para $p).';
  }
}

/// Pide las raciones (o el factor, si la receta no las indica) escribiendo
/// el número. Devuelve la escala nueva o null si se cancela.
Future<double?> escribirEscala(BuildContext context, RecipeScale escala) async {
  final porciones = escala.porciones;
  final actual = porciones == null
      ? formatQuantity(escala.factor)
      : '${escala.raciones!}';
  final valor = await showDialog<double>(
    context: context,
    builder: (_) => DialogControllers(
      iniciales: [actual],
      builder: (ctx, c) {
        void aplicar() {
          final texto = c[0].text.trim();
          final v = porciones == null
              ? parseDecimal(texto)
              : int.tryParse(texto)?.toDouble();
          if (v != null && v > 0) Navigator.pop(ctx, v);
        }

        return AlertDialog(
          title: Text(porciones == null ? 'Escala' : 'Cantidades para'),
          content: TextField(
            key: const Key('escala_valor'),
            controller: c[0],
            autofocus: true,
            keyboardType: porciones == null
                ? const TextInputType.numberWithOptions(decimal: true)
                : TextInputType.number,
            inputFormatters: [
              porciones == null
                  ? AppUtils.decimalInputFormatter
                  : FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: InputDecoration(
              labelText: porciones == null ? 'Multiplicar por' : 'Raciones',
              prefixText: porciones == null ? '×' : null,
              helperText: porciones == null
                  ? null
                  : 'La receta original es para '
                        '${racionesTexto(porciones)}.',
            ),
            onSubmitted: (_) => aplicar(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: aplicar, child: const Text('Aplicar')),
          ],
        );
      },
    ),
  );
  if (valor == null) return null;
  return porciones == null ? valor : valor / porciones;
}

/// «−  4 raciones  +» en grande. Tocando la etiqueta se escribe el número.
class RecipeScaleStepper extends StatelessWidget {
  final RecipeScale escala;
  final ValueChanged<double> onChanged;

  /// Clave del texto con la escala.
  final Key? etiquetaKey;

  /// Color de la etiqueta (por defecto, el primario del tema).
  final Color? color;

  const RecipeScaleStepper({
    super.key,
    required this.escala,
    required this.onChanged,
    this.etiquetaKey,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final menos = escala.menos;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.filled(
          tooltip: 'Menos',
          iconSize: 28,
          icon: const Icon(Icons.remove),
          onPressed: menos == null ? null : () => onChanged(menos),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Tooltip(
            message: escala.porciones == null
                ? 'Escribir la escala'
                : 'Escribir las raciones',
            child: TextButton(
              onPressed: () async {
                final v = await escribirEscala(context, escala);
                if (v != null) onChanged(v);
              },
              child: Text(
                escala.etiqueta,
                key: etiquetaKey,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color ?? theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton.filled(
          tooltip: 'Más',
          iconSize: 28,
          icon: const Icon(Icons.add),
          onPressed: () => onChanged(escala.mas),
        ),
      ],
    );
  }
}

/// Primera pregunta al pulsar «Cocinar»: cuántas raciones se van a preparar
/// (o a qué escala, si la receta no indica raciones). Devuelve la escala
/// elegida o null si se cancela.
class ChooseServingsSheet extends StatefulWidget {
  /// Raciones de la receta original (null = no las indica).
  final int? porciones;

  /// Escala con la que empieza (la que se estaba viendo en el detalle).
  final double factor;

  const ChooseServingsSheet({
    super.key,
    required this.porciones,
    this.factor = 1,
  });

  static Future<double?> show(
    BuildContext context, {
    required int? porciones,
    double factor = 1,
  }) => showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => ChooseServingsSheet(porciones: porciones, factor: factor),
  );

  @override
  State<ChooseServingsSheet> createState() => _ChooseServingsSheetState();
}

class _ChooseServingsSheetState extends State<ChooseServingsSheet> {
  late double _factor = widget.factor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = widget.porciones;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              p == null
                  ? '¿Cuánta cantidad vas a preparar?'
                  : '¿Cuántas raciones?',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              p == null
                  ? 'La receta no indica raciones: ×1 es la receta tal cual y '
                        '×2, el doble. La receta guardada no cambia.'
                  : 'La receta es para ${racionesTexto(p)}. Si cocinas para '
                        'más o menos personas, las cantidades se ajustan; la '
                        'receta guardada no cambia.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            RecipeScaleStepper(
              escala: RecipeScale(porciones: p, factor: _factor),
              etiquetaKey: const Key('escala_cocinar'),
              onChanged: (f) => setState(() => _factor = f),
            ),
            if (_factor != 1)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _factor = 1),
                  child: Text(
                    p == null
                        ? 'Como la receta (×1)'
                        : 'Como la receta (${racionesTexto(p)})',
                  ),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.pop(context, _factor),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/cooking_pot.dart';
import '../providers/recipes_provider.dart';

/// "Olla grande · 1240 g".
String potLabel(CookingPot p) =>
    '${p.nombre} · ${AppUtils.formatNumero(p.gramos)} g';

/// Nombre y peso en vacío de un recipiente (nuevo o para editar).
class CookingPotDialog extends StatefulWidget {
  final CookingPot? inicial;

  /// Peso con el que precargar un recipiente nuevo.
  final double? gramos;

  const CookingPotDialog({super.key, this.inicial, this.gramos});

  static Future<CookingPot?> show(
    BuildContext context, {
    CookingPot? inicial,
    double? gramos,
  }) => showDialog<CookingPot>(
    context: context,
    builder: (_) => CookingPotDialog(inicial: inicial, gramos: gramos),
  );

  @override
  State<CookingPotDialog> createState() => _CookingPotDialogState();
}

class _CookingPotDialogState extends State<CookingPotDialog> {
  late final _nombre = TextEditingController(
    text: widget.inicial?.nombre ?? '',
  );
  late final _gramos = TextEditingController(
    text: () {
      final g = widget.inicial?.gramos ?? widget.gramos;
      return g == null ? '' : AppUtils.formatDecimalEditable(g);
    }(),
  );

  @override
  void dispose() {
    _nombre.dispose();
    _gramos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = AppUtils.parseDecimal(_gramos.text);
    final ok = _nombre.text.trim().isNotEmpty && g != null && g > 0;
    return AlertDialog(
      title: Text(
        widget.inicial == null ? 'Guardar olla' : 'Editar recipiente',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('olla_nombre'),
            controller: _nombre,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              hintText: 'Ej: Olla grande',
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            key: const Key('olla_gramos'),
            controller: _gramos,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AppUtils.decimalInputFormatter],
            decoration: const InputDecoration(
              labelText: 'Peso vacía',
              suffixText: 'g',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: ok
              ? () => Navigator.pop(
                  context,
                  CookingPot(nombre: _nombre.text.trim(), gramos: g),
                )
              : null,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Recipiente elegido antes de cocinar: [recipiente] null = sin recipiente
/// (la preparación se pesará aparte).
class PotChoice {
  final CookingPot? recipiente;

  const PotChoice(this.recipiente);
}

/// Hoja que se muestra justo antes de cocinar: en qué recipiente se va a
/// cocinar, para descontarlo al pesar la preparación terminada. Null si se
/// cancela.
class ChoosePotSheet extends ConsumerStatefulWidget {
  final CookingPot? inicial;

  const ChoosePotSheet({super.key, this.inicial});

  static Future<PotChoice?> show(BuildContext context, {CookingPot? inicial}) =>
      showModalBottomSheet<PotChoice>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ChoosePotSheet(inicial: inicial),
      );

  @override
  ConsumerState<ChoosePotSheet> createState() => _ChoosePotSheetState();
}

class _ChoosePotSheetState extends ConsumerState<ChoosePotSheet> {
  List<CookingPot> _pots = const [];

  /// Recipiente marcado; null = «Sin recipiente».
  late CookingPot? _elegido = widget.inicial;
  bool _cargado = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pots = await ref.read(cookingPotRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _pots = pots;
      _cargado = true;
    });
  }

  Future<void> _nuevo() async {
    final pot = await CookingPotDialog.show(context);
    if (pot == null) return;
    final pots = await ref.read(cookingPotRepositoryProvider).save(pot);
    if (!mounted) return;
    setState(() {
      _pots = pots;
      _elegido = pots.firstWhere(
        (p) => p.nombre.toLowerCase() == pot.nombre.toLowerCase(),
        orElse: () => pot,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '¿En qué recipiente vas a cocinar?',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Pésalo vacío antes de empezar: al terminar se descuenta solo '
                'del peso de la preparación.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              if (!_cargado)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              RadioGroup<CookingPot?>(
                groupValue: _elegido,
                onChanged: (v) => setState(() => _elegido = v),
                child: Column(
                  children: [
                    for (final p in _pots)
                      RadioListTile<CookingPot?>(
                        value: p,
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.soup_kitchen_outlined),
                        title: Text(p.nombre),
                        subtitle: Text(
                          'Vacío: ${AppUtils.formatNumero(p.gramos)} g',
                        ),
                      ),
                    const RadioListTile<CookingPot?>(
                      value: null,
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.do_not_disturb_alt_outlined),
                      title: Text('Sin recipiente'),
                      subtitle: Text('La pesaré aparte, ya servida'),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _nuevo,
                  icon: const Icon(Icons.add),
                  label: const Text('Pesar un recipiente nuevo'),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => Navigator.pop(context, PotChoice(_elegido)),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Empezar a cocinar'),
              ),
              if (_elegido != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Al terminar solo tendrás que pesar «${_elegido!.nombre}» '
                    'con la comida dentro.',
                    style: AppStyles.etiqueta(context),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

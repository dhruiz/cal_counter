import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/cooking_pot.dart';
import '../providers/recipes_provider.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/cooking_pot_widgets.dart';
import '../widgets/empty_state.dart';

/// Recipientes de cocina (ollas, sartenes...) con su peso en vacío, para
/// descontarlos al pesar una preparación. Se eligen antes de cocinar.
class CookingPotsView extends ConsumerStatefulWidget {
  const CookingPotsView({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CookingPotsView()),
  );

  @override
  ConsumerState<CookingPotsView> createState() => _CookingPotsViewState();
}

class _CookingPotsViewState extends ConsumerState<CookingPotsView> {
  List<CookingPot>? _pots;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pots = await ref.read(cookingPotRepositoryProvider).getAll();
    if (mounted) setState(() => _pots = pots);
  }

  Future<void> _add() async {
    final pot = await CookingPotDialog.show(context);
    if (pot == null) return;
    final pots = await ref.read(cookingPotRepositoryProvider).save(pot);
    if (mounted) setState(() => _pots = pots);
  }

  Future<void> _edit(CookingPot p) async {
    final nuevo = await CookingPotDialog.show(context, inicial: p);
    if (nuevo == null) return;
    final repo = ref.read(cookingPotRepositoryProvider);
    // Se guardan por nombre: renombrar es borrar el anterior y guardar.
    if (nuevo.nombre.toLowerCase() != p.nombre.toLowerCase()) {
      await repo.delete(p.nombre);
    }
    final pots = await repo.save(nuevo);
    if (mounted) setState(() => _pots = pots);
  }

  Future<void> _delete(CookingPot p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar recipiente'),
        content: Text('¿Borrar «${p.nombre}»?'),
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
    if (ok != true) return;
    final pots = await ref.read(cookingPotRepositoryProvider).delete(p.nombre);
    if (mounted) setState(() => _pots = pots);
  }

  @override
  Widget build(BuildContext context) {
    final pots = _pots;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipientes de cocina'),
        flexibleSpace: const AppBarGradient(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nuevo_recipiente',
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo recipiente'),
      ),
      body: pots == null
          ? const Center(child: CircularProgressIndicator())
          : pots.isEmpty
          ? EmptyState(
              icon: Icons.soup_kitchen_outlined,
              title: 'Sin recipientes guardados',
              message:
                  'Pesa vacías las ollas y sartenes que usas y guárdalas: '
                  'antes de cocinar eliges una y, al terminar, su peso se '
                  'descuenta solo del de la preparación.',
              actions: [
                ElevatedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir un recipiente'),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Text(
                    'Antes de cocinar eliges en cuál vas a hacerlo; al pesar '
                    'la preparación terminada su peso se descuenta solo.',
                    style: AppStyles.etiqueta(context),
                  ),
                ),
                for (final p in pots)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.soup_kitchen_outlined),
                      title: Text(p.nombre),
                      subtitle: Text(
                        'Vacío: ${AppUtils.formatNumero(p.gramos)} g',
                      ),
                      trailing: IconButton(
                        tooltip: 'Borrar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(p),
                      ),
                      onTap: () => _edit(p),
                    ),
                  ),
              ],
            ),
    );
  }
}

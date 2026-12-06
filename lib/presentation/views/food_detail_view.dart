import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../../core/utils.dart';
import '../../domain/entities/food.dart';
import '../../domain/entities/nutrition_facts.dart';
import '../../domain/entities/purchase.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/errors/domain_errors.dart';
import '../../domain/repositories/food_repository.dart';
import '../../domain/services/barcode.dart';
import '../../domain/services/money.dart';
import '../../domain/services/package_content.dart';
import '../../domain/services/stock_estimate.dart';
import '../../domain/services/stock_text.dart';
import '../providers/foods_provider.dart';
import '../providers/inventory_provider.dart';
import '../providers/recipes_provider.dart';
import '../widgets/add_to_shopping_list_dialog.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/category_widgets.dart';
import '../widgets/content_field.dart';
import '../widgets/dialog_controllers.dart';
import '../widgets/empty_state.dart';
import '../widgets/food_widgets.dart';
import '../widgets/purchase_dialog.dart';
import '../widgets/stock_widgets.dart';
import 'barcode_scanner_view.dart';
import 'food_flows.dart';
import 'food_form_view.dart';
import 'recipe_detail_view.dart';

/// Ficha de un alimento del repertorio: tabla nutricional, lo que hay en
/// casa, porciones, presentaciones (códigos de barras), precios y recetas que
/// lo usan.
class FoodDetailView extends ConsumerWidget {
  final int foodId;

  const FoodDetailView({super.key, required this.foodId});

  static Future<void> open(BuildContext context, int id) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => FoodDetailView(foodId: id)),
  );

  Future<void> _delete(BuildContext context, WidgetRef ref, Food f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar alimento'),
        content: Text(
          '¿Eliminar "${f.nombreCompleto}"? Si tiene compras se archivará '
          'para conservar el historial de precios. Las recetas y comidas que '
          'lo usan conservan su texto.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final res = await ref.read(foodRepositoryProvider).deleteFood(f.id!);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res == FoodDeletion.borrado
              ? '"${f.nombre}" eliminado.'
              : '"${f.nombre}" archivado (tiene historial de compras).',
        ),
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(foodProvider(foodId));
    final food = async.valueOrNull;
    // Receta de la que sale este alimento («Nombre · Receta»), si la hay.
    final receta = ref.watch(recipeByFoodProvider(foodId)).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(food?.nombre ?? 'Alimento'),
        flexibleSpace: const AppBarGradient(),
        actions: [
          if (food != null) ...[
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit),
              onPressed: () => FoodFormView.open(context, food: food),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                final repo = ref.read(foodRepositoryProvider);
                if (v == 'archive') await repo.setArchived(food.id!, true);
                if (v == 'unarchive') await repo.setArchived(food.id!, false);
                if (v == 'delete' && context.mounted) {
                  await _delete(context, ref, food);
                }
              },
              itemBuilder: (_) => [
                if (food.archivado)
                  const PopupMenuItem(
                    value: 'unarchive',
                    child: Text('Desarchivar'),
                  )
                else
                  const PopupMenuItem(
                    value: 'archive',
                    child: Text('Archivar'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('Eliminar')),
              ],
            ),
          ],
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (f) => f == null
            ? const EmptyState(
                icon: Icons.no_food_outlined,
                title: 'Alimento no encontrado',
                message: 'Puede que se haya eliminado.',
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  _Header(food: f),
                  _RecipeSourceCard(food: f),
                  if (f.esAlimento) _NutritionCard(food: f),
                  _Actions(food: f, receta: receta),
                  _StockCard(food: f),
                  _PortionsCard(food: f),
                  // El alimento de una receta no se compra: se compran sus
                  // ingredientes (y su gasto queda en el historial).
                  if (receta == null) ...[
                    _PackagesCard(food: f),
                    _PricesCard(food: f),
                  ],
                  _RecipesCard(food: f),
                ],
              ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  final Food food;

  const _Header({required this.food});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cats = ref.watch(categoriesProvider(null)).valueOrNull ?? const [];
    final categoria = cats.where((c) => c.id == food.categoriaId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(food.nombre, style: theme.textTheme.headlineSmall),
          if (food.marca.isNotEmpty)
            Text(food.marca, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ActionChip(
                avatar: const Icon(Icons.category_outlined, size: 18),
                label: Text(categoria?.nombre ?? 'Sin categoría'),
                tooltip: 'Cambiar categoría',
                onPressed: () async {
                  final choice = await pickCategory(
                    context,
                    ref,
                    actual: food.categoriaId,
                  );
                  if (choice == null) return;
                  await ref.read(categoryRepositoryProvider).assignCategory([
                    food.id!,
                  ], choice.categoriaId);
                },
              ),
              Chip(label: Text(food.tipo.etiqueta)),
              if (food.pendiente) const PendingChip(dense: false),
              if (!food.pendiente && food.aproximado) const ApproxChip(),
              if (!food.esAlimento)
                const NonFoodChip()
              else if (food.sinTabla)
                const NoTableChip(),
              if (food.archivado)
                const Chip(
                  avatar: Icon(Icons.archive_outlined, size: 18),
                  label: Text('Archivado'),
                ),
            ],
          ),
          if ((food.notas ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(food.notas!),
            ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.children,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

String _origen(NutritionSource? s) => switch (s) {
  NutritionSource.manual => 'Introducida a mano',
  NutritionSource.etiquetaOcr => 'Leída de la etiqueta',
  NutritionSource.importado => 'Importada de un repertorio',
  NutritionSource.calculado => 'Calculada a partir de sus ingredientes',
  null => '',
};

class _NutritionCard extends ConsumerWidget {
  final Food food;

  const _NutritionCard({required this.food});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (food.sinTabla) {
      return _SectionCard(
        title: 'Tabla nutricional',
        trailing: TextButton.icon(
          onPressed: () => FoodFormView.open(context, food: food),
          icon: const Icon(Icons.edit, size: 18),
          label: const Text('Editar'),
        ),
        children: [
          const SizedBox(height: 8),
          InfoBanner(
            color: context.colores.neutro,
            icon: Icons.info_outline,
            text:
                'Sin tabla nutricional: no queda pendiente, no se cuenta en el '
                'día y no cuenta en el cálculo de las recetas. Si encuentras '
                'sus datos, edítalo y desmarca «Sin tabla nutricional».',
          ),
        ],
      );
    }
    final portions =
        ref.watch(foodPortionsProvider(food.id!)).valueOrNull ?? const [];
    final origen = _origen(food.origenNutricion);
    return _SectionCard(
      title: 'Tabla nutricional',
      trailing: TextButton.icon(
        onPressed: () =>
            FoodFormView.open(context, food: food, completar: food.pendiente),
        icon: Icon(food.pendiente ? Icons.edit_note : Icons.edit, size: 18),
        label: Text(food.pendiente ? 'Completar' : 'Editar'),
      ),
      children: [
        if (food.pendiente)
          InfoBanner(
            color: context.colores.aviso,
            icon: Icons.info_outline,
            text:
                'Pendiente: faltan '
                '${food.nutricion.faltantes.map((n) => n.etiqueta.toLowerCase()).join(', ')}. '
                'Hasta completarla no se puede contar en el día.',
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: NutritionTable(
            nutricion: food.nutricion,
            unidad: food.u,
            gramosPorcion: portions.isEmpty ? null : portions.first.gramos,
          ),
        ),
        if (portions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Última columna: 1 ${portions.first.nombre}.',
              style: AppStyles.etiqueta(context),
            ),
          ),
        if (origen.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(origen, style: AppStyles.etiqueta(context)),
          ),
      ],
    );
  }
}

class _Actions extends ConsumerWidget {
  final Food food;

  /// Receta de la que sale el alimento: «A la lista» lleva sus ingredientes
  /// y no se ofrece registrar compras.
  final Recipe? receta;

  const _Actions({required this.food, this.receta});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (food.conTabla)
            FilledButton.icon(
              onPressed: () async {
                final ok = await FoodFlows.registerIntake(context, ref, food);
                if (ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${food.nombre} añadido al día')),
                  );
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Añadir al día'),
            ),
          OutlinedButton.icon(
            onPressed: () {
              final r = receta;
              if (r == null) {
                AddFoodToShoppingListDialog.show(context, food);
              } else {
                AddToShoppingListDialog.showForRecipe(context, ref, r);
              }
            },
            icon: const Icon(Icons.add_shopping_cart),
            label: Text(
              receta == null ? 'A la lista' : 'Ingredientes a la lista',
            ),
          ),
          if (receta == null)
            OutlinedButton.icon(
              onPressed: () => PurchaseDialog.show(context, food: food),
              icon: const Icon(Icons.sell_outlined),
              label: const Text('Registrar compra'),
            ),
        ],
      ),
    );
  }
}

class _PortionsCard extends ConsumerWidget {
  final Food food;

  const _PortionsCard({required this.food});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, [
    FoodPortion? p,
  ]) async {
    final res = await showDialog<List<String>>(
      context: context,
      builder: (_) => DialogControllers(
        iniciales: [
          p?.nombre ?? '',
          p == null ? '' : AppUtils.formatNumero(p.gramos),
        ],
        builder: (ctx, c) {
          final nameCtrl = c[0];
          final gramsCtrl = c[1];
          return AlertDialog(
            title: Text(p == null ? 'Nueva porción' : 'Editar porción'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    hintText: 'unidad, rebanada, diente, taza...',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: gramsCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Equivale a',
                    suffixText: food.u,
                  ),
                ),
              ],
            ),
            actions: [
              if (p != null)
                TextButton(
                  onPressed: () async {
                    await ref.read(foodRepositoryProvider).deletePortion(p.id!);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Eliminar'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(ctx, [nameCtrl.text, gramsCtrl.text]),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    if (res != null) {
      try {
        await ref
            .read(foodRepositoryProvider)
            .savePortion(
              FoodPortion(
                id: p?.id,
                alimentoId: food.id,
                nombre: res[0],
                gramos: parseDecimal(res[1]) ?? 0,
              ),
            );
      } on ValidationException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.mensaje)));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portions =
        ref.watch(foodPortionsProvider(food.id!)).valueOrNull ?? const [];
    return _SectionCard(
      title: 'Porciones caseras',
      trailing: IconButton(
        tooltip: 'Añadir porción',
        icon: const Icon(Icons.add),
        onPressed: () => _edit(context, ref),
      ),
      children: [
        if (portions.isEmpty)
          Text(
            'Ej.: 1 unidad = 60 g, 1 diente = 5 g. Sirven para registrar '
            'rápido y para calcular recetas con "2 dientes de ajo".',
            style: AppStyles.etiqueta(context),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final p in portions)
                ActionChip(
                  label: Text(
                    '1 ${p.nombre} = ${AppUtils.formatNumero(p.gramos)} ${food.u}',
                  ),
                  onPressed: () => _edit(context, ref, p),
                ),
            ],
          ),
      ],
    );
  }
}

/// Edita (o borra) una presentación de [food].
Future<void> _editPackage(
  BuildContext context,
  WidgetRef ref,
  Food food,
  FoodPackage p,
) async {
  final res = await showDialog<_PackageEdit>(
    context: context,
    builder: (_) => _PackageDialog(food: food, inicial: p),
  );
  if (res == null) return;
  final repo = ref.read(foodRepositoryProvider);
  try {
    if (res.borrar) {
      await repo.deletePackage(p.id!);
    } else {
      await repo.savePackage(res.presentacion!);
    }
  } on DuplicateBarcodeException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }
}

String _nombrePresentacion(FoodPackage? p) {
  final d = p?.descripcion.trim() ?? '';
  if (d.isNotEmpty) return d;
  return p?.codigoBarras ?? 'sin nombre';
}

/// «En casa»: lo que se estima que queda, su fiabilidad y el ritmo de compra,
/// con el recuento rápido, «Gasté uno», los avisos que impiden contar algo y
/// el historial de lo que entra y sale.
class _StockCard extends ConsumerWidget {
  final Food food;

  const _StockCard({required this.food});

  Future<void> _spend(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(inventoryActionsProvider);
    try {
      final id = await actions.spend(food.id!);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Anotado: gastaste uno'),
            persist: false,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Deshacer',
              onPressed: () => actions.deleteMovement(id),
            ),
          ),
        );
    } on ValidationException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _minimum(
    BuildContext context,
    WidgetRef ref,
    StockEstimate e,
  ) async {
    final unidad = e.unidad == ContentUnit.ud ? 'uds.' : e.unidad.clave;
    final actual = e.minimo;
    final res = await showDialog<({bool quitar, double? valor})>(
      context: context,
      builder: (ctx) => DialogControllers(
        iniciales: [
          actual == null ? '' : AppUtils.formatDecimalEditable(actual),
        ],
        builder: (ctx, c) => AlertDialog(
          title: const Text('Avisar cuando quede poco'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sin indicarlo, avisa cuando queda menos de una cuarta parte '
                'de lo que sueles comprar.',
                style: AppStyles.etiqueta(ctx),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: c[0],
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [AppUtils.decimalInputFormatter],
                decoration: InputDecoration(
                  labelText: 'Avisar con esto o menos',
                  suffixText: unidad,
                ),
              ),
            ],
          ),
          actions: [
            if (actual != null)
              TextButton(
                onPressed: () =>
                    Navigator.pop(ctx, (quitar: true, valor: null)),
                child: const Text('Quitar'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final v = AppUtils.parseDecimal(c[0].text);
                if (v == null || v < 0) return;
                Navigator.pop(ctx, (quitar: false, valor: v));
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (res == null) return;
    await ref
        .read(inventoryActionsProvider)
        .setMinimum(food.id!, res.quitar ? null : res.valor, e.unidad);
  }

  Future<void> _unitWeight(BuildContext context, WidgetRef ref) async {
    final gramos = await showDialog<double>(
      context: context,
      builder: (ctx) => DialogControllers(
        iniciales: const [''],
        builder: (ctx, c) => AlertDialog(
          title: const Text('¿Cuánto pesa una unidad?'),
          content: TextField(
            controller: c[0],
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AppUtils.decimalInputFormatter],
            decoration: InputDecoration(
              labelText: 'Una unidad',
              suffixText: food.u,
              helperText: 'Se guarda como la porción «unidad».',
            ),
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
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (gramos == null) return;
    await ref
        .read(foodRepositoryProvider)
        .savePortion(
          FoodPortion(alimentoId: food.id!, nombre: 'unidad', gramos: gramos),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(foodStockProvider(food.id!)).valueOrNull;
    if (s == null) return const SizedBox.shrink();
    final e = s.estimacion;
    final hoy = ref.watch(stockClockProvider)();
    final colores = context.colores;
    final color = stockColor(context, e);
    final conDatos = e.seguido || e.ultimoRecuento != null;
    final motivo = lowStockReason(e);
    final historial = stockHistory(s.datos);
    final actions = ref.read(inventoryActionsProvider);
    // Sin datos (o sin seguirlo), una sola línea para no ocupar la ficha.
    if (e.oculto || (!conDatos && historial.isEmpty)) {
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ListTile(
          leading: Icon(kIconoEnCasa, color: colores.neutro),
          title: const Text('En casa'),
          subtitle: Text(
            e.oculto ? 'No lo sigues' : 'Sin datos: cuenta lo que hay',
          ),
          trailing: e.oculto
              ? TextButton(
                  onPressed: () => actions.setFollowed(food.id!, true),
                  child: const Text('Volver a seguir'),
                )
              : TextButton(
                  onPressed: () => StockCountSheet.show(context, ref, food.id!),
                  child: const Text('Contar'),
                ),
        ),
      );
    }
    return _SectionCard(
      title: 'En casa',
      trailing: PopupMenuButton<String>(
        tooltip: 'Más opciones',
        onSelected: (v) {
          if (v == 'min') _minimum(context, ref, e);
          if (v == 'seguir') actions.setFollowed(food.id!, e.oculto);
        },
        itemBuilder: (_) => [
          if (!e.oculto)
            const PopupMenuItem(
              value: 'min',
              child: Text('Avisar cuando quede poco…'),
            ),
          PopupMenuItem(
            value: 'seguir',
            child: Text(e.oculto ? 'Volver a seguir' : 'Dejar de seguir'),
          ),
        ],
      ),
      children: [
        if (e.oculto)
          Text(
            'No lo sigues: no sale en «En casa» ni en las listas.',
            style: AppStyles.etiqueta(context),
          )
        else if (!conDatos)
          Text(
            'Aún no hay datos. Se empieza a contar con la primera compra, al '
            'cocinarlo o al contar lo que hay.',
            style: AppStyles.etiqueta(context),
          )
        else ...[
          Row(
            children: [
              Icon(kIconoEnCasa, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stockQuantityText(e),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          Text(
            reliabilityText(e, hoy),
            style: AppStyles.etiqueta(context).copyWith(
              color: e.fiabilidad == StockReliability.alta
                  ? colores.exito
                  : null,
            ),
          ),
          if (motivo != null && !e.agotado)
            Text(
              motivo,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          if (e.ritmo != null)
            Text(rhythmText(e.ritmo!, hoy), style: AppStyles.etiqueta(context)),
          if (e.minimo != null)
            Text(
              'Avisa con ${stockAmountText(e.minimo!, e.unidad)} o menos',
              style: AppStyles.etiqueta(context),
            ),
        ],
        if (!e.oculto && e.faltanCompras)
          InfoBanner(
            color: colores.aviso,
            icon: Icons.help_outline,
            text:
                'Lo apuntado supera lo que había: quizá falta registrar '
                'alguna compra. Cuenta lo que queda para corregirlo.',
          ),
        if (!e.oculto)
          for (final a in e.avisos)
            switch (a.tipo) {
              StockIssueKind.contenidoDesconocido => InfoBanner(
                color: colores.info,
                icon: Icons.info_outline,
                text:
                    'La presentación «${_nombrePresentacion(a.presentacion)}» '
                    'no indica su contenido: sus compras no suman.',
                action: a.presentacion == null
                    ? null
                    : TextButton(
                        onPressed: () =>
                            _editPackage(context, ref, food, a.presentacion!),
                        child: const Text('Indicar'),
                      ),
              ),
              StockIssueKind.pesoUnidadDesconocido => InfoBanner(
                color: colores.info,
                icon: Icons.info_outline,
                text:
                    'Falta cuánto pesa una unidad para pasar de unidades a '
                    '${food.u}.',
                action: TextButton(
                  onPressed: () => _unitWeight(context, ref),
                  child: const Text('Indicar'),
                ),
              ),
            },
        const SizedBox(height: 8),
        if (e.oculto)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton(
              onPressed: () => actions.setFollowed(food.id!, true),
              child: const Text('Volver a seguir'),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => StockCountSheet.show(context, ref, food.id!),
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Contar lo que queda'),
              ),
              if (conDatos &&
                  !e.esPlato &&
                  (e.unidad == ContentUnit.ud || e.referencia != null))
                OutlinedButton.icon(
                  onPressed: () => _spend(context, ref),
                  icon: const Icon(Icons.remove_circle_outline),
                  label: const Text('Gasté uno'),
                ),
            ],
          ),
        if (historial.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Historial (${historial.length})'),
            children: [
              for (final h in historial.take(40))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(h.concepto),
                  subtitle: Text(AppUtils.formatFecha(h.dia)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(h.cantidadTexto),
                      if (h.movimiento != null)
                        IconButton(
                          tooltip: 'Borrar',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              actions.deleteMovement(h.movimiento!.id!),
                        ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _PackagesCard extends ConsumerWidget {
  final Food food;

  const _PackagesCard({required this.food});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final how = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Escanear el código'),
              onTap: () => Navigator.pop(ctx, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.keyboard),
              title: const Text('Escribir el código o sin código'),
              onTap: () => Navigator.pop(ctx, 'manual'),
            ),
          ],
        ),
      ),
    );
    if (how == null || !context.mounted) return;
    String? code;
    if (how == 'scan') {
      code = await BarcodeScannerView.scan(context);
      if (code == null || !context.mounted) return;
    }
    await _edit(
      context,
      ref,
      FoodPackage(alimentoId: food.id!, codigoBarras: normalizeBarcode(code)),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, FoodPackage p) =>
      _editPackage(context, ref, food, p);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages =
        (ref.watch(foodPackagesProvider(food.id!)).valueOrNull ??
                const <FoodPackage>[])
            .where((p) => !p.archivado)
            .toList();
    final compras =
        ref.watch(foodPurchasesProvider(food.id!)).valueOrNull ?? const [];
    PurchaseRecord? last(int packageId) {
      for (final c in compras) {
        if (c.presentacion.id == packageId) return c;
      }
      return null;
    }

    return _SectionCard(
      title: 'Presentaciones y códigos',
      trailing: IconButton(
        tooltip: 'Añadir presentación',
        icon: const Icon(Icons.add),
        onPressed: () => _add(context, ref),
      ),
      children: [
        if (packages.isEmpty)
          Text(
            'Sin presentaciones. Añade el código de barras para encontrarlo '
            'escaneando el envase.',
            style: AppStyles.etiqueta(context),
          ),
        for (final p in packages)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              p.codigoBarras == null
                  ? Icons.inventory_2_outlined
                  : Icons.qr_code,
            ),
            title: Text(
              p.descripcion.isEmpty
                  ? (p.codigoBarras == null ? 'Sin presentación' : 'Envase')
                  : p.descripcion,
            ),
            subtitle: Text(
              [
                if (p.codigoBarras != null) p.codigoBarras!,
                ?packageContentText(p, food.unidad),
              ].join(' · '),
            ),
            trailing: () {
              final l = last(p.id!);
              if (l == null) return null;
              final pref = l.precioReferencia;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(AppUtils.formatPrecioCent(l.compra.precioCent)),
                  if (pref != null)
                    Text(
                      '${AppUtils.formatPrecioCent(pref.cent)}/${pref.unidad}',
                      style: AppStyles.etiqueta(context),
                    ),
                ],
              );
            }(),
            onTap: () => _edit(context, ref, p),
          ),
      ],
    );
  }
}

class _PricesCard extends ConsumerWidget {
  final Food food;

  const _PricesCard({required this.food});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compras =
        ref.watch(foodPurchasesProvider(food.id!)).valueOrNull ?? const [];
    if (compras.isEmpty) return const SizedBox.shrink();
    final stats = ref.watch(foodPriceStatsProvider(food.id!));
    final u = stats.ultima!;
    return _SectionCard(
      title: 'Precios',
      children: [
        const SizedBox(height: 4),
        Text(
          'Último: ${AppUtils.formatPrecioCent(u.precioCent)} en '
          '${u.establecimiento} (${AppUtils.formatFecha(u.fecha)})',
        ),
        if (stats.numCompras > 1)
          Text(
            'Últimos 3 meses: mín. ${AppUtils.formatPrecioCent(stats.minimoCent!)} · '
            'máx. ${AppUtils.formatPrecioCent(stats.maximoCent!)} · '
            'media ${AppUtils.formatPrecioCent(stats.promedioCent!)}',
            style: AppStyles.etiqueta(context),
          ),
        if (stats.ultimoPorEstablecimiento.length > 1) ...[
          const SizedBox(height: 8),
          const Text('Último precio por tienda'),
          for (final c in stats.ultimoPorEstablecimiento)
            Row(
              children: [
                Icon(
                  c == stats.masBarato
                      ? Icons.emoji_events_outlined
                      : Icons.storefront_outlined,
                  size: 16,
                  color: c == stats.masBarato ? context.colores.exito : null,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(c.establecimiento)),
                Text(AppUtils.formatPrecioCent(c.precioCent)),
              ],
            ),
        ],
        const Divider(),
        for (final c in compras.take(8))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${AppUtils.formatFecha(c.compra.fecha)} · ${c.compra.establecimiento}',
            ),
            subtitle: c.presentacion.descripcion.isEmpty
                ? null
                : Text(c.presentacion.descripcion),
            trailing: Text(
              c.compra.unidades > 1
                  ? '${c.compra.unidades} × ${AppUtils.formatPrecioCent(c.compra.precioCent)}'
                  : AppUtils.formatPrecioCent(c.compra.precioCent),
            ),
            onLongPress: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Eliminar compra'),
                  content: Text(
                    '¿Eliminar la compra del '
                    '${AppUtils.formatFecha(c.compra.fecha)} en '
                    '${c.compra.establecimiento}?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Eliminar'),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await ref
                    .read(purchaseRepositoryProvider)
                    .deletePurchase(c.compra.id!);
              }
            },
          ),
        if (compras.length > 8)
          Text(
            'Y ${compras.length - 8} compras más (últimos 3 meses).',
            style: AppStyles.etiqueta(context),
          ),
      ],
    );
  }
}

class _RecipesCard extends ConsumerWidget {
  final Food food;

  const _RecipesCard({required this.food});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recipes = [
      for (final r
          in ref.watch(recipesUsingFoodProvider(food.id!)).valueOrNull ??
              const [])
        if (r.alimentoId != food.id) r,
    ];
    if (recipes.isEmpty) return const SizedBox.shrink();
    return _SectionCard(
      title: 'Usado en recetas',
      children: [
        for (final r in recipes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(r.nombre),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RecipeDetailView(recipeId: r.id!),
              ),
            ),
          ),
      ],
    );
  }
}

/// Alimento de una receta: de dónde sale su tabla y si es aproximada.
class _RecipeSourceCard extends ConsumerWidget {
  final Food food;

  const _RecipeSourceCard({required this.food});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receta = ref.watch(recipeByFoodProvider(food.id!)).valueOrNull;
    if (receta == null) return const SizedBox.shrink();
    return _SectionCard(
      title: 'De la receta',
      trailing: TextButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RecipeDetailView(recipeId: receta.id!),
          ),
        ),
        icon: const Icon(Icons.menu_book_outlined, size: 18),
        label: const Text('Ver receta'),
      ),
      children: [
        Text(
          'La tabla se calcula con los ingredientes de «${receta.nombre}» y '
          'se actualiza sola al cambiar la receta.',
        ),
        if (food.aproximado)
          InfoBanner(
            color: context.colores.info,
            icon: Icons.info_outline,
            text: aproximadoMotivo(receta),
          ),
      ],
    );
  }
}

/// Resultado de [_PackageDialog]: la presentación editada o borrarla.
class _PackageEdit {
  final FoodPackage? presentacion;
  final bool borrar;

  const _PackageEdit.guardar(FoodPackage this.presentacion) : borrar = false;
  const _PackageEdit.borrar() : presentacion = null, borrar = true;
}

/// Alta o edición de una presentación: descripción, contenido con su unidad
/// (g/kg, ml/L o uds.) y código de barras.
class _PackageDialog extends StatefulWidget {
  final Food food;
  final FoodPackage inicial;

  const _PackageDialog({required this.food, required this.inicial});

  @override
  State<_PackageDialog> createState() => _PackageDialogState();
}

class _PackageDialogState extends State<_PackageDialog> {
  late final _code = TextEditingController(
    text: widget.inicial.codigoBarras ?? '',
  );
  late final _desc = TextEditingController(text: widget.inicial.descripcion);
  late final _content = ContentInput(
    contenido: widget.inicial.contenido,
    base: widget.inicial.unidadEfectiva(widget.food.unidad),
  );

  @override
  void dispose() {
    _code.dispose();
    _desc.dispose();
    _content.dispose();
    super.dispose();
  }

  void _guardar() {
    final contenido = _content.contenido;
    Navigator.pop(
      context,
      _PackageEdit.guardar(
        widget.inicial.copyWith(
          codigoBarras: _code.text,
          clearCodigo: normalizeBarcode(_code.text) == null,
          descripcion: _desc.text,
          contenido: contenido,
          clearContenido: contenido == null,
          unidad: ContentUnit.ud,
          clearUnidad:
              contenido == null || _content.unidadBase != ContentUnit.ud,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.inicial;
    return AlertDialog(
      title: Text(p.id == null ? 'Nueva presentación' : 'Presentación'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _desc,
              autofocus: p.id == null,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                hintText: 'Brick 1 L, cartón 18 huevos, granel...',
              ),
            ),
            const SizedBox(height: 12),
            ContentField(
              input: _content,
              unidadAlimento: widget.food.unidad,
              label: 'Contenido neto total',
              helperText: 'Para comparar el precio por kg, litro o unidad',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Código de barras (opcional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (p.id != null)
          TextButton(
            onPressed: () =>
                Navigator.pop(context, const _PackageEdit.borrar()),
            child: const Text('Eliminar'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

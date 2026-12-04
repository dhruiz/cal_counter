import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../../domain/entities/cooking_pot.dart';
import '../../domain/entities/food.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/services/ingredient_text.dart';
import '../providers/recipes_provider.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/cooked_stock_sheet.dart';
import '../widgets/cooking_pot_widgets.dart';
import '../widgets/empty_state.dart';
import '../widgets/final_weight_dialog.dart';
import '../widgets/food_widgets.dart';
import '../widgets/recipe_nutrition_card.dart';
import '../widgets/recipe_scale_widgets.dart';

/// Modo cocina: la receta paso a paso con letra grande. La primera página
/// reúne los ingredientes y, si falta algún dato nutricional, lo pide sin
/// bloquear (es el momento ideal: el envase está en la mano para leer la
/// etiqueta). Al terminar pide el peso final (descontando la olla), marca
/// la receta como preparada hoy y ofrece anotar en «En casa» lo gastado y el
/// plato ([CookedStockSheet]). Con [factor] muestra las cantidades
/// escaladas (las raciones se eligen al abrirlo con [open]).
class CookModeView extends ConsumerStatefulWidget {
  final int recipeId;

  /// Escala de las cantidades (×2 = el doble de todo).
  final double factor;

  /// Recipiente elegido antes de empezar (null = sin recipiente: se pesa
  /// aparte).
  final CookingPot? recipiente;

  const CookModeView({
    super.key,
    required this.recipeId,
    this.factor = 1,
    this.recipiente,
  });

  /// Antes de empezar pregunta cuántas raciones se van a preparar
  /// (partiendo de la escala que se estaba viendo; la elegida se queda en el
  /// detalle) y después en qué recipiente se va a cocinar (para descontarlo
  /// al pesar la preparación terminada). Si se cancela cualquiera de las dos
  /// preguntas, no se abre.
  static Future<void> open(
    BuildContext context,
    WidgetRef ref,
    Recipe receta,
  ) async {
    final escala = recipeScaleProvider(receta.id!);
    final factor = await ChooseServingsSheet.show(
      context,
      porciones: racionesOriginales(receta),
      factor: ref.read(escala),
    );
    if (factor == null || !context.mounted) return;
    ref.read(escala.notifier).state = factor;
    final eleccion = await ChoosePotSheet.show(context);
    if (eleccion == null || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CookModeView(
          recipeId: receta.id!,
          factor: factor,
          recipiente: eleccion.recipiente,
        ),
      ),
    );
  }

  @override
  ConsumerState<CookModeView> createState() => _CookModeViewState();
}

class _CookModeViewState extends ConsumerState<CookModeView> {
  final _pages = PageController();
  final Set<int> _preparados = {};
  int _page = 0;
  late CookingPot? _recipiente = widget.recipiente;

  Future<void> _cambiarRecipiente() async {
    final eleccion = await ChoosePotSheet.show(context, inicial: _recipiente);
    if (eleccion == null || !mounted) return;
    setState(() => _recipiente = eleccion.recipiente);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Al cerrar desde la última página: preparada hoy, y se ofrece anotar en
  /// «En casa» lo gastado y el plato que queda.
  Future<void> _finish() async {
    await ref
        .read(recipeRepositoryProvider)
        .setLastPrepared(widget.recipeId, DateTime.now());
    final analisis = ref
        .read(recipeAnalysisProvider(widget.recipeId))
        .valueOrNull;
    if (analisis != null && mounted) {
      await CookedStockSheet.show(
        context,
        ref,
        analisis,
        factor: widget.factor,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  String _linea(RecipeIngredient ing, Map<int, Food> alimentos) {
    final f = ing.alimentoId == null ? null : alimentos[ing.alimentoId];
    return scaledIngredientText(
      texto: ing.texto,
      factor: widget.factor,
      nombreAlimento: f?.nombre,
      cantidad: ing.cantidad,
      unidad: ing.unidad,
      nota: ing.nota,
      opcional: ing.opcional,
    );
  }

  void _go(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final analisis = ref
        .watch(recipeAnalysisProvider(widget.recipeId))
        .valueOrNull;
    final theme = Theme.of(context);
    if (analisis == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Cocinar'),
          flexibleSpace: const AppBarGradient(),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final r = analisis.receta;
    final pasos = r.pasos;
    final total = pasos.length + 2; // ingredientes + pasos + final

    final pages = <Widget>[
      ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (analisis.nutricion.issues.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: InfoBanner(
                color: context.colores.info,
                icon: Icons.document_scanner_outlined,
                text:
                    'Mientras cocinas, aprovecha para completar los datos que '
                    'faltan (puedes leer la etiqueta del envase).',
              ),
            ),
          RecipeNutritionCard(analisis: analisis, acciones: false),
          if (widget.factor != 1 || racionesOriginales(r) != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: InfoBanner(
                color: context.colores.info,
                icon: racionesOriginales(r) == null
                    ? Icons.tune
                    : Icons.people_alt_outlined,
                text: RecipeScale.of(r, widget.factor).descripcion,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.soup_kitchen_outlined),
                title: Text(
                  _recipiente == null
                      ? 'Sin recipiente'
                      : 'Recipiente: ${potLabel(_recipiente!)}',
                ),
                subtitle: Text(
                  _recipiente == null
                      ? 'Pesarás la preparación aparte'
                      : 'Se descontará al pesar la preparación',
                ),
                trailing: TextButton(
                  onPressed: _cambiarRecipiente,
                  child: const Text('Cambiar'),
                ),
              ),
            ),
          ),
          const SectionTitle('Ingredientes'),
          for (var i = 0; i < r.ingredientes.length; i++)
            CheckboxListTile(
              value: _preparados.contains(i),
              onChanged: (v) => setState(
                () => v == true ? _preparados.add(i) : _preparados.remove(i),
              ),
              title: Text(
                _linea(r.ingredientes[i], analisis.alimentos),
                style: TextStyle(
                  fontSize: 18,
                  decoration: _preparados.contains(i)
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ],
      ),
      for (var i = 0; i < pasos.length; i++)
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppStyles.paddingLarge),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontSize: 24,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  pasos[i],
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ListView(
        children: [
          const SizedBox(height: 24),
          Icon(
            Icons.celebration_outlined,
            size: 64,
            color: context.colores.exito,
          ),
          const SizedBox(height: 12),
          Text(
            '¡Listo!',
            style: theme.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: FilledButton.icon(
              onPressed: () => FinalWeightDialog.askAndSave(
                context,
                ref,
                r,
                factor: widget.factor,
                recipiente: _recipiente,
                conRecipiente: _recipiente != null,
              ),
              icon: const Icon(Icons.scale_outlined),
              label: Text(
                analisis.nutricion.pesoFinalConocido
                    ? 'Volver a pesar la preparación'
                    : 'Pesar la preparación',
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(
              'Pésala recién hecha: así la tabla de su alimento es exacta.',
              textAlign: TextAlign.center,
              style: AppStyles.etiqueta(context),
            ),
          ),
          RecipeNutritionCard(analisis: analisis, factor: widget.factor),
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(r.nombre),
        flexibleSpace: const AppBarGradient(),
      ),
      body: Column(
        children: [
          LinearProgressIndicator(value: (_page + 1) / total),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (p) => setState(() => _page = p),
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _page == 0 ? null : () => _go(_page - 1),
                icon: const Icon(Icons.chevron_left),
                label: const Text('Anterior'),
              ),
              Expanded(
                child: Text(
                  _page == 0
                      ? 'Ingredientes'
                      : (_page <= pasos.length
                            ? 'Paso $_page de ${pasos.length}'
                            : 'Fin'),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              FilledButton.icon(
                onPressed: _page >= total - 1 ? _finish : () => _go(_page + 1),
                icon: Icon(
                  _page >= total - 1 ? Icons.check : Icons.chevron_right,
                ),
                label: Text(_page >= total - 1 ? 'Cerrar' : 'Siguiente'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/styles.dart';
import '../../data/parsers/recipe_text_codec.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/entities/recipe_match.dart';
import '../../domain/services/ingredient_matcher.dart';
import '../../domain/services/recipe_ideas.dart';

/// Tarjeta de receta. Con [match] muestra cuántos ingredientes tiene el
/// usuario y cuáles le faltan.
class RecipeCard extends StatelessWidget {
  final Recipe recipe;
  final RecipeMatch? match;
  final VoidCallback onTap;

  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.match,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = match;
    // Los ignorados en el cálculo (sal, agua...) no cuentan para vincular.
    final cuentan = recipe.ingredientes.where((i) => !i.ignorado).toList();
    final meta = <Widget>[
      if ((recipe.categoria ?? '').isNotEmpty)
        _Meta(Icons.label_outline, recipe.categoria!),
      if (recipe.tiempoMin != null)
        _Meta(
          Icons.timer_outlined,
          RecipeTextCodec.formatMinutes(recipe.tiempoMin!),
        ),
      if (recipe.porciones != null)
        _Meta(Icons.people_outline, '${recipe.porciones}'),
      _Meta(Icons.format_list_bulleted, '${recipe.ingredientes.length} ingr.'),
      if (daysSincePrepared(recipe, DateTime.now()) case final dias?)
        _Meta(Icons.history, preparedAgo(dias)),
      if (cuentan.any((i) => i.vinculado) &&
          cuentan.every((i) => i.vinculado || i.opcional))
        const _Meta(Icons.local_fire_department_outlined, 'calculable')
      else if (cuentan.any((i) => i.vinculado))
        _Meta(
          Icons.link,
          '${cuentan.where((i) => i.vinculado).length}/'
          '${cuentan.length} vinculados',
        ),
    ];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppStyles.paddingMedium),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      recipe.nombre,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (recipe.favorita)
                    Icon(Icons.star, color: context.colores.favorito, size: 20),
                  if (m != null && m.completa) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: context.colores.exito,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '¡Puedes hacerla!',
                        style: TextStyle(
                          color: AppColors.textoSobre(context.colores.exito),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 12, runSpacing: 4, children: meta),
              if (m != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: m.cobertura,
                    minHeight: 6,
                    color: m.completa
                        ? context.colores.exito
                        : context.colores.aviso,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tienes ${m.disponibles.length} de ${m.totalRequeridos} ingredientes',
                  style: AppStyles.etiqueta(context),
                ),
                if (m.faltantes.isNotEmpty)
                  Text(
                    'Te falta: ${_resumen(m.faltantes)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.colores.peligro,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _resumen(List<String> lineas) {
    final nombres = lineas
        .map((l) => parseIngredientLine(l).nombre.toLowerCase())
        .toList();
    if (nombres.length <= 3) return nombres.join(', ');
    return '${nombres.take(3).join(', ')} y ${nombres.length - 3} más';
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Meta(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: context.colores.neutro),
        const SizedBox(width: 3),
        Text(text, style: AppStyles.etiqueta(context)),
      ],
    );
  }
}

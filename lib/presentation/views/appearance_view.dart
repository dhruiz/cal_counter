import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/palettes.dart';
import '../../core/styles.dart';
import '../providers/theme_provider.dart';
import '../widgets/app_bar_gradient.dart';

/// Ajustes → Apariencia: modo (sistema, claro u oscuro) y paleta de colores.
/// Cada paleta se muestra en miniatura en claro y en oscuro; al tocarla se
/// aplica a toda la app al momento y queda guardada.
class AppearanceView extends ConsumerWidget {
  const AppearanceView({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AppearanceView()),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final modo = ref.watch(themeProvider);
    final actual = ref.watch(paletteProvider);
    final titulo = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Apariencia'),
        flexibleSpace: const AppBarGradient(),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppStyles.paddingMedium),
        children: [
          Text('Modo', style: titulo),
          const SizedBox(height: AppStyles.paddingSmall),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined),
                label: Text('Sistema'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('Claro'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('Oscuro'),
              ),
            ],
            selected: {modo},
            showSelectedIcon: false,
            onSelectionChanged: (s) =>
                ref.read(themeProvider.notifier).setTheme(s.first),
          ),
          const SizedBox(height: AppStyles.paddingLarge),
          Text('Paleta de colores', style: titulo),
          const SizedBox(height: 2),
          Text(
            'Se aplica a toda la app, en modo claro y en oscuro.',
            style: AppStyles.etiqueta(context),
          ),
          const SizedBox(height: AppStyles.paddingSmall),
          for (final p in AppPalette.values)
            _PaletteCard(
              paleta: p,
              seleccionada: p == actual,
              onTap: () => ref.read(paletteProvider.notifier).setPalette(p),
            ),
        ],
      ),
    );
  }
}

class _PaletteCard extends StatelessWidget {
  final AppPalette paleta;
  final bool seleccionada;
  final VoidCallback onTap;

  const _PaletteCard({
    required this.paleta,
    required this.seleccionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final barra = paleta.barra(theme.brightness);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppStyles.borderRadiusCard),
        side: seleccionada
            ? BorderSide(color: scheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: Semantics(
        selected: seleccionada,
        button: true,
        child: InkWell(
          key: ValueKey('paleta_${paleta.name}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: barra,
                        ),
                      ),
                      child: Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: AppColors.textoSobre(barra.first),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            paleta.nombre,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            paleta.descripcion,
                            style: AppStyles.etiqueta(context),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      seleccionada ? Icons.check_circle : Icons.circle_outlined,
                      color: seleccionada
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MiniPreview(
                        paleta: paleta,
                        brillo: Brightness.light,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniPreview(
                        paleta: paleta,
                        brillo: Brightness.dark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Miniatura de la app con [paleta] en el modo [brillo]: barra superior,
/// los cuatro anillos, un botón y el botón flotante.
class _MiniPreview extends StatelessWidget {
  final AppPalette paleta;
  final Brightness brillo;

  const _MiniPreview({required this.paleta, required this.brillo});

  @override
  Widget build(BuildContext context) {
    final tema = AppStyles.tema(paleta, brillo);
    final s = tema.colorScheme;
    final c = tema.extension<AppColors>()!;
    final radio = BorderRadius.circular(10);
    return Container(
      decoration: BoxDecoration(
        color: s.surface,
        borderRadius: radio,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: ClipRRect(
        borderRadius: radio,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(gradient: c.degradadoBarra),
              child: Text(
                brillo == Brightness.light ? 'Claro' : 'Oscuro',
                style: TextStyle(
                  color: c.sobreBarra,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  for (final anillo in [
                    c.anilloKcal,
                    c.anilloProteinas,
                    c.anilloGrasas,
                    c.anilloCarbohidratos,
                  ])
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: anillo, width: 3),
                      ),
                    ),
                  const Spacer(),
                  Container(
                    width: 22,
                    height: 12,
                    decoration: BoxDecoration(
                      color: s.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: s.tertiaryContainer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

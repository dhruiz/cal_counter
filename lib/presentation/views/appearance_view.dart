import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_colors.dart';
import '../../core/palettes.dart';
import '../../core/styles.dart';
import '../../domain/services/home_screen_widget.dart';
import '../providers/balance_widget_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/app_bar_gradient.dart';
import '../widgets/nutrient_ring.dart';

/// Ajustes → Apariencia: modo (sistema, claro u oscuro), paleta de colores y
/// estilo del widget de la pantalla de inicio. Cada paleta se muestra en
/// miniatura en claro y en oscuro; al tocarla se aplica a toda la app al
/// momento y queda guardada.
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
    final widget = ref.watch(widgetStyleProvider);
    void elegir(WidgetStyle estilo) =>
        ref.read(widgetStyleProvider.notifier).set(estilo);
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
          const SizedBox(height: AppStyles.paddingMedium),
          Text('Widget de la pantalla de inicio', style: titulo),
          const SizedBox(height: 2),
          Text(
            'El widget «Balance del día» de Android. Su tamaño se elige al '
            'estirarlo en la pantalla de inicio; los anillos ocupan lo que '
            'deja el texto.',
            style: AppStyles.etiqueta(context),
          ),
          const SizedBox(height: AppStyles.paddingSmall),
          _WidgetPreview(estilo: widget, paleta: actual),
          _WidgetOption(
            key: const ValueKey('widget_fondo'),
            titulo: 'Fondo',
            valores: WidgetFondo.values,
            actual: widget.fondo,
            elegir: (f) => elegir(widget.copyWith(fondo: f)),
          ),
          _WidgetOption(
            key: const ValueKey('widget_colores'),
            titulo: 'Colores',
            ayuda:
                'Los del sistema (Android 12 o posterior) salen del fondo '
                'de pantalla, como los de los iconos.',
            valores: WidgetColores.values,
            actual: widget.colores,
            elegir: (c) => elegir(widget.copyWith(colores: c)),
          ),
          _WidgetOption(
            key: const ValueKey('widget_forma'),
            titulo: 'Forma',
            valores: WidgetForma.values,
            actual: widget.forma,
            elegir: (f) => elegir(widget.copyWith(forma: f)),
          ),
          _WidgetOption(
            key: const ValueKey('widget_texto'),
            titulo: 'Tamaño del texto',
            valores: WidgetTexto.values,
            actual: widget.texto,
            elegir: (t) => elegir(widget.copyWith(texto: t)),
          ),
          _WidgetOption(
            key: const ValueKey('widget_grosor'),
            titulo: 'Grosor de los anillos',
            valores: WidgetGrosor.values,
            actual: widget.grosor,
            elegir: (g) => elegir(widget.copyWith(grosor: g)),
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

/// Una opción del estilo del widget: título, ayuda opcional y un botón
/// segmentado con sus valores.
class _WidgetOption<T extends WidgetStyleOption> extends StatelessWidget {
  final String titulo;
  final String? ayuda;
  final List<T> valores;
  final T actual;
  final ValueChanged<T> elegir;

  const _WidgetOption({
    super.key,
    required this.titulo,
    this.ayuda,
    required this.valores,
    required this.actual,
    required this.elegir,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppStyles.paddingSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.labelLarge),
          if (ayuda != null) Text(ayuda!, style: AppStyles.etiqueta(context)),
          const SizedBox(height: 4),
          SegmentedButton<T>(
            segments: [
              for (final v in valores)
                ButtonSegment(value: v, label: Text(v.nombre)),
            ],
            selected: {actual},
            showSelectedIcon: false,
            onSelectionChanged: (s) => elegir(s.first),
          ),
        ],
      ),
    );
  }
}

/// Vista previa del widget con [estilo] sobre un «fondo de pantalla» (el
/// degradado de la paleta), con datos de ejemplo. Imita `BalanceWidget.kt`:
/// el texto, del mismo tamaño en las cuatro columnas y más pequeño si no
/// cabe; los anillos, en el hueco que queda; sin fondo, el texto claro y los
/// colores del modo oscuro (el degradado es oscuro). Con los colores del
/// sistema muestra los de la paleta.
class _WidgetPreview extends StatelessWidget {
  final WidgetStyle estilo;
  final AppPalette paleta;

  const _WidgetPreview({required this.estilo, required this.paleta});

  static const _alto = 130.0;

  // Nombre, consumido, objetivo y unidad de la columna.
  static const _ejemplo = [
    ('Calorías', 1120, 1881, ''),
    ('Proteínas', 60, 82, ' g'),
    ('Grasas', 30, 27, ' g'),
    ('Carbohidratos', 140, 327, ' g'),
  ];

  static String _valor((String, int, int, String) e) =>
      '${e.$2} / ${e.$3}${e.$4}';

  static String _resto((String, int, int, String) e) => e.$2 > e.$3
      ? 'Exceso: ${e.$2 - e.$3}${e.$4}'
      : 'Quedan ${e.$3 - e.$2}${e.$4}';

  @override
  Widget build(BuildContext context) {
    final transparente = estilo.fondo.opacidad == 0;
    final tema = transparente
        ? AppStyles.tema(paleta, Brightness.dark)
        : Theme.of(context);
    final pildora = estilo.forma == WidgetForma.pildora;
    // Como en BalanceWidget.kt: la píldora deja más margen a los lados.
    final lado = 6 + (pildora ? _alto * 0.15 : 0.0);

    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppStyles.paddingMedium),
        decoration: BoxDecoration(
          gradient: context.colores.degradadoBarra,
          borderRadius: BorderRadius.circular(AppStyles.borderRadiusCard),
        ),
        child: Theme(
          data: tema,
          child: Container(
            height: _alto,
            padding: EdgeInsets.fromLTRB(lado, 10, lado, 8),
            decoration: ShapeDecoration(
              color: tema.colorScheme.surfaceContainerLow.withValues(
                alpha: estilo.fondo.opacidad,
              ),
              shape: pildora
                  ? const StadiumBorder()
                  : RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(estilo.forma.radio),
                    ),
            ),
            child: LayoutBuilder(
              builder: (context, caja) => _columnas(
                context,
                caja.maxWidth / _ejemplo.length - 4,
                transparente,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _columnas(BuildContext context, double ancho, bool sombra) {
    final scheme = Theme.of(context).colorScheme;
    final c = context.colores;
    final escala = MediaQuery.textScalerOf(context);
    final sombras = sombra
        ? [Shadow(color: scheme.shadow.withValues(alpha: 0.7), blurRadius: 4)]
        : null;
    // Del tema: se mide con la misma letra con la que se dibuja.
    final base = Theme.of(
      context,
    ).textTheme.bodySmall!.copyWith(color: scheme.onSurface, shadows: sombras);

    // El tamaño que quepa en todas las columnas (`tamanoQueCabe`).
    double medir(String texto, TextStyle estilo) {
      final pintor = TextPainter(
        text: TextSpan(text: texto, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      final ancho = pintor.width;
      pintor.dispose();
      return ancho;
    }

    TextStyle cabe(TextStyle estilo, Iterable<String> textos) {
      final mayor = textos.map((t) => medir(t, estilo)).reduce(math.max);
      return mayor <= ancho
          ? estilo
          : estilo.copyWith(
              fontSize: math.max(7, estilo.fontSize! * ancho / mayor),
            );
    }

    final nombre = cabe(
      base.copyWith(
        fontSize: 12 * estilo.texto.escala,
        fontWeight: FontWeight.w500,
      ),
      _ejemplo.map((e) => e.$1),
    );
    final valor = cabe(base.copyWith(fontSize: 11 * estilo.texto.escala), [
      ..._ejemplo.map(_valor),
      ..._ejemplo.map(_resto),
    ]);
    final colores = [
      c.anilloKcal,
      c.anilloProteinas,
      c.anilloGrasas,
      c.anilloCarbohidratos,
    ];

    Widget linea(String s, TextStyle estilo) =>
        Text(s, maxLines: 1, softWrap: false, style: estilo);

    return Row(
      children: [
        for (final (i, e) in _ejemplo.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, caja) => NutrientRing(
                        consumed: e.$2.toDouble(),
                        target: e.$3.toDouble(),
                        color: colores[i],
                        size: caja.biggest.shortestSide,
                        strokeFraction: estilo.grosor.fraccion,
                        percentStyle: TextStyle(
                          fontSize: caja.biggest.shortestSide * 0.22,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                          shadows: sombras,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  linea(e.$1, nombre),
                  linea(_valor(e), valor),
                  linea(
                    _resto(e),
                    e.$2 > e.$3 ? valor.copyWith(color: c.anilloExceso) : valor,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
